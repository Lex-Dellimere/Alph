// an HTTP/1.1 load generator: THREADS threads keep CONNS keep-alive connections, one request in
// flight on each, for SECONDS after a second of warm-up, and time every request. with FRESH 1 each
// connection closes after its answer and a new one sends the next request, timed from its connect.
// argv: port connections threads seconds [fresh].
#include <arpa/inet.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#define MOST_US 100000

static const char REQUEST[] = "GET / HTTP/1.1\r\nHost: localhost\r\n\r\n";
static const char END[] = "World!";
static int port, conns, threads, seconds, fresh;
static volatile int phase;  // 0 warm-up, 1 counting, 2 stop

struct conn {
  int fd;
  int matched;  // how much of END the stream has matched so far
  int64_t at;
};

struct worker {
  pthread_t t;
  int first, count;
  int64_t done, bad;
  uint32_t *hist;
};

static int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

// connects c and sends its first request. false when the connect fails.
static int open_conn(struct worker *w, int ep, struct conn *c, uint32_t i) {
  struct sockaddr_in at = {0};
  at.sin_family = AF_INET;
  at.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  at.sin_port = htons(port);
  int64_t began = now_ns();
  int fd = socket(AF_INET, SOCK_STREAM, 0);
  int one = 1;
  setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
  if (connect(fd, (struct sockaddr *)&at, sizeof at) != 0) {
    w->bad++;
    close(fd);
    c->fd = -1;
    return 0;
  }
  c->fd = fd;
  c->matched = 0;
  struct epoll_event e = {.events = EPOLLIN, .data.u32 = i};
  epoll_ctl(ep, EPOLL_CTL_ADD, fd, &e);
  c->at = fresh ? began : now_ns();
  if (write(fd, REQUEST, sizeof REQUEST - 1) != sizeof REQUEST - 1) {
    w->bad++;
  }
  return 1;
}

static void *run(void *arg) {
  struct worker *w = arg;
  int ep = epoll_create1(0);
  struct conn *cs = calloc(w->count, sizeof *cs);
  for (int i = 0; i < w->count; i++) {
    open_conn(w, ep, &cs[i], (uint32_t)i);
  }
  struct epoll_event es[256];
  char buf[16384];
  while (phase < 2) {
    int n = epoll_wait(ep, es, 256, 100);
    for (int k = 0; k < n; k++) {
      struct conn *c = &cs[es[k].data.u32];
      ssize_t got = read(c->fd, buf, sizeof buf);
      if (got <= 0) {
        w->bad++;
        epoll_ctl(ep, EPOLL_CTL_DEL, c->fd, 0);
        continue;
      }
      int answers = 0;
      for (ssize_t i = 0; i < got; i++) {
        if (buf[i] == END[c->matched]) {
          c->matched++;
          if (END[c->matched] == 0) {
            answers++;
            c->matched = 0;
          }
        } else {
          c->matched = buf[i] == END[0] ? 1 : 0;
        }
      }
      if (answers == 0) {
        continue;
      }
      int64_t t = now_ns();
      if (phase == 1) {
        int64_t us = (t - c->at) / 1000;
        w->hist[us < MOST_US ? us : MOST_US - 1]++;
        w->done += answers;
      }
      if (fresh) {
        // a reset leaves no TIME_WAIT, which would use up the client's ports in a second
        struct linger now = {1, 0};
        setsockopt(c->fd, SOL_SOCKET, SO_LINGER, &now, sizeof now);
        close(c->fd);
        open_conn(w, ep, c, es[k].data.u32);
        continue;
      }
      c->at = t;
      if (write(c->fd, REQUEST, sizeof REQUEST - 1) != sizeof REQUEST - 1) {
        w->bad++;
      }
    }
  }
  return 0;
}

int main(int argc, char **argv) {
  if (argc != 5 && argc != 6) {
    fprintf(stderr, "load port connections threads seconds [fresh]\n");
    return 2;
  }
  port = atoi(argv[1]);
  conns = atoi(argv[2]);
  threads = atoi(argv[3]);
  seconds = atoi(argv[4]);
  fresh = argc == 6 && atoi(argv[5]) != 0;
  struct worker *ws = calloc(threads, sizeof *ws);
  for (int i = 0; i < threads; i++) {
    ws[i].first = conns * i / threads;
    ws[i].count = conns * (i + 1) / threads - ws[i].first;
    ws[i].hist = calloc(MOST_US, sizeof(uint32_t));
    pthread_create(&ws[i].t, 0, run, &ws[i]);
  }
  sleep(1);
  int64_t at = now_ns();
  phase = 1;
  sleep(seconds);
  phase = 2;
  int64_t wall = now_ns() - at;
  int64_t done = 0, bad = 0;
  static uint64_t hist[MOST_US];
  for (int i = 0; i < threads; i++) {
    pthread_join(ws[i].t, 0);
    done += ws[i].done;
    bad += ws[i].bad;
    for (int u = 0; u < MOST_US; u++) {
      hist[u] += ws[i].hist[u];
    }
  }
  if (bad != 0 || done == 0) {
    printf("FAIL %lld errors, %lld answers\n", (long long)bad, (long long)done);
    return 1;
  }
  int64_t seen = 0, p50 = -1, p99 = -1;
  for (int u = 0; u < MOST_US; u++) {
    seen += hist[u];
    if (p50 < 0 && seen * 2 >= done) {
      p50 = u;
    }
    if (p99 < 0 && seen * 100 >= done * 99) {
      p99 = u;
    }
  }
  printf("RESULT http req_per_s=%lld p50_us=%lld p99_us=%lld\n",
         (long long)(done * 1000000000 / wall), (long long)p50, (long long)p99);
  return 0;
}
