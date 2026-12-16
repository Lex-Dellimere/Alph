# the alph layers

alph is an actor runtime written in Mettle. each layer below comes with a short program cut from a file in `examples/` or `tests/`. names and arguments are in [reference.md](reference.md).

an actor is a state and a handler that runs once for each message. a message has `tag`, `from` (the sender's pid), `arg` and `ref` (ties a reply to its request). a pid has a type of its own, `AlphPid`, so the compiler refuses a tag or an arg where a pid goes: one that rides in a message's `arg` is written `(Word)pid` going in and `(AlphPid)m->arg` coming out, and `alph_pid_place(pid)`, `alph_pid_gen(pid)`, `alph_pid_slot(pid)` and `alph_pid_of(place, gen, slot)` take one apart and put one together. a handler returns 0 to go on, `ALPH_END` when finished, or any other value as the reason it failed. any non-zero return ends the actor. the program owns all memory: you hand alph arrays for actor slots and mailboxes.

```mermaid
flowchart TD
  machine["machine and batch"] ==> places["places: cores, GPU, other machines"]
  places ==> cores["cores: one node per thread"]
  places ==> link["link: UDP between machines"]
  cores ==> node["node: one thread"]
  node ==> heap["heap: memory of each actor"]
  machine ==> board["board and tether: a microcontroller"]
```

## words

- **node**: one thread's actors, their mailboxes and the loop that runs them.
- **cores**: a node on each core, a thread each on linux and a hart each on a chip with several.
- **lane**: a ring from one core to another that carries mail between their nodes.
- **gate**: a node's lock and its sleep. a sender leaves mail at the gate and wakes the node.
- **place**: where a job can run: a core, the GPU, another machine or a board.
- **batch**: one kind of work cut into pieces and spread over the places.
- **piece**: one part of a batch. `@alph_piece` writes a function's GPU form at build time.
- **machine**: the layers in one call: cores, link, places and door.
- **door**: a machine's first actor, at a pid every machine can compute, which answers for it.
- **link**: UDP to other machines that delivers each message once and in order. in Erlang a link
  ties two processes so each ends with the other; alph has no such tie. an Erlang monitor is a
  watch here.
- **life**: two things. an actor's life is what happens when it ends: its watchers hear the
  reason. a machine's life is the time its run began, so mail from an earlier run is refused.
- **beat**: the datagram a link sends each peer every 50 ms, which says it is alive.
- **parcel**: bytes that travel with a message.
- **seal**: encryption on a link. `seal` takes one key for all machines, `pairs` a key per
  machine with a Noise KK handshake.
- **tether**: a node tied to one other machine by a line of bytes, such as a serial port.
- **board**: a microcontroller running a node at the end of a tether.

## building

each layer is one import, such as `alph/machine/machine`, `alph/cores/cores`, `alph/time/time` or `alph/link/link`. map alph in your program's `mettle.deps`, then pick a port with `-I`: `ports/host` for x86-64 Linux, `ports/arm64` or `ports/riscv64` before it for 64-bit ARM or RISC-V Linux, `ports/mcu` for a board with no OS.

```text
alph=<path to alph>/src
```

alph's own files import each other as `alph/...`, and the compiler reads the `mettle.deps` it finds
walking up from the importing file, so alph's folder needs one of its own holding `alph=./src`.
`./check.sh` writes it; in a fresh clone write it by hand. mlsp in an editor finds the port when your
`mettle.deps` also maps `port=<path to alph>/ports/host/port`.

```bash
mettle --build -s --release examples/count.mettle -I ports/host -o count
```

build with `-s`. without it the compiler turns a failed check (a bad index, a division by zero) into an exit that alph cannot catch.

on 64-bit ARM Linux put `-I ports/arm64` before `-I ports/host`, and link the object with the compiler's hosted runtime as `check.sh` does. on 64-bit RISC-V Linux the compiler builds the program by itself:

```bash
mettle --build -s examples/count.mettle --target riscv64-linux -I ports/riscv64 -I ports/host -o count
```

no guard takes a thread back from a crash on RISC-V Linux, so a crash there ends the program.

## machines and batches

`AlphMachine` sets up the layers below in one call and spreads work over cores, the GPU and other machines. from [examples/primes.mettle](../examples/primes.mettle):

```mettle
import "alph/actor/actor";
import "alph/machine/machine";
import "alph/gpu/gpu";

@align(64) var g_m: AlphMachine;

@alph_piece fn primes_in(chunk: Word) -> Word {
  ...
  return found;
}

fn counted(chunk: Word, found: Word, ctx: rawptr) {
  g_primes = g_primes + found;
}

fn main() -> int32 {
  g_m.init(4, 0, true);             // four cores: one hands out, two work, one runs the gpu
  primes_in__on(&g_m, PRIMES);      // primes_in on the cores and as a gpu kernel
  var undone: Word = g_m.pieces(PRIMES, CHUNKS, &counted, 0);
  g_m.shut();
  return 0;
}
```

- a piece is a function from a number to a number. `pieces` returns how many were not done, and `rows_by` how many each way did. call it from the program's main thread.
- `@alph_piece` on a piece writes `f__on(&m, kind)`, which sets the kind up with `piece`, with `piece_rows`, a loop over a job's pieces that calls `f` directly so the compiler can inline it, and with a GPU way that runs `f` as a kernel, so each job goes to whichever finishes it first. 20 million pieces of a short hash take 6 ms through `f__on` and 36 ms through `piece` alone, on a machine of four cores. it takes `fn(n: Word) -> Word`, `fn(n: Word, bytes: uint8*, each: Word) -> Word` for `pieces_of`, or `fn(n: Word, x: T*) -> Word`, for which `f__all(&m, kind, items, outs)` runs `f` on each item of an array. the build refuses a piece that is not pure, as the GPU cannot reach the program's memory. with no GPU every piece runs on the cores. `g_m.piece(PRIMES, &primes_in)` alone gives the cores only.
- a piece of integers gives the same answers whichever way ran it. a GPU may round floats otherwise than the cores, so `f__on_exact(&m, kind)` keeps a piece that holds a float on the cores, and its answers are then the same bits on every run.
- `pieces_into(kind, outs)` does a piece for each entry of `outs`, puts its answer there and calls nothing for it. the entries of pieces not done may hold anything. a job then holds a quarter of a millisecond of work, where `pieces` stops at 512 pieces. either holds at most 127 when the machine has peers. `pieces_of_into(kind, bytes, each, outs)` does the same for `pieces_of(kind, bytes, each, took, ctx)`, which does a piece for each `each` bytes.
- by default each run goes where its measured time is least, so where a piece runs can change from run to run. `m.rule(kind, gpu_from)`, after `piece_gpu`, decides by the count of a call alone: a call of `gpu_from` pieces or more runs on the GPU while its way works, a smaller one on the cores, and none on another machine. `rule(kind, 0)` goes back to measured times.
- `piece_gpu(kind, run, outs)` gives a kind a GPU way that does many pieces in one call, with `outs` for its answers. its jobs double in size, up to half of `outs`, while each takes less than a millisecond. with long buffers on both machines, two jobs at a time for another machine grow the same way, so a GPU there gets long runs too. see [tests/t_far_gpu.mettle](../tests/t_far_gpu.mettle).
- `kind(kind, cpu, gpu)` and `work(kind, total, fill, took, ctx)` are for jobs that carry data or have a GPU way. a kind is 0 to 7, and 0 stands for a way a kind does not have.
- the sizes are fixed: 1 to 16 cores, 64 actors a core, 16 messages a mailbox, 8 kinds. `time` holds 128 timers and keeps 64 of them for the machine's own clocks.
- `peer(first, count, ip, port)` adds another machine, up to 32 (`ALPH_PEERS`), and `start(port)` joins them. `share(kind)` shares a kind with them. `board(first, count)` adds a microcontroller.
- a machine takes another's job only while one of its cores has room, and a board's or one done at most once always. a machine refused for room is sent half as many jobs and asked again after a rest that doubles with each refusal, as TCP backs off. it is sent two jobs at first and one more for each answer.
- every half second a machine asks again for each worker it should know on another machine that is up, every four seconds where that machine has none of the kind or refused it, and an answer that finds no room on the way back waits to be sent again, so neither is lost to a full mailbox.
- `find(port, ip)` before `start` finds the other machines with no `peer` calls. each machine says where it is once a second on that UDP port, sent to `ip`: `alph_ip4(255, 255, 255, 255)` for the LAN or `alph_ip4(127, 255, 255, 255)` for one host. see [tests/t_find.mettle](../tests/t_find.mettle).
- `now()` is one time in nanoseconds on all machines, and `apart()` is how far it may be off, or -1 before the first answer. after the first answer it never goes back: a correction back makes it run at half speed until it agrees. measure a span with two readings on one machine.

a program that does other things while the work runs has an actor own an `AlphBatch`, as [examples/share.mettle](../examples/share.mettle) does:

```mettle
g_batch.begin(a, PRIMES, CHUNKS, &each_chunk, &counted, 0);  // from the boss actor
if (g_batch.took(a, m) && g_batch.over()) {
  a->cores()->stop();
}
```

- call `m.batch(&batch)` after the last `peer` and `board`, or with `find` once the machines are found. a machine's batches share 512 slots, two for each core they can use and 16 more. a batch made with `init(places)` has room for 16 pieces out, and `wide(slots, count)` gives it more.
- pass the batch every message the actor gets. `took(a, m)` is true when the message was the batch's.
- a piece no place can run comes back with `job->status == ALPH_GONE`. a piece that could not be placed, or whose machine was lost, is handed out again.

## nodes

a node runs actors on one thread. from [examples/count.mettle](../examples/count.mettle):

```mettle
import "alph/actor/actor";

fn counter(a: AlphActor*, m: AlphMsg*) -> Word {
  var c: Counter* = (Counter*)a->state;
  c->total = c->total + m->arg;
  if (c->total >= 6) {
    a->node->stop();
  }
  return 0;
}

fn main() -> int32 {
  g_node.init(g_actors, g_mail);
  var pid = g_node.spawn(&counter, (rawptr)&c);
  for i in 1..4 {
    g_node.send(pid, ADD, (Word)i);
  }
  g_node.run();
  return 0;
}
```

- `init(actors, mail)` gives each actor an even share of `mail` as its mailbox. `spawn(handler, state)` returns 0 when every slot is taken.
- `ask` sends a request and returns its ref, and `reply(m, tag, arg)` answers with the same ref.
- a send returns `ALPH_OK` or a refusal. `ALPH_FULL` means the mailbox is full and the message was not delivered, so keep the work and try again later. `ALPH_GONE` means there is no such actor.
- after `ALPH_FULL`, `a->room(to)` returns `ALPH_OK` and `to`'s node sends `a` `ALPH_ROOMY`, with `to` in `arg`, once that mailbox is half empty or `to` ends. it returns `ALPH_ROOMY` when the mailbox has room already, and `ALPH_FULL` when the node keeps no entry free, when `to` is on another machine, and on a board (ports/mcu and ports/harts): then send yourself a message to try again. `g_node.rooms(g_rooms)` gives the node an entry for each of `g_rooms` before `run`, and `g_cores.rooms(g_rooms)` shares them among the cores. `ALPH_ROOMY` goes as any message does, so a waiter whose own mailbox is full then misses it. see [tests/t_room.mettle](../tests/t_room.mettle).
- the send calls `forbids alloc`: a node's and an actor's `send`, `send_last`, `put`, `put_words`, `put_near`, `put_args`, `ask` and `reply`, the cores' `send`, `guest_send` and `guest_args`, a group's `send`, a link's `send_bytes`, `send_long`, `send_much` and `send_with`, a tether's `send`, a ring's `send` and `write`, and a table's `put`. a hook a program gives the send path, such as a node's `far`, a link's `beyond`, `seal` and `open` or a gate's `rouse`, is typed `with syscall, asm`, so one that allocates stops the build. see [tests/refused/far_alloc.mettle](../tests/refused/far_alloc.mettle).
- a handler that crashes ends its actor with `ALPH_CRASHED` and the node goes on. this works on Linux on x86 in a program built with `-s`, and on ARM64 with a compiler whose failed checks reach the crash handler.
- `urgent(pid, true)` makes an actor run before every waiting actor that is not urgent, from the
  next time it waits. urgent actors run in the order they came, and one that always has mail keeps
  the others waiting. `g_cores.urgent(pid, on)` finds the actor's core. see
  [tests/t_urgent.mettle](../tests/t_urgent.mettle).

### typed messages

`@alph_message` on a struct with no pointers that fits a Word, 8 bytes on a host and 4 on a 32-bit
board, gives it a tag of its own and calls that need no cast. from
[tests/t_message.mettle](../tests/t_message.mettle):

```mettle
import "alph/actor/message";

@alph_message struct Move {
  x: int32;
  y: int32;
}

fn walker(a: AlphActor*, m: AlphMsg*) -> Word {
  if (Move__is(m)) {
    var v: Move = Move__of(m);
    var r: Moved = { steps: (uint16)(v.x + v.y), ok: v.x >= 0 };
    r.reply(a, m);
  }
  return 0;
}
```

- `v.send(a, to)`, `v.ask(a, to)` and `v.reply(a, m)` send from actor `a`.
- `T__tag` is the tag, made from the struct's module and name, so it is the same on every
  machine. it lies from 2^30 to 2^31 - 1, which a board's Word and a tether's 32 bits hold.
  `T__word(v)` is the word it travels in, for `node.send(pid, T__tag, T__word(v))`.
- a struct larger than the machine's Word or with a pointer stops the build and says why. a
  tether carries 32 bits of a message's arg, so a message that crosses one fits 4 bytes.

## several cores

`AlphCores` runs one node per thread. an actor sends to a pid on another core the same way as to one on its own. from [examples/spread.mettle](../examples/spread.mettle):

```mettle
import "alph/cores/cores";

g_cores.init(g_core, g_actors, g_mail);
for i in 0..CORES {
  b.workers[i] = g_cores.spawn_on((Word)i, &worker, 0);
}
g_cores.send(g_cores.spawn(&boss, (rawptr)&b), GO, 0);
g_cores.run();
```

- declare the array of cores `@align(64) var g_core: AlphCore[n];`, or an AlphMachine `@align(64)`, so every core lies on its cache lines alike: a core array that starts elsewhere runs pingpong_cross 25% slower on some builds.
- `init` starts a core for each entry of the array it is given. a count chosen at run time passes part of each array, `{ data: &g_core[0], length: count }` and the matching parts of actors and mail: the whole array starts every core it holds.
- `run()` runs the first core on this thread and the rest on threads of their own, until `stop()`. a thread keeps its stack from one `run` to the next: `alph_thread_stack(bytes)` from `port/cpu`, called before the first, sets it, 1 MB when not called. `alph_cpu_release()` ends the kept threads once a program is done with alph; a later `run` starts new ones.
- `spawn_free(handler, state)` and `spawn_free_on(core, handler, state)` make an actor that an idle core may run while it waits behind others on its own core. its pid and mail stay where it was spawned, and it runs on one core at a time. a free actor must not keep state that belongs to a thread, such as a GPU context or a poll of its own. `send_last(to, tag, arg)` is a send for the end of a handler: a free actor it gives mail runs on the sender's thread once that turn ends, unless its own core runs it first, so a core that sleeps is not woken. the rest of the turn runs before it. see [tests/t_lend.mettle](../tests/t_lend.mettle) and [bench/alph/pingpong_cross_last.mettle](../bench/alph/pingpong_cross_last.mettle).
- when cores send each other a lot, `g_cores.lanes(g_lanes, g_letters)` (Linux only, from `alph/cores/lanes`, after `init` and before `run`) gives each pair of cores a ring with no lock. it needs a lane for each pair of cores, `count * count`, and shares the letters evenly between them. it returns false when the lanes are too few or a lane would hold no letter.
- with lanes a send to another core returns `ALPH_OK` once the message is in the lane and `ALPH_FULL` when the lane is full, never `ALPH_GONE`. a message for a gone actor is dropped on arrival.
- what needs a node's gate says so in its signature: `deliver` and the other calls for code inside the gate carry `requires AlphGated`, and what enters the gate carries `provides AlphGated`. the compiler follows every call, so a handler, which runs outside the gate, or a `main` that calls one of them stops the build with the chain of calls. it costs the built program nothing.
- `import "alph/rule/rule";` makes the compiler check three claims about alph's own code on every build, at no cost to the built program. it asks the system for memory only in its named places: a thread's stack, memory the GPU shares, what `alph/record/show` prints and the functions that run while a program compiles, so a send, a turn, a lane or a link call allocates nothing. no function of it calls itself, directly or round a ring of calls, so a turn's stack has a depth the program can know. and its system calls sit in the ports and in the layers named for a device (`poll`, `ring`, `file`, `record/file`, `tether/relay`, `link`), so the layers that carry messages need nothing else from a new system. a change that broke one would stop the build with the line. the import brings the names of `std/rule` with it (`Program`, `Machine`, `Function` and others), so a program with a type of one of those names cannot use it. see [tests/t_rule.mettle](../tests/t_rule.mettle).
- `g_cores.pin()` before `run` (Linux only) keeps each core's thread on a cpu of its own during every run: the cpus the calling thread may use, one of each physical core first. it returns false and places none when those are fewer than the cores. left alone, the kernel may run two cores' threads on one cpu while another cpu is idle. a placed core cannot leave a cpu that another program takes, so use it where the cpus are the program's own. see [tests/t_pin.mettle](../tests/t_pin.mettle).
- one thread that runs no core, such as one that reads a device, can have lanes of its own: `g_cores.guest(g_guest_lanes, g_guest_letters)` after `lanes`, with one lane a core and the letters shared evenly. from that thread `g_cores.guest_send(pid, &m)` sends with no lock and wakes a sleeping core, and `g_cores.guest_args(pid, &m, args)` sends one message for each of `args`, that differ in `arg` alone, and returns how many the lane took. see [tests/t_cross.mettle](../tests/t_cross.mettle).
- `g_cores.spread(&g_spread, count, chunk, &work, ctx, pid, tag)` (from `alph/cores/spread`) runs `work(ctx, from, to, runner)` over indices 0 to count - 1 on every core and sends `tag` to `pid` once all are done. `runner` numbers the runners from 0, so each can keep its own sum. each runner starts with an equal part of the chunks, takes them in order with a swap no other core touches, and once its part is empty takes the back half of the fullest part. a core does up to 64 chunks before its other actors run. see [tests/t_spread.mettle](../tests/t_spread.mettle).

## timers

`AlphTime` sends a message later. from [examples/mcu/blink.mettle](../examples/mcu/blink.mettle):

```mettle
g_time.init(&g_node, g_timers);
g_time.after(1, clock_pid, TICK, 0);  // the clock actor sets its own next timer the same way
```

- `after(ms, to, tag, arg)` never sends early and may send up to a tick late. it returns the timer's ref, or `ALPH_FULL`. the message comes from pid 0 with that ref in `m->ref`.
- every timer operation looks at every slot, which suits tens of timers. for thousands use `AlphWheel` from `alph/time/wheel`, which has the same `after`, `cancel` and `stop` and a power of two count of spokes. a turn of the wheel is a tick for each spoke, 256 ms for 256 spokes on Linux, and should be longer than most delays.
- a tick is a millisecond on Linux and 1,024 µs on a board. on Linux each `AlphTime` and `AlphWheel` has a thread of its own that sleeps until its next timer.
- `keep(count)` holds count timers back from `after`, and only `after_kept` takes them. a machine keeps its own clocks running this way while the program uses the rest.

## sockets

`AlphPoll` sends a message when a socket, or any file descriptor, is ready. a handler never waits, and the TCP calls in `port/net` never wait either. from the echo server in [examples/talk.mettle](../examples/talk.mettle):

```mettle
fn echo(a: AlphActor*, m: AlphMsg*) -> Word {
  var c: Conn* = (Conn*)a->state;
  var got: int64 = alph_read(c->fd, &c->bytes[0], 64);
  if (got == ALPH_LATER) {
    g_poll.want(c->fd, ALPH_READ, a->pid, READY);
    return 0;
  }
  ...
}
```

- `want(fd, what, to, tag)` asks for one message when `fd` is ready for `ALPH_READ`, `ALPH_WRITE` or `ALPH_READ_WRITE`. `arg` is the descriptor and `ref` is what it is ready for, with `ALPH_ERROR` on failure. ask again for the next one. the descriptor is then `to`'s: alph closes it when `to` fails, if `to` is on the poll's node, and at its next event once `to` has ended without `forget`. `close(fd)` forgets and closes it in one system call, and `forget(fd)` only forgets.
- `hear(fd, what, to, tag)` asks once for a message each time the descriptor becomes ready. the actor must then read until a read gives fewer bytes than it had room for, and write until a write takes fewer than it was given.
- `init(node, ears)` gives the poll a thread of its own, with an ear for each descriptor asked about at a time. `init_own(&core.node, ears)` gives a core a poll with no thread: the core waits in the kernel for its descriptors when it has nothing to run, and looks for them between turns when it has. [examples/web.mettle](../examples/web.mettle) serves HTTP from two cores this way, each connection's actor on the core whose poll hears its socket.
- `AlphRing` gives a core an io_uring of its own in place of a poll, on Linux 6.1 and later. `accept(listener, to, tag)` and `recv(fd, to, tag)` stay asked for, so each connection and each read comes as a message with no further call. a read's bytes sit in a buffer the kernel chose: `bytes(ref)` gives it as a slice and `give(ref)` hands it back. `write(fd, bytes)` sends a copy, and `send(fd, bytes, to, tag)` sends bytes that must stay until its message comes. each takes one of the notes `outs(notes, slots)` gives, and `write` copies into the note's even share of the slots, and the sends of one descriptor go out one at a time in the order asked, since two in flight can interleave their bytes. `write` and `send` return `ALPH_FULL` when no note is free or the descriptor holds `most(n)` notes already, so a peer that does not read holds at most `n` of them. after `ALPH_FULL`, `room(fd, to, tag)` sends `to` `tag` with `fd` in `arg` once that descriptor takes one again, or returns `ALPH_ROOMY` when it does now. see [tests/t_ring_room.mettle](../tests/t_ring_room.mettle). asking `recv` again for a descriptor sends what comes after to the new actor. `accept` sets `TCP_NODELAY` on the listener, and each connection it gives keeps it. close a descriptor the ring has asked for with `close`: closed elsewhere, its requests keep the socket open. the core sends a turn's writes and takes in what came with one system call. only the core's own actors, spawned without `spawn_free`, may use it. `init(node, entries, fds, held, bufs, size)` cuts `bufs` into buffers of `size` bytes and returns `ALPH_GONE` on a kernel without io_uring. see [tests/t_ring.mettle](../tests/t_ring.mettle) and [bench/alph/http_ring.mettle](../bench/alph/http_ring.mettle).
- `alph_signal_fd(mask)` from `port/signal` blocks the signals in `mask` (bit n for signal n) and returns a descriptor that is ready when one comes, so a `SIGTERM` reaches an actor as a message and the program can shut down in order. alph's own threads never take these signals, so it may come after the `init` calls, but threads of your own started before it can still take them. `alph_signal_next(fd)` gives each signal that came, then 0.
- `alph_proc_run(&p)` from `port/proc` starts the program `p.argv` names, found along `PATH` when its first word has no slash, and returns 0 or `ALPH_NO_PROGRAM`. `p.init(argv)` gives it this program's descriptors, environment and folder. set `p.envp`, `p.dir` and `p.io[0]` to `p.io[2]` (a descriptor, `ALPH_PROC_PIPE` or `ALPH_PROC_NULL`) to change them. after the start `p.ends` holds this program's nonblocking end of each pipe, and `p.ended` is a descriptor that is ready for reading when the program ends. `alph_proc_result(p.ended)` gives its exit status, `ALPH_KILLED` plus the signal that ended it, or `ALPH_RUNNING`. `p.group = true` puts it in a group of its own, and `alph_proc_kill(&p, signal)` then signals the whole group. `alph_proc_close(&p)` closes what the start gave. `alph_proc_start(command)` runs `/bin/sh -c command` and returns `ended` alone. programs get only a `PATH` unless you call `alph_proc_env(argv + argc + 1)` in `main`, and none of alph's descriptors.

## files

`AlphFiles` gives actors file IO. helper threads make the calls that can block, and each answer comes back as a message with the caller's tag, the system call's result in `arg` (`-errno` on failure) and the ref the call returned. asks on one descriptor or one path are done in the order they were made. a read the page cache can serve, with no other ask on its file waiting, is done on the asking core and answered at once.

```mettle
var g_files: AlphFiles;
var g_asks: AlphFileAsk[64];

g_files.init(&g_cores, g_asks, 2);  // 64 calls in flight, 2 helper threads
var ref: Word = g_files.read(a, fd, buf, 0, READ);
```

- `open(a, path, flags, mode, tag)`, `close`, `read(a, fd, bytes, at, tag)`, `write`, `sync`, `size`, `rename(a, from, to, tag)` and `remove(a, path, tag)` each return a ref, or `ALPH_FULL` when every ask is in use. paths and buffers must stay as they are until the answer comes.
- `stop()` ends the helpers. no answer comes after it.

## watching and restarting actors

`AlphLife` tells an actor when another ends and why, and restarts a failed actor with the same pid. it works with `AlphCores`, so it is for the host port. set it up after the cores and before they run:

```mettle
g_life.init(&g_cores, g_watches, g_keeps);
var ref: Word = g_life.watch(watcher, far);
g_life.keep(kept, &mortal_reset, 2);
g_life.tie(reader, parser);
```

- `watch(watcher, target)` sends the watcher `ALPH_ENDED` when the target ends. `from` is the actor that ended, `arg` the reason and `ref` the ref `watch` returned. it returns `ALPH_GONE` when the target is already gone.
- the reason is what the handler returned: `ALPH_END`, a failure value, `ALPH_CRASHED`, or `ALPH_LOST` when its machine was lost.
- `keep(pid, reset, times)` restarts an actor that fails or crashes: alph calls `reset(state)` and the actor goes on with its pid and its mail. after `times` restarts it ends and its watchers are told. an actor that returns `ALPH_END` is not restarted.
- `tie(a, b)` ties two actors on these cores: when one ends with any reason but `ALPH_END`, the
  other ends with `ALPH_TIED`, so a chain of ties ends whole. a kept actor that fails and goes on
  leaves its ties alone. `untie(a, b)` undoes a tie, and a tie takes two watches.
- if a watcher's mailbox is full the news waits. call `g_life.settle()` now and then in a program that fills them.
- `g_cores.end(pid, why)` ends an actor from outside at its next turn: its mail is dropped and its watchers are told `why`. a handler that is running is never cut short, so one that never returns cannot be ended. a kept actor ended with `ALPH_STOPPED` is not restarted.
- `g_cores.limit(ms, to)` (Linux only, before `run`) tells the actor `to`, with `ALPH_OVERDUE` and the pid, when a handler has run for `ms` or up to half as long again. a send that handler then makes ends its turn with the reason `ALPH_STUCK`, as a crash would, and so does `a->pace()`, which a long loop that sends nothing calls each time round for the cost of a load and a test. a handler that does neither runs on: alph stops a thread only at a send or a pace, where no lock of the program or the system is held.

## supervisors

`AlphSup` starts a list of children in order, starts them again when they end, and stops them last first. it watches them through an `AlphLife`, which needs a free watch for each child:

```mettle
g_sup.init(&g_cores, &g_life, &g_time, g_children, ALPH_ONE_FOR_ALL);
g_sup.limit(3, 5000);
var sup: Word = g_sup.start(0);
```

- a child is an `AlphChild`: `handle`, `state`, `fresh` (called on `state` before each start, or 0), `core` (-1 for the core with fewest actors) and `restart`. it is sent `ALPH_BEGIN` with its place in the list when it starts.
- `ALPH_PERMANENT` children start again however they end, `ALPH_TRANSIENT` ones only after a failure (anything but `ALPH_END`), `ALPH_TEMPORARY` ones never.
- `ALPH_ONE_FOR_ONE` starts again only the child that ended. `ALPH_ONE_FOR_ALL` stops the others and starts them all. `ALPH_REST_FOR_ONE` stops the children after it and starts it and them.
- more than `most` starts again within `period_ms` (3 in 5 seconds by default) and the supervisor stops its children and ends with `ALPH_GAVE_UP`, which its own supervisor sees as a failure. a supervisor is a child like any other: give `alph_sup_run` as the handle and its `AlphSup` as the state.
- children are stopped one at a time, the last first, with `ALPH_QUIT`, to which a child returns `ALPH_END`. with a time given, one that has not ended `stop_ms` later (5000 by default) is ended with `ALPH_STOPPED`, except a child that is a supervisor, which gets as long as it needs. send the supervisor `ALPH_QUIT` to stop it and its children. a supervisor ended from outside leaves its children running until it starts again, when it stops them first.

see [tests/t_sup.mettle](../tests/t_sup.mettle).

## groups

`AlphGroups` keeps sets of pids under numbers the program picks, so one call sends to each pid in a set. the program hands it an array of `AlphMember`, one for each pid in each group:

```mettle
import "alph/group/group";

g_groups.init(g_members);
g_groups.join(NEWS, pid);
var took: Word = g_groups.send(a, NEWS, TICK, 0);  // in the handler of actor a
```

- `join(group, pid)` returns `ALPH_FULL` when every member slot is in use. a pid joins a group once however often it asks.
- `send(a, group, tag, arg)` sends from `a` to each member and returns how many took it. a member whose actor ended leaves the group there. one with a full mailbox misses that message, as does one on a machine that has yet to ack 1,024 messages from this one, so a group with many members on one other machine needs a receiver there that passes the message on.
- a mailbox holds `room` messages, so sending each piece of a stream to a group loses pieces once a member falls that far behind, and `send` does not say which member missed one. to fan out data, keep it where the members can read it and send each member at most one message until it answers, as `AlphPoll` folds what is ready into one message.
- `leave(group, pid)` and `leave_all(pid)` take a pid out. `members(group, pids)` copies as many pids as `pids` holds and returns how many the group has.
- a member on another machine leaves when the link loses that machine. one whose actor there ended stays until it leaves, since the link takes the send without asking the actor.

see [tests/t_group.mettle](../tests/t_group.mettle).

## tables

`AlphTable` maps words to words in an array of `AlphTableGroup` the program hands it, 8 slots a
group. any thread or actor reads it without a lock, and writers take turns:

```mettle
import "alph/table/table";

g_sessions.init(g_groups);  // 1,024 groups: 8,192 slots, 7,168 keys at most
g_sessions.put(id, (Word)(int64)session);
var at: Word = 0;
if (g_sessions.get(id, &at)) {
  var s: Session* = (Session*)(int64)at;
}
```

- `put(key, value)` puts or replaces and returns `ALPH_OK`, or `ALPH_FULL` when keys fill 7 slots
  in 8, or 27 in 32 while the slots of taken keys fill the rest. `take(key)` returns whether the
  key was there. `count()` is how many keys it holds.
- `get` reads a value whole, from before a change or after it. a reader that meets a writer in the
  same group of 8 reads again.
- a take marks its slot GONE, and later puts reuse it. when GONE slots fill 1 in 32, a put moves
  keys nearer where their search starts and makes the GONE slots EMPTY. a reader that misses a key
  during a move searches again.
- it runs on linux on x86, ARM64 and 64-bit RISC-V, whose ports give it atomic loads. see
  [tests/t_table.mettle](../tests/t_table.mettle).

## actor memory

`AlphHeaps` gives each actor blocks from pages of its own and takes all the pages back when the actor ends, fails or crashes. the program hands it the memory and one `AlphHeap` for each actor slot, then adds each node before it runs. it works on a board too.

```mettle
import "alph/heap/heap";

g_heaps.init(g_heap, g_memory, 4096);
g_heaps.add(&g_core[0].node);
g_heaps.add(&g_core[1].node);

var p: rawptr = g_heaps.alloc(a, 100);  // in the handler of actor a
g_heaps.free(a, p);
```

- `alloc(a, size)` gives `size` bytes on a 16-byte line, or 0 when `size` is more than a page less 16 bytes, the actor is at its limit or no page is left. the bytes are not zeroed: a block holds what its last owner left there, so set every field.
- `limit(a, bytes)` caps the pages the actor holds until it ends. `held(a)` is the bytes of pages it holds.
- only the actor's own handler calls `alloc`, `free`, `limit` and `held`, and it frees only its own blocks, each once. a block freed twice or by another actor is given out twice.
- a kept actor starts again with no pages.
- `m.memory(memory, page)` sets this up for every core of a machine, and a handler calls `g_m.heaps.alloc(a, size)`. see [examples/heap.mettle](../examples/heap.mettle).

## message records

`AlphRecord` holds the last messages a node ran, for reading after something goes wrong. it is for the host port.

```mettle
import "alph/record/record";

g_record.init(g_memory);  // returns how many messages it holds
g_record.on(&g_node);
```

- `alph_record_file(path, bytes)` from `alph/record/file` opens a file as the record's memory, so it survives a kill. `alph_records_open` reads it back. [examples/record.mettle](../examples/record.mettle) does both.

## places and jobs

`AlphPlaces` sends a job to the place where it will finish first: a core, the GPU or another machine. it is for x86-64 Linux. a place is an actor that runs jobs one way on a core you give it, and a GPU place needs a core to itself. a GPU place takes jobs for the cores once every kind's GPU way has failed, as it does on a machine with no GPU.

```mettle
g_places.init(g_seats, g_kinds);
g_places.kind(EITHER, &tile_on_core, &tile_on_gpu);
g_places.on_core(&g_cores, 1, ALPH_CPU);
g_places.on_core(&g_cores, 4, ALPH_GPU);
```

- a way is `fn(job: AlphJob*) -> Word` that reads `job->in` and sets `job->out`. it returns 0, or non-zero when it cannot run here and the job goes another way.
- both ways should call the same Mettle code.
- `ask(a, job)` returns the request's ref, `ALPH_FULL` when the place's mailbox is full, or `ALPH_GONE` when no place runs the kind. the job stays yours after a refusal.
- from a successful `ask` to `ALPH_DONE` the job belongs to alph. take it off your own lists first, because alph uses its `next` field.
- `rule(kind, gpu_from)`, called after `kind`, sends a job by its `size` alone: `gpu_from` or more to the GPU while its way works, less to the cores, none to another machine. 0 goes back to measured times.
- `bring(kind, function)`, called after `kind`, brings data from the GPU to the host so a core can run the job. without it a job whose data is on the GPU runs only there. [examples/render.mettle](../examples/render.mettle) uses it.

## other machines

`AlphLink` sends messages between machines over UDP. each machine owns a run of place numbers, and a pid says which machine its actor is on. [examples/far.mettle](../examples/far.mettle) sets up one machine like this:

```mettle
fn machine(m: Machine*, first: Word, other: Word, ip: uint32, port: int64) {
  m->cores.init(
    { data: &m->core[0], length: 3 },
    { data: &m->actors[0], length: 12 },
    { data: &m->mail[0], length: 192 }
  );
  m->link.init(&m->cores, first, { data: &m->peers[0], length: 1 });
  m->link.peer(other, 3, ip, port);
  m->names.init({ data: &m->name_slots[0], length: 2 });
  m->life.init(&m->cores, { data: &m->watches[0], length: 2 }, { data: &m->keeps[0], length: 1 });
  m->door.init(&m->cores, &m->link, &m->names, &m->life);
}
```

an array that is a field of a struct is passed as a slice written out, `{ data: &m->core[0], length: 3 }`: passed as itself, Mettle gives the call a copy ([Mettle issue 335](https://github.com/The-Mettle-Project/Mettle/issues/335)).

after this, spawn your actors and call `link.start(port)`.

- call `link.init` before the first spawn. the door must be the first actor spawned, after the link, names and lives are set up and before the link starts.
- `link.start_on(port, core)` runs the link on one of the cores, with no thread of its own. that core sleeps on the port, so a message from another machine for an actor there wakes one thread, and a busy core looks at the port every 20 µs. a handler that runs long on that core holds the link up: acks wait, and other machines send again. call it before the cores run, on a core with no poll of its own. after `start_on`, `close` before `start`.
- `link.watch(pid)` names the actor sent `ALPH_UP` and `ALPH_DOWN` with the machine's first place in `arg`. set it before `start`.
- `link.on_room(pid)` names the actor sent `ALPH_ROOM` once a refused send would go: with a machine's first place in `arg` when that machine has room again after a send to it found too much waiting, and with -1 when parcels are free again after a send found none. the door sets it and keeps its answers until then.
- messages between two machines that are both up arrive once and in order. a send to a machine that is down returns `ALPH_GONE`, and `ALPH_FULL` when too many messages wait for it.
- what is not acked in time is sent again. the wait is the timed round trip plus four times its spread, 2 ms at least, and doubles each time in a row.
- a machine keeps what comes after a lost message, and each ack says what it holds, so the sender sends again only what was lost. bytes, of a parcel or a piece of a long message, are kept in a parcel while more than half the pool is free.
- a link takes up to 1,024 messages for each machine and puts up to `cwnd` of them on the wire, as TCP does: 16 at first, more as acks come, half on a loss. a machine acks once it has read what came together and owes two acks or more, and within 1 ms a single message no answer carries.
- several messages to one machine go in one system call as datagrams the kernel cuts apart (UDP GSO), and an unsealed link asks the kernel to join a sender's datagrams (UDP GRO), so one read takes several.
- a message for a full mailbox waits at the link, up to 1,024 of them, while the machine's other mail goes on. each beat says how many more can wait, 64 at least, and the sender puts no more than that on the wire past the beat's ack. a message that still finds them full is sent again for half a second at most, then dropped.
- call `parcels(pool)` and `longs(buffers, memory)` before `start`. each long buffer gets an even share of the memory.
- `AlphSeal` encrypts and signs every datagram with one 32-byte key held by every machine. call `g_a_seal.init(&g_a_link, &key[0])` after the link's `init` and before `start`. it needs the cryptex package in `mettle.deps`.
- `AlphSealPairs` gives each machine a secret key of its own. two machines agree their keys with a Noise KK handshake when one first has something to send, and a machine whose public key is not listed is refused. call `pairs.init(&link, &secret[0], pairs)` and then `pairs.add(first, &public[0])` for each other machine, before `start`. `alph_seal_public(secret, out)` gives the public key of a secret one. when one side's keys stop opening the other's datagrams, the two agree new keys within 200 ms. a datagram that opens under a machine's key moves that machine's address to where it came from. see [tests/t_pairs.mettle](../tests/t_pairs.mettle).
- `door.find(a, place, name)` answers `ALPH_HERE` with the pid in `arg`, or 0 when there is no such name.
- `door.watch(watcher, target)` works for an actor on any machine. if that machine is lost, the target ended with `ALPH_LOST`.
- `door.tie(a, b)` ties `a`, an actor here, to `b` on any machine, as `tie` does. across machines either one also ends with `ALPH_TIED` when the other's machine is lost or has no room for its half.

### jobs on other machines

a worker actor on another machine is one more place, with a time of its own:

```mettle
g_places.kind(PRIMES, &primes_here, 0);
g_boss.far_place = g_places.on_core(&g_boss_machine.cores, 0, ALPH_FAR);
g_places.far(PRIMES, b->helper);                     // after kind
g_boss_machine.door.watch(b->far_place, b->helper);
```

- the worker gets `ALPH_WORK` with the job's `in` in `arg` and answers `ALPH_WORKED` with the out. in the `ALPH_DONE` answer, `way` is `ALPH_FAR`.
- a job the other machine has not answered after eight times its usual time, and a second at least, is given up on and placed again. `g_places.patience(ms)` sets that least wait: a slow line or board wants more.
- with long buffers on every machine, a job carries and gives back as many bytes as one buffer holds:

```mettle
g_m.longs(g_memory, 80000);  // long buffers of 80,000 bytes, as many as fit, 16 at most
g_m.gives(BLUR, 64000);             // a BLUR job gives back up to 64,000 bytes
```

- call both on every machine before `start`. a job's bytes, what it gives back and eight bytes more must fit a buffer. a machine whose buffers are too small refuses the job, and it is done where it fits. see [examples/frames.mettle](../examples/frames.mettle).

## microcontrollers

the `mcu` port runs the core and timers on one hart with no OS. `Word` is 32 bits, a node holds up to 1,024 actors and there are up to 256 places.

the program provides `mettle_trap`, calls `alph_board_start()` first in `main`, and enables interrupts. there is no guard, so a crash is the board's trap. from [examples/mcu/blink.mettle](../examples/mcu/blink.mettle):

```mettle
@interrupt fn mettle_trap() {
  mettle_board_exit(99);
}

alph_board_start();   // first in main
...
mettle_irq_enable();  // after the node and timers are set up
g_node.run();
```

```bash
mettle --release examples/mcu/blink.mettle --target riscv32-none --board qemu-virt --emit-flat blink.bin -I ports/mcu
```

for a Raspberry Pi Pico 2, build with `--board ../hal/src/board/pico2.mettle --emit-flat blink.uf2 -I ports/pico2 -I ports/mcu`, with the hal package beside alph and `hal=../hal/src` in `mettle.deps`. hold BOOTSEL while plugging the board in and copy `blink.uf2` onto the `RP2350` drive. UART0 is TX on GP0 and RX on GP1 at 115200 baud. [hardware.md](hardware.md) gives the order to try a physical board in.

for both harts of a chip, build with `-I ports/harts -I ports/mcu` and use `AlphCores`: core i runs on hart i. it needs `--isa rv32imac`, and only `qemu-virt` can start a second hart. timers and the tether belong to the first core's node. see [examples/mcu/harts.mettle](../examples/mcu/harts.mettle).

### tethers

`AlphTether` ties a node to one other machine by a line of bytes, on a board its serial port. actors on each side reach the other's by pid. the board's side of [examples/mcu/tether.mettle](../examples/mcu/tether.mettle):

```mettle
g_node.init(g_actors, g_mail);
g_tether.init(&g_node, 1, 0, 256);  // this node is place 1, places 0 to 255 are down the line
g_node.spawn(&answerer, 0);
```

- call `init` before the first spawn. the other end is the same layer on the host port after `alph_line_open(fd)`: [examples/mcu/tether_host.mettle](../examples/mcu/tether_host.mettle).
- `relay(link, first, count)` from `alph/tether/relay` replaces `init` on the machine that passes the board's mail on to the network. the other machines call `link.through(peer, first, count)`. see [examples/mcu/relay_host.mettle](../examples/mcu/relay_host.mettle).
- a pid from the bigger machine must fit the board's word: place below 256, slot below 1,024, generation below 8,192. a message whose pids do not fit is dropped.
- a line sends a message once, so a lost byte loses it. `tether.sure(&sure, kept)` on both ends makes each message arrive once and in order, and resends what was lost. a send returns `ALPH_FULL` when all kept messages still wait for the other end.

### boards that share work

`AlphBoard` sets up the layers a board needs. a kind on a board is a function from one word to one word. from [examples/mcu/arm.mettle](../examples/mcu/arm.mettle):

```mettle
alph_board_start();
g_board.init(8, 0, 8);  // this board is place 8, places 0 to 7 are down the line
g_board.share(PRIMES, &count_primes);
g_board.share(ANGLE, &angle);
mettle_irq_enable();
g_board.run();
```

on the computer the board is one more line of setup, `alph_line_open(line); g_m.board(8, 1);` after the kinds are shared, as in [examples/mcu/arm_host.mettle](../examples/mcu/arm_host.mettle).

- the actor given to `tell` gets `ALPH_UP` with the board's place when the board has answered for its kinds, and `ALPH_DOWN` after two seconds of silence. jobs out to a lost board are done elsewhere.
- begin work only the board can do after its `ALPH_UP`. before that its pieces come back `ALPH_GONE`.
- a computer can have up to four boards, each on its own line: open a line, add its board, then the next. `g_m.line(n)` is the line to the n-th board.
- a board does one job at a time, so keep a job well under two seconds. a machine sends it four at a time.
- a board that moves something must stop when its computer is gone. `g_board.heard` goes up each time the computer asks the board something, twice a second. see [tests/mcu/safe_board.mettle](../tests/mcu/safe_board.mettle).

### boards that ask

`var ref: Word = g_board.ask(a, GRIP, 3);` sends a job to whoever does the kind at the other end of the line. the answer comes to actor `a` as `ALPH_WORKED` with the out in `arg` and the ref `ask` returned. `ask` returns `ALPH_FULL` while the board does not know who does the kind.

### work done at most once

a job whose answer is lost is placed again, so it can run twice. mark the kind on the computer and on the board to stop that:

```mettle
g_m.kind(MOVE, 0, 0);
g_m.share(MOVE);
g_m.once(MOVE);

g_board.share_once(MOVE, &move, &g_moves);  // g_moves is an AlphBoardOnce
```

- the same worker is sent a job again, and it answers from memory without doing it again.
- when the worker is lost or restarted, the job comes back with `job->status == ALPH_LOST`: it may or may not have been done. a batch counts these in `b->lost` and does not hand them out again.
- a restarted board must not reuse a job number. its port gives a fresh one with `alph_board_fresh`.
- a machine's worker remembers 4 jobs for each of 40 askers and a board's for each of 8. with more askers at once, one it forgot gets its next job back as `ALPH_LOST`.
- such a job carries a word and gives a word back. at most four are out to one worker, and the rest wait in order at the place.
- a board asks for such work with one `AlphBoardAsks` per kind, used by one actor. `tick(a)` sends again what has no answer: call it from a timer a few times a second, no more often than four times what a job takes. `took(a, m)` returns how many jobs the message ended, each as `ALPH_OK`, `ALPH_LOST` or the worker's refusal (not done).

### interrupts as messages

`alph/board/irq` turns an interrupt into a message for an ordinary handler:

```mettle
alph_irqs(&g_board.node, g_irqs);
alph_irq(11, me, ALARM, &quiet);  // source 11 sends actor `me` an ALARM each time
```

- the message has the source in `arg` and the count of interrupts from it in `ref`. if the mailbox is full the message is lost and the count still rises.
- `quiet` runs in the interrupt before the message is sent. pass 0 when the source needs nothing.

## limits

- a link with no seal takes datagrams from anyone who can reach its port.
- with `AlphSeal`, a machine that holds the key can speak as any machine. `AlphSealPairs` agrees new keys only when the two sides' keys differ, never on a timer.
- on a sealed link a machine restarted with its clock set back is not heard until its clock passes the start of its last run.
- a job for another machine carries at most 1,024 bytes and gives back at most 1,016 unless the machines have long buffers.
- a job of a kind done at most once gives a word back, and to a board it carries a word. when its worker is lost the program is told `ALPH_LOST`.
- sockets, files and lanes are Linux only.
- a board keeps no record of its last messages.
- a microcontroller joins through a serial line to one machine. a lost byte is sent again only when both ends make the line sure.
- a board's jobs are one word in and one word out, one at a time.
- a machine has room for 512 pieces out over all its batches and takes 32 jobs for others at once.
- beacons are not signed. without `AlphSealPairs`, any machine that sends one on the port joins; with it, a beacon from a machine with no listed key is ignored. a beacon whose places overlap this machine's or a known machine's is ignored, and a machine's own beats set how many places it has. a machine finds at most 32 others.
- a watch or a tie cannot be dropped across machines.
- an actor's block is at most a page less 16 bytes. a block it frees is kept for its own next block of that size, and its pages go back only when it ends.
- a crash in a handler ends only its actor on Linux on x86, in a program built with `-s`, and on ARM64 with a compiler whose failed checks reach the crash handler. on 64-bit RISC-V Linux it ends the program, and on a microcontroller it is the board's trap.
- alph predicts a job's time from its size, so work whose time depends on something else is placed less well.
