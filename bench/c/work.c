// CHUNKS pieces of integer work on THREADS cores with OpenMP, handed out one at a time.
// argv: iterations per piece, pieces, pieces per handoff.
#include <omp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <time.h>

static int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

static int64_t cpu_ns(void) {
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  return ((int64_t)u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000000 +
         ((int64_t)u.ru_utime.tv_usec + u.ru_stime.tv_usec) * 1000;
}

static uint64_t piece(uint64_t x, int64_t iters) {
  for (int64_t i = 0; i < iters; i++) {
    x = x * 6364136223846793005ull + 1442695040888963407ull;
    x ^= x >> 29;
  }
  return x;
}

int main(int argc, char **argv) {
  int64_t iters = atoll(argv[1]), chunks = atoll(argv[2]);
  int per = argc > 3 ? atoi(argv[3]) : 1;
  omp_set_schedule(omp_sched_dynamic, per);
  uint64_t sum = 0;
  int64_t cpu = cpu_ns(), at = now_ns();
#pragma omp parallel for schedule(runtime) reduction(+ : sum)
  for (int64_t c = 0; c < chunks; c++) {
    sum += piece((uint64_t)c, iters);
  }
  int64_t wall = now_ns() - at;
  cpu = cpu_ns() - cpu;
  printf("RESULT work pieces_per_s=%lld check=%llu cpu_pct=%lld\n",
         (long long)(chunks * 1000000000 / wall), (unsigned long long)(sum % 1000000),
         (long long)(cpu * 100 / wall));
  return 0;
}
