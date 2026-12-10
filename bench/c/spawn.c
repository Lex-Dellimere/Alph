// a parent spawns N actors, at most WINDOW alive at once. each is started by a message, answers the
// parent and ends, through actors.h, as alph's bench does.
#include <stdio.h>
#include "actors.h"

#define N 200000
#define WINDOW 256
#define SLOTS 260
#define ROOM 512

enum { START = 1, GO = 2, HELLO = 3 };

static actor slots[SLOTS];
static msg mail[SLOTS * ROOM];
static int64_t spawned, back, bad;

static int child(node *n, actor *a, msg *m) {
  if (actor_send(n, a, m->from, HELLO, 0) != OK) {
    bad++;
  }
  return 1;
}

static void more(node *n, actor *a) {
  while (spawned < N && spawned - back < WINDOW) {
    int64_t pid = node_spawn(n, child, 0);
    if (pid == 0 || actor_send(n, a, pid, GO, 0) != OK) {
      bad++;
      return;
    }
    spawned++;
  }
}

static int parent(node *n, actor *a, msg *m) {
  if (m->tag == HELLO) {
    back++;
    if (back == N) {
      n->stop = 1;
      return 0;
    }
  }
  more(n, a);
  return 0;
}

int main(void) {
  node n;
  node_init(&n, slots, SLOTS, mail, ROOM);
  int64_t pid = node_spawn(&n, parent, 0);
  int64_t cpu = cpu_ns();
  int64_t at = now_ns();
  node_send(&n, pid, START, 0, 0);
  node_run(&n);
  int64_t wall = now_ns() - at;
  cpu = cpu_ns() - cpu;
  if (bad != 0 || back != N) {
    printf("FAIL %lld back, %lld refused\n", (long long)back, (long long)bad);
    return 1;
  }
  printf("RESULT spawn spawns_per_s=%lld ns_per_spawn=%lld cpu_pct=%lld\n",
         (long long)((int64_t)N * 1000000000 / wall), (long long)(wall / N),
         (long long)(cpu * 100 / wall));
  return 0;
}
