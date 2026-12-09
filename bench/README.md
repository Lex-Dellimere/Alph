# Benchmarks

Each workload has an alph program and twins in other runtimes that do the same work the way users
of those runtimes write it. `bash bench/build.sh` builds them all into `build/b`, and
`bash bench/run.sh [workload ...]` runs each `RUNS` times (default 5), the sides of a workload
taking turns, and prints for every metric the median with the least and most beside it.

## Rules

- alph builds with `-s --release`, C with `-O2 -march=native`, Rust with `-C opt-level=3 -C
  target-cpu=native`, Go as shipped. The native flags help C and Rust only.
- Every program checks its own result (counts, echoed values, exit codes) and prints `FAIL` when
  it is wrong, so no side can skip work.
- Time comes from the monotonic clock inside each program and covers the work only: starting a VM
  or a process is never timed, except in `procs`, where `c_timeit` times every side from outside.
- `cores_busy` is the CPU time the process used over the timed work divided by the wall time. 1.00
  is one core busy the whole time. A side that spins while it waits is fast and shows a high
  number here.
- Sizes are the same on every side. Every run is pinned with `taskset` to the same CPUs for all
  sides: one CPU per physical core, so two threads never share a core.
- Where one side does less work than another, the table below says so and says which side it
  helps.

## Workloads

| Workload | Work | CPUs |
|---|---|---|
| pingpong_same | two actors send a word back and forth 200 000 times, each round trip timed | 1 |
| pingpong_cross | the same with the two on two cores | 2 |
| ring | 10 000 actors pass one token round 100 times | 1 |
| spawn | 200 000 actors started, at most 256 at once, each answers and ends | 1 |
| fanin | 7 producers send 200 000 words each to one consumer | 8 |
| dist | two processes over loopback: 50 000 timed round trips, then 500 000 words streamed with 10 000 in flight | 2 each |
| procs | 2 000 runs of /usr/bin/true, 16 at once | 16 |
| work_coarse | 4 096 pieces of 20 000 integer steps | 8 |
| work_fine | 409 600 pieces of 200 steps, one a handoff | 8 |
| work_fine64 | the same, 64 pieces a handoff | 8 |
| http | 256 keep-alive connections, one request in flight on each, for 5 s; the load runs on 8 other CPUs | 2 for the server |
| restart | a one for one supervisor starts a child that crashed dividing by zero again, 2 000 times, each timed from the crash order to the new child's first word | 1 |

## Differences between the sides

| Workload | Difference | Helps |
|---|---|---|
| all | an alph message is four words copied into a bounded ring: no allocation, no garbage collector, no preemption. Go hands a value through a channel. | alph |
| pingpong_cross | alph's idle core spins up to 32 µs before it sleeps, so it never sleeps here and uses two cores. `alph no spin` turns that off. Go's `locked` row ties each goroutine to a thread, `placed` has the runtime run both on one thread. The C row spins on two cache lines and is the floor. | alph (spin) |
| spawn | an alph actor runs only on a message, so each spawn sends one message more than Go. | the others |
| fanin | an alph producer that finds the mailbox full waits for `ALPH_ROOMY`, which comes once the mailbox is half empty. through lanes it sends itself a word and tries again. Go and Rust block on a channel holding 1 024. Each side keeps the counters of its producers and consumer on lines of their own: Go and Rust on their stacks, alph 128 bytes apart. The C row gives each producer a ring with no lock and is the floor. | Go, Rust |
| dist | the Go rows write 9-byte frames into a TCP stream and read them in a loop: no addressing and no actor behind each one. alph delivers each message to an actor, and alph's link numbers, acks and resends each one over UDP. `alph link sealed` and `go tls 1.3` encrypt, the rest do not. | Go |
| procs | Go and Rust start programs from 16 threads at once, alph and C from one, and `alph proc x8` from a launcher on each of eight cores. ninja runs each command through /bin/sh. alph's child has the kernel reset its signal handlers (CLONE_CLEAR_SIGHAND). alph hears each end through a pidfd in epoll, C through wait(). | Go, Rust |
| work_fine | `alph cores` hands out each piece as a message from one boss actor and gets one back. `alph spread` (alph/cores/spread) gives each core a part of its own and lets a core whose part is empty take half of the fullest. C, Go and Rust take the next piece with one atomic add on a counter every core shares. work_fine64 makes every side take 64 at a time. | `alph spread`; the others, against `alph cores` |
| http | alph, C and the Go raw and Rust servers only look for the end of each request. Go net/http and Node parse it whole and set more headers. The C server has a listener per thread; alph accepts on one core and hands connections round. C reads once for each level-triggered readiness; alph hears each socket edge-triggered and reads again only after a full read. The io_uring servers, C and alph ring, keep a multishot accept and a multishot read on each socket with kernel-chosen buffers, copy each answer into a send slot and send a pass's answers in one system call. | alph, C, Go raw, Rust |

Results from one machine are in [docs/bench.md](../docs/bench.md). GPU to GPU needs two GPUs; that
machine has one.
