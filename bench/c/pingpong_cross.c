// two threads on two cores pass a counter through two cache lines, spinning: the floor under any
// runtime's cross-core round trip. K round trips after WARM, each timed.
#define _GNU_SOURCE
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <time.h>

#define K 200000
#define WARM 1000

static _Alignas(64) _Atomic int64_t ping;
static _Alignas(64) _Atomic int64_t pong;
static int64_t rtt[K];

static int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

static void *ponger(void *arg) {
  (void)arg;
  for (int64_t n = 1; n <= WARM + K; n++) {
    while (atomic_load_explicit(&ping, memory_order_acquire) != n) {
    }
    atomic_store_explicit(&pong, n, memory_order_release);
  }
  return 0;
}

static int64_t cpu_ns(void) {
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  return ((int64_t)u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000000 +
         ((int64_t)u.ru_utime.tv_usec + u.ru_stime.tv_usec) * 1000;
}

static int cmp(const void *a, const void *b) {
  int64_t x = *(const int64_t *)a, y = *(const int64_t *)b;
  return (x > y) - (x < y);
}

int main(void) {
  pthread_t t;
  pthread_create(&t, 0, ponger, 0);
  int64_t wall = 0, cpu = 0;
  for (int64_t n = 1; n <= WARM + K; n++) {
    if (n == WARM + 1) {
      wall = now_ns();
      cpu = cpu_ns();
    }
    int64_t at = now_ns();
    atomic_store_explicit(&ping, n, memory_order_release);
    while (atomic_load_explicit(&pong, memory_order_acquire) != n) {
    }
    int64_t took = now_ns() - at;
    if (n > WARM) {
      rtt[n - WARM - 1] = took;
    }
  }
  wall = now_ns() - wall;
  cpu = cpu_ns() - cpu;
  pthread_join(t, 0);
  int64_t total = 0;
  for (int i = 0; i < K; i++) {
    total += rtt[i];
  }
  qsort(rtt, K, sizeof rtt[0], cmp);
  printf("RESULT pingpong_cross rtt_p50_ns=%lld rtt_p99_ns=%lld round_trips_per_s=%lld cpu_pct=%lld\n",
         (long long)rtt[K / 2], (long long)rtt[K * 99 / 100],
         (long long)((int64_t)K * 1000000000 / total), (long long)(cpu * 100 / wall));
  return 0;
}
