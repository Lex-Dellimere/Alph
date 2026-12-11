# Benchmarks

Each workload has an alph program and twins in other runtimes that do the same work the way users
of those runtimes write it. `bash bench/build.sh` builds them all into `build/b`, and
`bash bench/run.sh [workload ...]` runs each `RUNS` times (default 5), the sides of a workload
taking turns, and prints for every metric the median with the least and most beside it.

## Rules

- alph builds with `-s --release`, C with `-O2 -march=native`, Rust with `-C opt-level=3 -C
  target-cpu=native`, Go as shipped. The native flags help C and Rust only. The tokio server
  builds with cargo's release profile, link-time optimization and one codegen unit.
- Every program checks its own result (counts, echoed values, exit codes) and prints `FAIL` when
  it is wrong, so no side can skip work.
- Time comes from the monotonic clock inside each program and covers the work only: starting a VM
  or a process is never timed, except in `procs`, where `c_timeit` times every side from outside.
- `cores_busy` is the CPU time the process used over the timed work divided by the wall time. 1.00
  is one core busy the whole time. A side that spins while it waits is fast and shows a high
  number here.
- `peak_kb` is the largest resident set of any process of the run, which `c_peak` reads from the
  kernel when the run ends: the larger of the two processes in `dist`, and the program's whole
  runtime with its buffers on every side.
- Sizes are the same on every side. Every run but `procs` is pinned with `taskset` to the same
  CPUs for all sides: one CPU per physical core, so two threads never share a core. `procs` runs
  each side through `c_timeit` on any CPU.
- Where one side does less work than another, the table below says so and says which side it
  helps.

## Workloads

| Workload | Work | CPUs |
|---|---|---|
| pingpong_same | two actors send a word back and forth 200 000 times, each round trip timed | 1 |
| pingpong_cross | the same with the two on two cores | 2 |
| ring | 10 000 actors pass one token round 100 times | 1 |
| spawn | 200 000 actors started, at most 256 at once, each answers and ends | 1 |
| hold | 100 000 actors alive and waiting at once; `bytes_per_actor` is the growth of the resident set over the count | 1 |
| fanin | 7 producers send 200 000 words each to one consumer | 8 |
| dist | two processes over loopback: 50 000 timed round trips, then 500 000 words streamed with 10 000 in flight | 2 each |
| procs | 2 000 runs of /usr/bin/true, 16 at once | 16 |
| work_coarse | 4 096 pieces of 20 000 integer steps | 8 |
| work_fine | 409 600 pieces of 200 steps, one a handoff | 8 |
| work_fine64 | the same, 64 pieces a handoff | 8 |
| gpu | 20 000 000 pieces of work_fine's steps, on the cores alone and on the cores and the GPU | 8 and the GPU |
| http | 256 keep-alive connections, one request in flight on each, for 5 s; the load runs on 8 other CPUs | 2 for the server |
| http_fresh | the same with a new connection for each request: the load resets each connection after its answer, as a reset leaves no TIME_WAIT to use up its ports, and connects again | 2 for the server |
| restart | a one for one supervisor starts a child that crashed dividing by zero again, 2 000 times, each timed from the crash order to the new child's first word | 1 |

## Differences between the sides

| Workload | Difference | Helps |
|---|---|---|
| all | an alph message is four words copied into a bounded ring: no allocation, no garbage collector, no preemption. Go hands a value through a channel. | alph |
| pingpong_same, ring, spawn, hold | the C rows run the same actors through [c/actors.h](c/actors.h): four-word messages copied into a ring for each actor, pids that go stale when an actor ends, a queue of the actors with mail and a handler called through a pointer for each message. It has none of alph's end hooks, urgent actors or waits for room, and is the floor. `alph solo` builds the same program with ports/solo: its gates take no lock, and a rule proves as it builds that the program starts no thread. `alph solo lean` adds ports/lean, which drops watching, ending from outside, waiting for room and urgent actors, and a rule proves the program does none of them. | C |
| pingpong_cross | alph's idle core spins up to 32 µs before it sleeps, so it never sleeps here and uses two cores. `alph no spin` turns that off. `alph send_last` sleeps too, with the ponger a free actor that the pinger's `send_last` gives mail, so the pinger's core runs it and the ponger's core stays asleep. Go's `locked` row ties each goroutine to a thread, `placed` has the runtime run both on one thread. The C row spins on two cache lines and is the floor. | alph (spin) |
| spawn | an alph actor runs only on a message, so each spawn sends one message more than Go. | the others |
| hold | each alph actor has one message, held in its own 96-byte slot, and has not run: its mailbox of 4 stays untouched. A C actor's message lies in its mailbox of 4. Linux gives this machine's arrays 2 MB pages, so the resident set grows by a little more than the bytes written. Each goroutine has run up to its receive on a channel of its own. The program gives alph its slots and mailboxes; Go grows a stack for each goroutine. An alph actor that has run takes no more memory, as handlers run on the core's stack. | none |
| fanin | an alph producer that finds the mailbox full waits for `ALPH_ROOMY`, which comes once the mailbox is half empty. through lanes it sends itself a word and tries again. Go and Rust block on a channel holding 1 024. Each side keeps the counters of its producers and consumer on lines of their own: Go and Rust on their stacks, alph 128 bytes apart. The C row gives each producer a ring with no lock and is the floor. | Go, Rust |
| dist | the Go rows write 9-byte frames into a TCP stream and read them in a loop: no addressing and no actor behind each one. alph delivers each message to an actor, and alph's link numbers, acks and resends each one over UDP. `alph link sealed` and `go tls 1.3` encrypt, the rest do not. | Go |
| procs | Go and Rust start programs from 16 threads at once, alph and C from one, and `alph proc x8` from a launcher on each of eight cores. ninja runs each command through /bin/sh. alph's child has the kernel reset its signal handlers (CLONE_CLEAR_SIGHAND). alph hears each end through a pidfd in epoll, C through wait(). | Go, Rust |
| work_fine | `alph cores` hands out each piece as a message from one boss actor and gets one back. `alph spread` (alph/cores/spread) gives each core a part of its own and lets a core whose part is empty take half of the fullest. C, Go and Rust take the next piece with one atomic add on a counter every core shares. work_fine64 makes every side take 64 at a time. `alph pieces` (alph/machine) runs the steps as a piece function that `@alph_piece` also writes for four pieces at once, so four chains of steps overlap on a core, and takes batches of its own size in both work_fine rows. | `alph pieces`, `alph spread`; the others, against `alph cores` |
| gpu | `alph cores, gpu` runs the same Mettle function on the cores and as the kernel `@alph_piece` writes, with the last of its 8 cores running the GPU, and each job goes where its measured time is least. No twin uses the GPU, as this machine has no CUDA compiler. `on_gpu_pct` is the share of pieces the GPU did, and `gpu_busy_pct` the mean of nvidia-smi's samples that saw a kernel run. | alph (GPU) |
| http | alph, C and the Go raw and Rust servers only look for the end of each request. Go net/http and Node parse it whole and set more headers. The C and Rust servers have a listener per thread and alph one per core, all on one port, and the kernel gives each new connection to one of them. `rust epoll` is the C epoll server written in Rust with the standard library alone. `rust tokio` is one tokio runtime with two worker threads and one listener, and `rust tokio x2` a runtime and a listener on each of two threads. C reads once for each level-triggered readiness; alph hears each socket edge-triggered and reads again only after a full read. The io_uring servers, C and alph ring, keep a multishot accept and a multishot read on each socket with kernel-chosen buffers, copy each answer into a send slot and send a pass's answers in one system call. | alph, C, Go raw, Rust |

`bash ../../bench/timeline.sh [run_ms] [stop_ms]`, run from `build/b`, shows where pieces run over
time: machine a on 4 cores hands out rounds of 2 000 000 pieces, machine b on 4 more cores has the
GPU, and b is killed `stop_ms` after a's first round. Each round prints its rate, the pieces done on
a and on b, and the GPU's mean busy percent while it ran.

Results from one machine are in [docs/bench.md](../docs/bench.md). GPU to GPU needs two GPUs; that
machine has one.
