# Using alph

alph is an actor runtime written in Mettle. This guide shows each layer with a short program, each a cut down copy of a file in `examples/` or `tests/`. Names and arguments are in [reference.md](reference.md).

An actor is a state and a handler that runs once for each message. A message has `tag`, `from` (the sender's pid), `arg` and `ref` (ties a reply to its request). A handler returns 0 to go on, `ALPH_END` when finished, or any other value as the reason it failed. Any non-zero return ends the actor. The program owns all memory: you hand alph arrays for actor slots and mailboxes.

```mermaid
flowchart TD
  machine["machine and batch"] ==> places["places: cores, GPU, other machines"]
  places ==> cores["cores: one node per thread"]
  places ==> link["link: UDP between machines"]
  cores ==> node["node: one thread"]
  machine ==> board["board and tether: a microcontroller"]
```

## Building

Each layer is one import, such as `alph/machine/machine`, `alph/cores/cores`, `alph/time/time` or `alph/link/link`. Map alph in your program's `mettle.deps`, then pick a port with `-I`: `ports/host` for x86-64 Linux, `ports/mcu` for a board with no OS.

```text
alph=<path to alph>/src
```

```bash
mettle --build -s --release examples/count.mettle -I ports/host -o count
```

Build with `-s`. Without it the compiler turns a failed check (a bad index, a division by zero) into an exit that alph cannot catch.

## The short way

`AlphMachine` sets up the layers below in one call and spreads work over cores, the GPU and other machines. This is [examples/primes.mettle](../examples/primes.mettle):

```mettle
import "alph/actor/actor";
import "alph/machine/machine";

var g_m: AlphMachine;

fn primes_in(chunk: Word) -> Word {
  ...
  return found;
}

fn counted(chunk: Word, found: Word, ctx: rawptr) {
  g_primes = g_primes + found;
}

fn main() -> int32 {
  g_m.init(4, 0, false);            // four cores: one hands out, three work
  g_m.piece(PRIMES, &primes_in);    // how one piece is done
  var undone: Word = g_m.pieces(PRIMES, CHUNKS, &counted, 0);
  g_m.shut();
  return 0;
}
```

- A piece is a function from a number to a number. `pieces` returns how many were not done. Call it from the program's main thread.
- `piece_gpu(kind, run, outs, room)` gives a kind a GPU way that does many pieces in one call. Its jobs double in size while each takes less than a millisecond. With long buffers on both machines, two jobs at a time for another machine grow the same way, so a GPU there gets long runs too. See [tests/t_far_gpu.mettle](../tests/t_far_gpu.mettle).
- `kind(kind, cpu, gpu)` and `work(kind, total, fill, took, ctx)` are for jobs that carry data or have a GPU way. A kind is 0 to 7, and 0 stands for a way a kind does not have.
- The sizes are fixed: 1 to 16 cores, 32 actors a core, 16 messages a mailbox, 8 kinds.
- `peer(first, count, ip, port)` adds another machine, up to eight, and `start(port)` joins them. `share(kind)` shares a kind with them. `board(first, count)` adds a microcontroller.
- `find(port, ip)` before `start` finds the other machines with no `peer` calls. Each machine says where it is once a second on that UDP port, sent to `ip`: `alph_ip4(255, 255, 255, 255)` for the LAN or `alph_ip4(127, 255, 255, 255)` for one host. See [tests/t_find.mettle](../tests/t_find.mettle).
- `now()` is one time in nanoseconds on all machines, and `apart()` is how far it may be off, or -1 before the first answer. Measure a span with two readings on one machine.

A program that does other things while the work runs has an actor own an `AlphBatch`, as [examples/share.mettle](../examples/share.mettle) does:

```mettle
g_batch.begin(a, PRIMES, CHUNKS, &each_chunk, &counted, 0);  // from the boss actor
if (g_batch.took(a, m) && g_batch.over()) {
  a->cores()->stop();
}
```

- Call `m.batch(&batch)` after the last `peer` and `board`. A batch made with `init(places)` has room for 16 pieces out, and `wide(slots, count)` gives it more.
- Pass the batch every message the actor gets. `took(a, m)` is true when the message was the batch's.
- A piece no place can run comes back with `job->status == ALPH_GONE`. A piece that could not be placed, or whose machine was lost, is handed out again.

## A node

A node runs actors on one thread. This is [examples/count.mettle](../examples/count.mettle) without its comments:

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
  g_node.init(&g_actors[0], 4, &g_mail[0], 8);
  var pid: Word = g_node.spawn(&counter, (rawptr)&c);
  for i in 1..4 {
    g_node.send(pid, ADD, (Word)i);
  }
  g_node.run();
  return 0;
}
```

- `init(actors, slots, mail, room)`: `mail` holds `slots * room` messages. `spawn(handler, state)` returns 0 when every slot is taken.
- `ask` sends a request and returns its ref, and `reply(m, tag, arg)` answers with the same ref.
- A send returns `ALPH_OK` or a refusal. `ALPH_FULL` means the mailbox is full and the message was not delivered, so keep the work and send yourself a message to try again. `ALPH_GONE` means there is no such actor.
- A handler that crashes ends its actor with `ALPH_CRASHED` and the node goes on. This works on Linux in a program built with `-s`.

## Several cores

`AlphCores` runs one node per thread. An actor sends to a pid on another core as it sends next door. This is cut down from [examples/spread.mettle](../examples/spread.mettle):

```mettle
import "alph/cores/cores";

g_cores.init(&g_core[0], CORES, &g_actors[0], 2, &g_mail[0], 8);
for i in 0..CORES {
  b.workers[i] = g_cores.spawn_on((Word)i, &worker, 0);
}
g_cores.send(g_cores.spawn(&boss, (rawptr)&b), GO, 0);
g_cores.run();
```

- `run()` runs the first core on this thread and the rest on threads of their own, until `stop()`.
- `spawn_free(handler, state)` and `spawn_free_on(core, handler, state)` make an actor that an idle core may run while it waits behind others on its own core. Its pid and mail stay where it was spawned, and it runs on one core at a time. A free actor must not keep state that belongs to a thread, such as a GPU context or a poll of its own. See [tests/t_lend.mettle](../tests/t_lend.mettle).
- When cores send each other a lot, `g_cores.lanes(&g_lanes[0], &g_letters[0], 256)` (Linux only, from `alph/cores/lanes`, after `init` and before `run`) gives each pair of cores a ring with no lock.
- With lanes a send to another core returns `ALPH_OK` once the message is in the lane and `ALPH_FULL` when the lane is full, never `ALPH_GONE`. A message for a gone actor is dropped on arrival.

## Timers

`AlphTime` sends a message later. This is from [examples/mcu/blink.mettle](../examples/mcu/blink.mettle):

```mettle
g_time.init(&g_node, &g_timers[0], 2);
g_time.after(1, clock_pid, TICK, 0);  // the clock actor sets its own next timer the same way
```

- `after(ms, to, tag, arg)` never sends early and may send up to a tick late. It returns the timer's ref, or `ALPH_FULL`. The message comes from pid 0 with that ref in `m->ref`.
- Every timer operation looks at every slot, which suits tens of timers. For thousands use `AlphWheel` from `alph/time/wheel`, which has the same functions and a power of two count of spokes.

## Sockets

`AlphPoll` sends a message when a socket, or any file descriptor, is ready. A handler never waits, and the TCP calls in `port/net` never wait either. This is from the echo server in [examples/talk.mettle](../examples/talk.mettle):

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

- `want(fd, what, to, tag)` asks for one message when `fd` is ready for `ALPH_READ`, `ALPH_WRITE` or both. `arg` is the descriptor and `ref` is what it is ready for, with `ALPH_ERROR` on failure. Ask again for the next one. Call `forget(fd)` before closing the descriptor.
- `hear(fd, what, to, tag)` asks once for a message each time the descriptor becomes ready. The actor must then read until a read gives fewer bytes than it had room for, and write until a write takes fewer than it was given.
- `alph_signal_fd(mask)` from `port/signal` blocks the signals in `mask` (bit n for signal n) and returns a descriptor that is ready when one comes, so a `SIGTERM` reaches an actor as a message and the program can shut down in order. Call it before the cores run. `alph_signal_next(fd)` gives each signal that came, then 0.
- `alph_proc_start(command)` from `port/proc` runs `/bin/sh -c command` and returns a descriptor that is ready for reading when the program ends. `alph_proc_result(fd)` gives the exit status or `ALPH_RUNNING`. The program gets only a `PATH` unless you call `alph_proc_env(argv + argc + 1)` in `main`.

## Files

`AlphFiles` gives actors file IO. Helper threads make the calls that can block, and each answer comes back as a message with the caller's tag, the system call's result in `arg` (`-errno` on failure) and the ref the call returned. A read the page cache can serve is done on the asking core and answered at once.

```mettle
var g_files: AlphFiles;
var g_asks: AlphFileAsk[64];

g_files.init(&g_cores, &g_asks[0], 64, 2);  // 64 calls in flight, 2 helper threads
var ref: Word = g_files.read(a, fd, &buf[0], 4096, 0, READ);
```

- `open(a, path, flags, mode, tag)`, `close`, `read(a, fd, bytes, count, at, tag)`, `write`, `sync`, `size`, `rename(a, from, to, tag)` and `remove(a, path, tag)` each return a ref, or `ALPH_FULL` when every ask is in use. Paths and buffers must stay as they are until the answer comes.
- `stop()` ends the helpers. No answer comes after it.

## Lives

`AlphLife` tells an actor when another ends and why, and restarts a failed actor with the same pid. It works with `AlphCores`, so it is for the host port. Set it up after the cores and before they run:

```mettle
g_life.init(&g_cores, &g_watches[0], 4, &g_keeps[0], 2);
var ref: Word = g_life.watch(watcher, far);
g_life.keep(kept, &mortal_reset, 2);
```

- `watch(watcher, target)` sends the watcher `ALPH_ENDED` when the target ends. `from` is the actor that ended, `arg` the reason and `ref` the ref `watch` returned. It returns `ALPH_GONE` when the target is already gone.
- The reason is what the handler returned: `ALPH_END`, a failure value, `ALPH_CRASHED`, or `ALPH_LOST` when its machine was lost.
- `keep(pid, reset, times)` restarts an actor that fails or crashes: alph calls `reset(state)` and the actor goes on with its pid and its mail. After `times` restarts it ends and its watchers are told. An actor that returns `ALPH_END` is not restarted.
- If a watcher's mailbox is full the news waits. Call `g_life.settle()` now and then in a program that fills them.

## A record of the last messages

`AlphRecord` holds the last messages a node ran, for reading after something goes wrong. It is for the host port.

```mettle
import "alph/record/record";

g_record.init(&g_memory[0], 4096);  // returns how many messages it holds
g_record.on(&g_node);
```

- `alph_record_file(path, bytes, &length)` from `alph/record/file` opens a file as the record's memory, so it survives a kill. `alph_records_open` reads it back. [examples/record.mettle](../examples/record.mettle) does both.

## Places and jobs

`AlphPlaces` sends a job to the place where it will finish first: a core, the GPU or another machine. It is for x86-64 Linux. A place is an actor that runs jobs one way on a core you give it, and a GPU place needs a core to itself.

```mettle
g_places.init(&g_seats[0], 4, &g_kinds[0], 4);
g_places.kind(EITHER, &tile_on_core, &tile_on_gpu);
g_places.on_core(&g_cores, 1, ALPH_CPU);
g_places.on_core(&g_cores, 4, ALPH_GPU);
```

- A way is `fn(job: AlphJob*) -> Word` that reads `job->in` and sets `job->out`. It returns 0, or non-zero when it cannot run here and the job goes another way.
- Both ways should call the same Mettle code.
- `ask(a, job)` returns the request's ref, `ALPH_FULL` when the place's mailbox is full, or `ALPH_GONE` when no place runs the kind. The job stays yours after a refusal.
- From a successful `ask` to `ALPH_DONE` the job belongs to alph. Take it off your own lists first, because alph uses its `next` field.
- `bring(kind, function)`, called after `kind`, brings data from the GPU to the host so a core can run the job. Without it a job whose data is on the GPU runs only there. [examples/render.mettle](../examples/render.mettle) uses it.

## Other machines

`AlphLink` sends messages between machines over UDP. Each machine owns a run of place numbers, and a pid says which machine its actor is on. This is how [examples/far.mettle](../examples/far.mettle) sets up one machine:

```mettle
fn machine(m: Machine*, first: Word, other: Word, ip: uint32, port: int64) {
  m->cores.init(&m->core[0], 3, &m->actors[0], 4, &m->mail[0], 16);
  m->link.init(&m->cores, first, &m->peers[0], 1);
  m->link.peer(other, 3, ip, port);
  m->names.init(&m->name_slots[0], 2);
  m->life.init(&m->cores, &m->watches[0], 2, &m->keeps[0], 1);
  m->door.init(&m->cores, &m->link, &m->names, &m->life);
}
```

After this, spawn your actors and call `link.start(port)`.

- Call `link.init` before the first spawn. The door must be the first actor spawned, after the link, names and lives are set up and before the link starts.
- `link.watch(pid)` names the actor sent `ALPH_UP` and `ALPH_DOWN` with the machine's first place in `arg`. Set it before `start`.
- Messages between two machines that are both up arrive once and in order. A send to a machine that is down returns `ALPH_GONE`, and `ALPH_FULL` when too many messages wait for it.
- A message for a full mailbox is sent again for half a second at most, then dropped.
- Call `parcels(pool, room)` and `longs(array, room, memory, each)` before `start`.
- `AlphSeal` encrypts and signs every datagram with one 32-byte key held by every machine. Call `g_a_seal.init(&g_a_link, &key[0])` after the link's `init` and before `start`. It needs the cryptex package in `mettle.deps`.
- `AlphSealPairs` gives each machine a secret key of its own. Two machines agree their keys with a Noise KK handshake when one first has something to send, and a machine whose public key is not listed is refused. Call `pairs.init(&link, &secret[0], &pair[0], room)` and then `pairs.add(first, &public[0])` for each other machine, before `start`. `alph_seal_public(secret, out)` gives the public key of a secret one. When one side's keys stop opening the other's datagrams, the two agree new keys within 200 ms. A datagram that opens under a machine's key moves that machine's address to where it came from. See [tests/t_pairs.mettle](../tests/t_pairs.mettle).
- `door.find(a, place, name)` answers `ALPH_HERE` with the pid in `arg`, or 0 when there is no such name.
- `door.watch(watcher, target)` works for an actor on any machine. If that machine is lost, the target ended with `ALPH_LOST`.

**Jobs on other machines.** A worker actor on another machine is one more place, with a time of its own:

```mettle
g_places.kind(PRIMES, &primes_here, 0);
g_boss.far_place = g_places.on_core(&g_boss_machine.cores, 0, ALPH_FAR);
g_places.far(PRIMES, b->helper);                     // after kind
g_boss_machine.door.watch(b->far_place, b->helper);
```

- The worker gets `ALPH_WORK` with the job's `in` in `arg` and answers `ALPH_WORKED` with the out. In the `ALPH_DONE` answer, `way` is `ALPH_FAR`.
- With long buffers on every machine, a job carries and gives back as many bytes as one buffer holds:

```mettle
g_m.longs(&g_memory[0], 80000, 8);  // eight long buffers of 80,000 bytes
g_m.gives(BLUR, 64000);             // a BLUR job gives back up to 64,000 bytes
```

- Call both on every machine before `start`. A job's bytes, what it gives back and eight bytes more must fit a buffer. A machine whose buffers are too small refuses the job, and it is done where it fits. See [examples/frames.mettle](../examples/frames.mettle).

## A microcontroller

The `mcu` port runs the core and timers on one hart with no OS. `Word` is 32 bits, a node holds up to 1,024 actors and there are up to 256 places.

The program provides `mettle_trap`, calls `alph_board_start()` first in `main`, and enables interrupts. There is no guard, so a crash is the board's trap. This is [examples/mcu/blink.mettle](../examples/mcu/blink.mettle):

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

For a Raspberry Pi Pico 2, build with `--board pico2 --emit-flat blink.uf2 -I ports/pico2 -I ports/mcu`. Hold BOOTSEL while plugging the board in and copy `blink.uf2` onto the `RP2350` drive. UART0 is TX on GP0 and RX on GP1 at 115200 baud. [hardware.md](hardware.md) gives the order to try a real board in.

For both harts of a chip, build with `-I ports/harts -I ports/mcu` and use `AlphCores`: core i runs on hart i. It needs `--isa rv32imac`, and only `qemu-virt` can start a second hart. Timers and the tether belong to the first core's node. See [examples/mcu/harts.mettle](../examples/mcu/harts.mettle).

**A tether.** `AlphTether` ties a node to one other machine by a line of bytes, on a board its serial port. Actors on each side reach the other's by pid. This is the board's side of [examples/mcu/tether.mettle](../examples/mcu/tether.mettle):

```mettle
g_node.init(&g_actors[0], 2, &g_mail[0], 4);
g_tether.init(&g_node, 1, 0, 256);  // this node is place 1, places 0 to 255 are down the line
g_node.spawn(&answerer, 0);
```

- Call `init` before the first spawn. The other end is the same layer on the host port after `alph_line_open(fd)`: [examples/mcu/tether_host.mettle](../examples/mcu/tether_host.mettle).
- `relay(link, first, count)` from `alph/tether/relay` replaces `init` on the machine that passes the board's mail on to the network. The other machines call `link.through(peer, first, count)`. See [examples/mcu/relay_host.mettle](../examples/mcu/relay_host.mettle).
- A pid from the bigger machine must fit the board's word: place below 256, slot below 1,024, generation below 8,192. A message whose pids do not fit is dropped.
- A line sends a message once, so a lost byte loses it. `tether.sure(&sure, &kept[0], 8)` on both ends makes each message arrive once and in order, and resends what was lost. A send returns `ALPH_FULL` when all kept messages still wait for the other end.

**A board that shares work.** `AlphBoard` is the short way for a board. A kind on a board is a function from one word to one word. This is [examples/mcu/arm.mettle](../examples/mcu/arm.mettle):

```mettle
alph_board_start();
g_board.init(8, 0, 8);  // this board is place 8, places 0 to 7 are down the line
g_board.share(PRIMES, &count_primes);
g_board.share(ANGLE, &angle);
mettle_irq_enable();
g_board.run();
```

On the computer the board is one more line of setup, `alph_line_open(line); g_m.board(8, 1);` after the kinds are shared, as in [examples/mcu/arm_host.mettle](../examples/mcu/arm_host.mettle).

- The actor given to `tell` gets `ALPH_UP` with the board's place when the board has answered for its kinds, and `ALPH_DOWN` after two seconds of silence. Jobs out to a lost board are done elsewhere.
- Begin work only the board can do after its `ALPH_UP`. Before that its pieces come back `ALPH_GONE`.
- A computer can have up to four boards, each on its own line: open a line, add its board, then the next. `g_m.line(n)` is the line to the n-th board.
- A board does one job at a time, so keep a job well under two seconds. A machine sends it four at a time.
- A board that moves something must stop when its computer is gone. `g_board.heard` goes up each time the computer asks the board something, twice a second. See [tests/mcu/safe_board.mettle](../tests/mcu/safe_board.mettle).

**A board that asks.** `var ref: Word = g_board.ask(a, GRIP, 3);` sends a job to whoever does the kind at the other end of the line. The answer comes to actor `a` as `ALPH_WORKED` with the out in `arg` and the ref `ask` returned. `ask` returns `ALPH_FULL` while the board does not know who does the kind.

**Work done at most once.** A job whose answer is lost is placed again, so it can run twice. Mark the kind on the computer and on the board to stop that:

```mettle
g_m.kind(MOVE, 0, 0);
g_m.share(MOVE);
g_m.once(MOVE);

g_board.share_once(MOVE, &move, &g_moves);  // g_moves is an AlphBoardOnce
```

- The same worker is sent a job again, and it answers from memory without doing it again.
- When the worker is lost or restarted, the job comes back with `job->status == ALPH_LOST`: it may or may not have been done. A batch counts these in `b->lost` and does not hand them out again.
- A restarted board must not reuse a job number. Its port gives a fresh one with `alph_board_fresh`.
- Such a job carries a word and gives a word back. At most four are out to one worker.
- A board asks for such work with one `AlphBoardAsks` per kind, used by one actor. `tick(a)` sends again what has no answer: call it from a timer a few times a second, no more often than four times what a job takes. `took(a, m)` returns how many jobs the message ended, each as `ALPH_OK`, `ALPH_LOST` or the worker's refusal (not done).

**Interrupts as messages.** `alph/board/irq` turns an interrupt into a message for an ordinary handler:

```mettle
alph_irqs(&g_board.node, &g_irqs[0], 2);
alph_irq(11, me, ALARM, &quiet);  // source 11 sends actor `me` an ALARM each time
```

- The message has the source in `arg` and the count of interrupts from it in `ref`. If the mailbox is full the message is lost and the count still rises.
- `quiet` runs in the interrupt before the message is sent. Pass 0 when the source needs nothing.

## Limits

- With `AlphSeal`, a machine that holds the key can speak as any machine. `AlphSealPairs` agrees new keys only when the two sides' keys differ, never on a timer.
- A job for another machine carries at most 1,024 bytes and gives back at most 1,016 unless the machines have long buffers.
- A job of a kind done at most once gives a word back, and to a board it carries a word. When its worker is lost the program is told `ALPH_LOST`.
- Sockets, files and lanes are Linux only.
- A board keeps no record of its last messages.
- A microcontroller joins through a serial line to one machine. A lost byte is sent again only when both ends make the line sure.
- A board's jobs are one word in and one word out, one at a time.
- A machine has room for 128 pieces out over all its batches and takes 32 jobs for others at once.
- Beacons are not signed. Without `AlphSealPairs`, any machine that sends one on the port joins; with it, a beacon from a machine with no listed key is ignored. A machine finds at most eight others.
- A watch cannot be dropped across machines.
- Restart limits are counted in all, not over time, and there are no groups that restart together.
- A crash in a handler ends only its actor on Linux, in a program built with `-s`. On a microcontroller it is the board's trap.
- alph predicts a job's time from its size, so work whose time depends on something else is placed less well.
