// two actors on one core send a word back and forth K times, each round trip timed, through the
// smallest actor core in actors.h: the floor under any runtime's round trip on one core.
#include <stdio.h>
#include "actors.h"

#define K 200000
#define WARM 1000

enum { GO = 1, PING = 2, PONG = 3 };

static int64_t rtt[K];
static actor slots[4];
static msg mail[32];
static int64_t ponger_pid, n_done, at, bad, wall, cpu;

static int ponger(node *n, actor *a, msg *m) {
  if (actor_send(n, a, m->from, PONG, m->arg + 1) != OK) {
    bad++;
  }
  return 0;
}

static int pinger(node *n, actor *a, msg *m) {
  int64_t now = now_ns();
  if (m->tag == PONG) {
    if (m->arg != n_done + 1) {
      bad++;
    }
    if (n_done >= WARM) {
      rtt[n_done - WARM] = now - at;
    }
    n_done++;
    if (n_done == WARM) {
      wall = now_ns();
      cpu = cpu_ns();
    }
    if (n_done == WARM + K) {
      wall = now_ns() - wall;
      cpu = cpu_ns() - cpu;
      n->stop = 1;
      return 0;
    }
  }
  at = now_ns();
  if (actor_send(n, a, ponger_pid, PING, n_done) != OK) {
    bad++;
  }
  return 0;
}

static int cmp(const void *a, const void *b) {
  int64_t x = *(const int64_t *)a, y = *(const int64_t *)b;
  return (x > y) - (x < y);
}

int main(void) {
  node n;
  node_init(&n, slots, 4, mail, 8);
  ponger_pid = node_spawn(&n, ponger, 0);
  int64_t pinger_pid = node_spawn(&n, pinger, 0);
  node_send(&n, pinger_pid, GO, 0, 0);
  node_run(&n);
  if (bad != 0 || n_done != WARM + K) {
    printf("FAIL bad %lld n %lld\n", (long long)bad, (long long)n_done);
    return 1;
  }
  int64_t total = 0;
  for (int i = 0; i < K; i++) {
    total += rtt[i];
  }
  qsort(rtt, K, sizeof rtt[0], cmp);
  printf("RESULT pingpong_same rtt_p50_ns=%lld rtt_p99_ns=%lld round_trips_per_s=%lld "
         "cpu_pct=%lld\n",
         (long long)rtt[K / 2], (long long)rtt[K * 99 / 100],
         (long long)((int64_t)K * 1000000000 / total), (long long)(cpu * 100 / wall));
  return 0;
}
