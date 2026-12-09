// the server of http.c on io_uring: THREADS threads, each with its own SO_REUSEPORT listener and
// ring, where accepts and reads stay asked for and one system call a pass sends every answer.
// argv: port threads.
#define _GNU_SOURCE
#include <errno.h>
#include <linux/io_uring.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <unistd.h>

#define ENTRIES 256
#define BUFS 1024
#define SIZE 2048
#define SLOTS 1024
#define OUT 2048
#define FDS 65536

enum { ACCEPT = 1, RECV, SEND };

static const char ANSWER[] =
    "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!";
static int port;

struct ring {
  int fd;
  unsigned *sq_head, *sq_tail, sq_mask, queued;
  unsigned *cq_head, *cq_tail, cq_mask;
  struct io_uring_sqe *sqes;
  struct io_uring_cqe *cqes;
  struct io_uring_buf_ring *br;
  unsigned br_tail;
  char *bufs;
  char *slots;
  int free[SLOTS];
  int top;
};

static int enter(struct ring *r, unsigned wait) {
  unsigned head = __atomic_load_n(r->sq_head, __ATOMIC_ACQUIRE);
  __atomic_store_n(r->sq_tail, r->queued, __ATOMIC_RELEASE);
  return syscall(__NR_io_uring_enter, r->fd, r->queued - head, wait, IORING_ENTER_GETEVENTS, 0, 0);
}

static struct io_uring_sqe *sqe(struct ring *r) {
  if (r->queued - __atomic_load_n(r->sq_head, __ATOMIC_ACQUIRE) >= ENTRIES) {
    enter(r, 0);
  }
  struct io_uring_sqe *s = &r->sqes[r->queued++ & r->sq_mask];
  memset(s, 0, sizeof *s);
  return s;
}

static void put_buf(struct ring *r, int bid) {
  struct io_uring_buf *b = &r->br->bufs[r->br_tail++ & (BUFS - 1)];
  b->addr = (uint64_t)(uintptr_t)(r->bufs + (size_t)bid * SIZE);
  b->len = SIZE;
  b->bid = bid;
}

static void ask_recv(struct ring *r, int fd) {
  struct io_uring_sqe *s = sqe(r);
  s->opcode = IORING_OP_RECV;
  s->fd = fd;
  s->ioprio = IORING_RECV_MULTISHOT;
  s->flags = IOSQE_BUFFER_SELECT;
  s->buf_group = 0;
  s->user_data = (uint64_t)RECV << 56 | (uint32_t)fd;
}

static void ask_accept(struct ring *r, int l) {
  struct io_uring_sqe *s = sqe(r);
  s->opcode = IORING_OP_ACCEPT;
  s->fd = l;
  s->ioprio = IORING_ACCEPT_MULTISHOT;
  s->accept_flags = SOCK_NONBLOCK | SOCK_CLOEXEC;
  s->user_data = (uint64_t)ACCEPT << 56 | (uint32_t)l;
}

static void send_copy(struct ring *r, int fd, const char *out, int put) {
  if (r->top == 0) {
    return;
  }
  int slot = r->free[--r->top];
  char *at = r->slots + (size_t)slot * OUT;
  memcpy(at, out, put);
  struct io_uring_sqe *s = sqe(r);
  s->opcode = IORING_OP_SEND;
  s->fd = fd;
  s->addr = (uint64_t)(uintptr_t)at;
  s->len = put;
  s->msg_flags = MSG_NOSIGNAL | MSG_WAITALL;
  s->user_data = (uint64_t)SEND << 56 | (uint32_t)slot;
}

static void *serve(void *arg) {
  (void)arg;
  int l = socket(AF_INET, SOCK_STREAM, 0);
  int one = 1;
  setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
  setsockopt(l, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
  struct sockaddr_in at = {0};
  at.sin_family = AF_INET;
  at.sin_port = htons(port);
  bind(l, (struct sockaddr *)&at, sizeof at);
  listen(l, 1024);

  struct ring r = {0};
  struct io_uring_params p = {0};
  p.flags = IORING_SETUP_CQSIZE | IORING_SETUP_SUBMIT_ALL | IORING_SETUP_SINGLE_ISSUER |
            IORING_SETUP_DEFER_TASKRUN;
  p.cq_entries = ENTRIES * 4;
  r.fd = syscall(__NR_io_uring_setup, ENTRIES, &p);
  if (r.fd < 0) {
    exit(1);
  }
  size_t sq_size = p.sq_off.array + p.sq_entries * sizeof(unsigned);
  size_t cq_size = p.cq_off.cqes + p.cq_entries * sizeof(struct io_uring_cqe);
  size_t size = sq_size > cq_size ? sq_size : cq_size;
  char *rings = mmap(0, size, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE, r.fd, 0);
  r.sqes = mmap(0, p.sq_entries * sizeof(struct io_uring_sqe), PROT_READ | PROT_WRITE,
                MAP_SHARED | MAP_POPULATE, r.fd, IORING_OFF_SQES);
  r.sq_head = (unsigned *)(rings + p.sq_off.head);
  r.sq_tail = (unsigned *)(rings + p.sq_off.tail);
  r.sq_mask = *(unsigned *)(rings + p.sq_off.ring_mask);
  unsigned *array = (unsigned *)(rings + p.sq_off.array);
  for (unsigned i = 0; i < p.sq_entries; i++) {
    array[i] = i;
  }
  r.queued = *r.sq_tail;
  r.cq_head = (unsigned *)(rings + p.cq_off.head);
  r.cq_tail = (unsigned *)(rings + p.cq_off.tail);
  r.cq_mask = *(unsigned *)(rings + p.cq_off.ring_mask);
  r.cqes = (struct io_uring_cqe *)(rings + p.cq_off.cqes);

  r.br = mmap(0, BUFS * sizeof(struct io_uring_buf), PROT_READ | PROT_WRITE,
              MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  r.bufs = malloc((size_t)BUFS * SIZE);
  r.slots = malloc((size_t)SLOTS * OUT);
  for (int i = 0; i < SLOTS; i++) {
    r.free[i] = i;
  }
  r.top = SLOTS;
  struct io_uring_buf_reg reg = {0};
  reg.ring_addr = (uint64_t)(uintptr_t)r.br;
  reg.ring_entries = BUFS;
  reg.bgid = 0;
  if (syscall(__NR_io_uring_register, r.fd, IORING_REGISTER_PBUF_RING, &reg, 1) < 0) {
    exit(1);
  }
  for (int i = 0; i < BUFS; i++) {
    put_buf(&r, i);
  }
  __atomic_store_n(&r.br->tail, (uint16_t)r.br_tail, __ATOMIC_RELEASE);
  ask_accept(&r, l);

  static __thread int matched[FDS];
  char out[OUT];
  for (;;) {
    enter(&r, 1);
    unsigned head = *r.cq_head;
    unsigned tail = __atomic_load_n(r.cq_tail, __ATOMIC_ACQUIRE);
    int given = 0;
    for (; head != tail; head++) {
      struct io_uring_cqe *c = &r.cqes[head & r.cq_mask];
      int what = (int)(c->user_data >> 56);
      int fd = (int)(uint32_t)c->user_data;
      int more = (c->flags & IORING_CQE_F_MORE) != 0;
      if (what == SEND) {
        r.free[r.top++] = fd;
        continue;
      }
      if (what == ACCEPT) {
        if (c->res >= 0 && c->res < FDS) {
          setsockopt(c->res, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
          matched[c->res] = 0;
          ask_recv(&r, c->res);
        }
        if (!more) {
          ask_accept(&r, l);
        }
        continue;
      }
      if (c->res == -ENOBUFS) {
        ask_recv(&r, fd);
        continue;
      }
      if (c->res <= 0) {
        close(fd);
        continue;
      }
      int bid = c->flags >> IORING_CQE_BUFFER_SHIFT;
      const char *in = r.bufs + (size_t)bid * SIZE;
      int put = 0;
      for (int i = 0; i < c->res; i++) {
        static const char end[] = "\r\n\r\n";
        matched[fd] = in[i] == end[matched[fd]] ? matched[fd] + 1 : (in[i] == '\r');
        if (matched[fd] == 4) {
          matched[fd] = 0;
          if (put + (int)sizeof ANSWER - 1 > OUT) {
            send_copy(&r, fd, out, put);
            put = 0;
          }
          memcpy(out + put, ANSWER, sizeof ANSWER - 1);
          put += sizeof ANSWER - 1;
        }
      }
      put_buf(&r, bid);
      given = 1;
      if (put > 0) {
        send_copy(&r, fd, out, put);
      }
      if (!more) {
        ask_recv(&r, fd);
      }
    }
    __atomic_store_n(r.cq_head, head, __ATOMIC_RELEASE);
    if (given) {
      __atomic_store_n(&r.br->tail, (uint16_t)r.br_tail, __ATOMIC_RELEASE);
    }
  }
  return 0;
}

int main(int argc, char **argv) {
  port = atoi(argv[1]);
  int threads = atoi(argv[2]);
  pthread_t t;
  for (int i = 1; i < threads; i++) {
    pthread_create(&t, 0, serve, 0);
  }
  serve(0);
  return 0;
}
