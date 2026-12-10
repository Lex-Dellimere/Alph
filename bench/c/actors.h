// one core's actors with what alph's node does and no more: four-word messages, a ring of mail
// per actor, pids that go stale when an actor ends, and a queue of actors with mail.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <time.h>

typedef struct {
  int64_t tag, from, arg, ref;
} msg;

typedef struct actor actor;
typedef struct node node;
// returns 1 when the actor ends
typedef int (*handler)(node *n, actor *a, msg *m);

struct actor {
  handler fn;
  void *state;
  msg *mail;
  actor *next;
  int64_t pid;
  int32_t head, count;
  int32_t queued, alive;
};

struct node {
  actor *slots;
  msg *mail;
  int64_t cap, room;
  int64_t *free;
  int64_t nfree;
  actor *first, *last;
  int stop;
};

enum { OK = 0, FULL = 1, GONE = 2 };

#define PID_SLOT(pid) ((pid) & 0xffffffff)

static inline void node_init(node *n, actor *slots, int64_t cap, msg *mail, int64_t room) {
  n->slots = slots;
  n->mail = mail;
  n->cap = cap;
  n->room = room;
  n->free = malloc(cap * sizeof(int64_t));
  n->nfree = cap;
  for (int64_t i = 0; i < cap; i++) {
    n->free[i] = cap - 1 - i;
    slots[i].pid = ((int64_t)1 << 32) | i;
    slots[i].alive = 0;
  }
  n->first = n->last = 0;
  n->stop = 0;
}

static inline int64_t node_spawn(node *n, handler fn, void *state) {
  if (n->nfree == 0) {
    return 0;
  }
  int64_t i = n->free[--n->nfree];
  actor *a = &n->slots[i];
  a->fn = fn;
  a->state = state;
  a->mail = &n->mail[i * n->room];
  a->head = a->count = 0;
  a->queued = 0;
  a->alive = 1;
  return a->pid;
}

static inline int node_send(node *n, int64_t to, int64_t tag, int64_t from, int64_t arg) {
  actor *a = &n->slots[PID_SLOT(to)];
  if (a->pid != to || !a->alive) {
    return GONE;
  }
  if (a->count == n->room) {
    return FULL;
  }
  msg *m = &a->mail[(a->head + a->count) & (n->room - 1)];
  m->tag = tag;
  m->from = from;
  m->arg = arg;
  m->ref = 0;
  a->count++;
  if (!a->queued) {
    a->queued = 1;
    a->next = 0;
    if (n->last) {
      n->last->next = a;
    } else {
      n->first = a;
    }
    n->last = a;
  }
  return OK;
}

static inline int actor_send(node *n, actor *a, int64_t to, int64_t tag, int64_t arg) {
  return node_send(n, to, tag, a->pid, arg);
}

// one message for each actor with mail, in turn, until the queue is empty or stop is set
static inline void node_run(node *n) {
  while (!n->stop && n->first) {
    actor *a = n->first;
    n->first = a->next;
    if (!n->first) {
      n->last = 0;
    }
    msg m = a->mail[a->head];
    a->head = (a->head + 1) & (n->room - 1);
    a->count--;
    if (a->fn(n, a, &m)) {
      a->alive = 0;
      a->queued = 0;
      a->pid += (int64_t)1 << 32;
      n->free[n->nfree++] = PID_SLOT(a->pid);
    } else if (a->count > 0) {
      a->next = 0;
      if (n->last) {
        n->last->next = a;
      } else {
        n->first = a;
      }
      n->last = a;
    } else {
      a->queued = 0;
    }
  }
}

static inline int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

static inline int64_t cpu_ns(void) {
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  return ((int64_t)u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000000 +
         ((int64_t)u.ru_utime.tv_usec + u.ru_stime.tv_usec) * 1000;
}

// the resident set this process holds, in KB, from its page tables. getrusage's peak starts at
// the peak of the program that ran exec, so the growth of that peak leaves out part of a run.
static inline int64_t held_kb(void) {
  long long kb = 0;
  FILE *f = fopen("/proc/self/smaps_rollup", "r");
  if (f == NULL) {
    return 0;
  }
  if (fscanf(f, "%*[^\n] Rss: %lld", &kb) != 1) {
    kb = 0;
  }
  fclose(f);
  return kb;
}
