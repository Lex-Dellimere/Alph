// R actors in a ring on one core pass one token round T times, through actors.h.
#include <stdio.h>
#include "actors.h"

#define R 10000
#define T 100

enum { TOKEN = 1 };

typedef struct {
  int64_t next, laps;
} member;

static actor slots[R];
static msg mail[R * 2];
static member members[R];
static int64_t head, hops;

static int step(node *n, actor *a, msg *m) {
  member *me = a->state;
  if (a->pid == head && m->arg > 0) {
    me->laps++;
    if (me->laps == T) {
      hops = m->arg;
      n->stop = 1;
      return 0;
    }
  }
  actor_send(n, a, me->next, TOKEN, m->arg + 1);
  return 0;
}

int main(void) {
  node n;
  node_init(&n, slots, R, mail, 2);
  static int64_t pids[R];
  for (int i = 0; i < R; i++) {
    pids[i] = node_spawn(&n, step, &members[i]);
  }
  for (int i = 0; i < R; i++) {
    members[i].next = pids[(i + 1) % R];
  }
  head = pids[0];
  int64_t cpu = cpu_ns();
  int64_t at = now_ns();
  node_send(&n, head, TOKEN, 0, 0);
  node_run(&n);
  int64_t wall = now_ns() - at;
  cpu = cpu_ns() - cpu;
  if (hops != (int64_t)R * T) {
    printf("FAIL %lld hops, wanted %lld\n", (long long)hops, (long long)R * T);
    return 1;
  }
  printf("RESULT ring hops_per_s=%lld ns_per_hop=%lld cpu_pct=%lld\n",
         (long long)(hops * 1000000000 / wall), (long long)(wall / hops),
         (long long)(cpu * 100 / wall));
  return 0;
}
