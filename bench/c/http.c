// a minimal HTTP/1.1 keep-alive server: THREADS threads, each with its own SO_REUSEPORT listener
// and epoll, answering every request (each "\r\n\r\n") with the same 13-byte body.
// argv: port threads.
#define _GNU_SOURCE
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <unistd.h>

static const char ANSWER[] =
    "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!";
static int port;

struct conn {
  int matched;
};

static void *serve(void *arg) {
  (void)arg;
  int l = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);
  int one = 1;
  setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
  setsockopt(l, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
  struct sockaddr_in at = {0};
  at.sin_family = AF_INET;
  at.sin_port = htons(port);
  bind(l, (struct sockaddr *)&at, sizeof at);
  listen(l, 1024);
  int ep = epoll_create1(0);
  struct epoll_event e = {.events = EPOLLIN, .data.u64 = (uint64_t)l << 32 | 1};
  epoll_ctl(ep, EPOLL_CTL_ADD, l, &e);
  static __thread int matched[65536];
  struct epoll_event es[256];
  char buf[16384], out[16384];
  for (;;) {
    int n = epoll_wait(ep, es, 256, -1);
    for (int k = 0; k < n; k++) {
      int fd = (int)(es[k].data.u64 >> 32);
      if (es[k].data.u64 & 1) {
        int c;
        while ((c = accept4(l, 0, 0, SOCK_NONBLOCK)) >= 0) {
          setsockopt(c, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
          matched[c] = 0;
          struct epoll_event ce = {.events = EPOLLIN, .data.u64 = (uint64_t)c << 32};
          epoll_ctl(ep, EPOLL_CTL_ADD, c, &ce);
        }
        continue;
      }
      ssize_t got = read(fd, buf, sizeof buf);
      if (got <= 0) {
        close(fd);
        continue;
      }
      int put = 0;
      for (ssize_t i = 0; i < got; i++) {
        static const char end[] = "\r\n\r\n";
        matched[fd] = buf[i] == end[matched[fd]] ? matched[fd] + 1 : (buf[i] == '\r');
        if (matched[fd] == 4) {
          matched[fd] = 0;
          memcpy(out + put, ANSWER, sizeof ANSWER - 1);
          put += sizeof ANSWER - 1;
        }
      }
      if (put > 0 && write(fd, out, put) != put) {
        close(fd);
      }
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
