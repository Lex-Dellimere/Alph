// N actors wait at once, each with one message in a mailbox of 4, through actors.h, and the
// program says how many bytes of memory each takes.
#include <stdio.h>
#include "actors.h"

#define N 100000
#define ROOM 4

enum { WAIT = 1 };

static actor slots[N];
static msg mail[N * ROOM];

static int waiter(node *n, actor *a, msg *m) {
  (void)n;
  (void)a;
  (void)m;
  return 0;
}

int main(void) {
  int64_t before = held_kb();
  node n;
  node_init(&n, slots, N, mail, ROOM);
  for (int i = 0; i < N; i++) {
    int64_t pid = node_spawn(&n, waiter, 0);
    if (pid == 0 || node_send(&n, pid, WAIT, 0, 0) != OK) {
      printf("FAIL actor %d did not start\n", i);
      return 1;
    }
  }
  int64_t after = held_kb();
  printf("RESULT hold actors=%d bytes_per_actor=%lld\n", N,
         (long long)((after - before) * 1024 / N));
  return 0;
}
