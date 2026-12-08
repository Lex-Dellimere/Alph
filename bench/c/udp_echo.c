// a blocking UDP echo over loopback, K timed round trips of a word: the kernel's floor under any
// link. argv: s or c.
#include <arpa/inet.h>
#include <netinet/in.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#define K 50000
#define WARM 1000
#define PORT 17521

static int64_t rtt[K];

static int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

static int cmp(const void *a, const void *b) {
  int64_t x = *(const int64_t *)a, y = *(const int64_t *)b;
  return (x > y) - (x < y);
}

int main(int argc, char **argv) {
  int fd = socket(AF_INET, SOCK_DGRAM, 0);
  struct sockaddr_in at = {0};
  at.sin_family = AF_INET;
  at.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  at.sin_port = htons(PORT);
  if (argc > 1 && argv[1][0] == 's') {
    bind(fd, (struct sockaddr *)&at, sizeof at);
    for (;;) {
      uint64_t w;
      struct sockaddr_in from;
      socklen_t len = sizeof from;
      if (recvfrom(fd, &w, sizeof w, 0, (struct sockaddr *)&from, &len) != sizeof w) {
        continue;
      }
      w++;
      sendto(fd, &w, sizeof w, 0, (struct sockaddr *)&from, len);
    }
  }
  connect(fd, (struct sockaddr *)&at, sizeof at);
  struct timeval wait = {0, 200000};
  setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, sizeof wait);
  for (int64_t n = 0; n < WARM + K; n++) {
    int64_t t = now_ns();
    uint64_t w = (uint64_t)n;
    send(fd, &w, sizeof w, 0);
    if (recv(fd, &w, sizeof w, 0) != sizeof w || w != (uint64_t)n + 1) {
      if (n < 10) {
        n--;
        usleep(20000);
        continue;
      }
      printf("FAIL wrong or no answer at %lld\n", (long long)n);
      return 1;
    }
    if (n >= WARM) {
      rtt[n - WARM] = now_ns() - t;
    }
  }
  int64_t total = 0;
  for (int i = 0; i < K; i++) {
    total += rtt[i];
  }
  qsort(rtt, K, sizeof rtt[0], cmp);
  printf("RESULT dist rtt_p50_ns=%lld rtt_p99_ns=%lld round_trips_per_s=%lld\n",
         (long long)rtt[K / 2], (long long)rtt[K * 99 / 100],
         (long long)((int64_t)K * 1000000000 / total));
  return 0;
}
