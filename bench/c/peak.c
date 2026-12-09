// bench/run.sh's wrapper: runs a command, then prints PEAK peak_kb=, the largest resident set of
// any of its processes, which the kernel keeps for a child that was waited for.
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

static pid_t child;

static void pass(int sig) {
  kill(child, sig);
}

int main(int argc, char **argv) {
  if (argc < 2) {
    fprintf(stderr, "usage: c_peak command [args]\n");
    return 2;
  }
  fflush(stdout);
  child = fork();
  if (child < 0) {
    return 2;
  }
  if (child == 0) {
    execvp(argv[1], argv + 1);
    _exit(127);
  }
  signal(SIGTERM, pass);
  signal(SIGINT, pass);
  int status = 0;
  struct rusage use;
  while (wait4(child, &status, 0, &use) < 0) {
    if (errno != EINTR) {
      return 2;
    }
  }
  printf("PEAK peak_kb=%ld\n", use.ru_maxrss);
  if (WIFEXITED(status)) {
    return WEXITSTATUS(status);
  }
  return 1;
}
