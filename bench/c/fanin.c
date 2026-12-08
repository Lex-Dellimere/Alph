// fan-in floor: P producer threads each fill a ring of their own with M letters of five words,
// as an alph lane does, and one consumer takes from the rings in turn and counts them.
#define _GNU_SOURCE
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <pthread.h>
#include <time.h>
#include <sys/resource.h>

#define P 7
#define M 200000
#define ROOM 1024

struct letter {
  int64_t to, tag, from, arg, ref;
};

struct ring {
  _Alignas(64) _Atomic uint32_t tail;
  uint32_t head_seen;
  _Alignas(64) _Atomic uint32_t head;
  uint32_t tail_seen;
  _Alignas(64) struct letter mail[ROOM];
};

static struct ring rings[P];

static int64_t now_ns(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

static int64_t cpu_ns(void) {
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  return ((int64_t)u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000000 +
         ((int64_t)u.ru_utime.tv_usec + u.ru_stime.tv_usec) * 1000;
}

static void *producer(void *arg) {
  int64_t me = (int64_t)(intptr_t)arg;
  struct ring *r = &rings[me];
  uint32_t tail = 0;
  for (int64_t n = 0; n < M; n++) {
    uint32_t next = tail + 1 == ROOM ? 0 : tail + 1;
    while (next == r->head_seen) {
      r->head_seen = atomic_load_explicit(&r->head, memory_order_acquire);
    }
    struct letter *l = &r->mail[tail];
    l->to = 1;
    l->tag = 2;
    l->from = me;
    l->arg = me;
    l->ref = 0;
    tail = next;
    atomic_store_explicit(&r->tail, tail, memory_order_release);
  }
  return 0;
}

int main(void) {
  int64_t count[P] = {0};
  int64_t total = 0;
  pthread_t t[P];
  int64_t cpu = cpu_ns();
  int64_t start = now_ns();
  for (int64_t i = 0; i < P; i++) {
    pthread_create(&t[i], 0, producer, (void *)(intptr_t)i);
  }
  while (total < (int64_t)P * M) {
    for (int i = 0; i < P; i++) {
      struct ring *r = &rings[i];
      uint32_t head = atomic_load_explicit(&r->head, memory_order_relaxed);
      r->tail_seen = atomic_load_explicit(&r->tail, memory_order_acquire);
      while (head != r->tail_seen) {
        struct letter *l = &r->mail[head];
        if (l->tag != 2 || l->to != 1) {
          printf("FAIL letter %u of ring %d\n", head, i);
          return 1;
        }
        count[l->arg]++;
        total++;
        head = head + 1 == ROOM ? 0 : head + 1;
      }
      atomic_store_explicit(&r->head, head, memory_order_release);
    }
  }
  int64_t wall = now_ns() - start;
  cpu = cpu_ns() - cpu;
  for (int i = 0; i < P; i++) {
    pthread_join(t[i], 0);
    if (count[i] != M) {
      printf("FAIL producer %d delivered %ld\n", i, (long)count[i]);
      return 1;
    }
  }
  printf("RESULT fanin msgs_per_s=%ld cpu_pct=%ld\n", (long)((int64_t)P * M * 1000000000 / wall),
         (long)(cpu * 100 / wall));
  return 0;
}
