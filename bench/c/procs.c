// starts N runs of /usr/bin/true with posix_spawn, JOBS at a time, and waits for each.
#include <spawn.h>
#include <stdio.h>
#include <sys/wait.h>

#define N 2000
#define JOBS 16

extern char **environ;

int main(void) {
  char *argv[] = {"/usr/bin/true", 0};
  int started = 0, ended = 0, bad = 0;
  while (ended < N) {
    while (started < N && started - ended < JOBS) {
      pid_t pid;
      if (posix_spawn(&pid, argv[0], 0, 0, argv, environ) != 0) {
        bad++;
      }
      started++;
    }
    int status;
    if (wait(&status) > 0 && (!WIFEXITED(status) || WEXITSTATUS(status) != 0)) {
      bad++;
    }
    ended++;
  }
  if (bad) {
    printf("FAIL %d bad\n", bad);
    return 1;
  }
  return 0;
}
