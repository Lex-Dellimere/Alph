// runs a command that starts N programs and prints its wall time and the cpu it and all it waited
// for used: timeit N command args...
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

int main(int argc, char **argv) {
  if (argc < 3) {
    return 2;
  }
  int64_t n = atoll(argv[1]);
  int64_t at = now_ns();
  pid_t pid = fork();
  if (pid == 0) {
    execvp(argv[2], argv + 2);
    _exit(127);
  }
  int status;
  struct rusage u;
  wait4(pid, &status, 0, &u);
  int64_t wall = now_ns() - at;
  if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
    printf("FAIL exit %d\n", WIFEXITED(status) ? WEXITSTATUS(status) : -1);
    return 1;
  }
  int64_t cpu = ((int64_t)u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000000 +
                ((int64_t)u.ru_utime.tv_usec + u.ru_stime.tv_usec) * 1000;
  printf("RESULT procs procs_per_s=%lld us_per_proc=%lld cpu_pct=%lld\n",
         (long long)(n * 1000000000 / wall), (long long)(wall / n / 1000),
         (long long)(cpu * 100 / wall));
  return 0;
}
