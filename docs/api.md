# alph runtime API

Every exported function, type and constant, with its doc comment. Built by `tools/apidoc.sh` from `src/`; do not edit by hand.

Functions are grouped by module. Names that take `ctx` run inside a handler; names starting `alph_node_` take the node and work from any thread.

## alph

The alph runtime in one import, `import "alph/alph";`. imports are
visible through the whole import graph, so this brings in the node, actors,
messages, supervisors, medics, alph/io/reactor and alph/sys.

## alph/io/reactor

An event loop for one thread: fds, nanosecond timers and
wakes from any thread.

readiness bits, for alph_rx_add and AlphRxEvent.events.
```text
ALPH_RX_READ         data to read, or a peer to accept
ALPH_RX_WRITE        room to write, or a connect finished
ALPH_RX_ERROR        an error is pending (always reported)
ALPH_RX_HANGUP       hung up (always reported)
ALPH_RX_PEER_CLOSED  the peer closed its writing side
```

```mettle
export const ALPH_RX_READ: int64 = 1;
export const ALPH_RX_WRITE: int64 = 4;
export const ALPH_RX_ERROR: int64 = 8;
export const ALPH_RX_HANGUP: int64 = 16;
export const ALPH_RX_PEER_CLOSED: int64 = 8192;
```

arming modes, for alph_rx_add and alph_rx_modify.
```text
ALPH_RX_LEVEL    reported on every wait while ready
ALPH_RX_ONESHOT  reported once, until alph_rx_modify arms it again
ALPH_RX_EDGE     reported when it becomes ready; drain until ALPH_IO_AGAIN
```

```mettle
export const ALPH_RX_LEVEL: int64 = 0;
export const ALPH_RX_ONESHOT: int64 = 1;
export const ALPH_RX_EDGE: int64 = 2;
```

event kinds, in AlphRxEvent.kind.
```text
ALPH_RX_FD      data is the fd's data; events is what is ready
ALPH_RX_TIMER   data is the timer's data; events is its id
ALPH_RX_WAKE    alph_rx_wake was called, once or more
ALPH_RX_SIGNAL  data is the signal number
```

```mettle
export const ALPH_RX_FD: int64 = 1;
export const ALPH_RX_TIMER: int64 = 2;
export const ALPH_RX_WAKE: int64 = 3;
export const ALPH_RX_SIGNAL: int64 = 4;
```

### `AlphRxEvent`

```mettle
export struct AlphRxEvent {
  kind: int64;
  data: int64;
  events: int64;
}
```

one event from alph_rx_wait.

### `AlphReactor`

```mettle
export struct AlphReactor {
  epfd: int64;
  wakefd: int64;
  // only on kernels without epoll_pwait2, made at the first wait that needs it;
  // -1 until then.
  timerfd: int64;
  sigfd: int64;
  woken: int64;      // a wake is pending in wakefd
  buf: int64;        // epoll_event[ALPH_RX_BATCH]
  slots: int64;      // AlphRxTimer array
  slot_cap: int64;
  free_top: int64;   // free slot indexes, a stack in free_list
  free_list: int64;
  heap: int64;       // slot indexes, ordered by deadline
  heap_len: int64;
  armed: int64;      // the deadline timerfd is set to, or 0 when disarmed
  // epoll_pwait2: 0 not tried yet, 1 works, -1 missing (the timerfd is used).
  pwait2: int64;
}
```

declare one, start it with alph_rx_init, and keep it in place; its fields are
its own.

### `alph_rx_init`

```mettle
export fn alph_rx_init(r: AlphReactor*) -> bool
```

returns false when the kernel refuses an epoll set or eventfd, or memory runs
out.

### `alph_rx_reset`

```mettle
export fn alph_rx_reset(r: AlphReactor*)
```

readies the reactor for its next owner, keeping its descriptors open: drops
every timer, disarms the timerfd, drains a pending wake. a late wake from a
thread still holding the reactor lands harmlessly, as an open descriptor is
never reused for another file.

### `alph_rx_free`

```mettle
export fn alph_rx_free(r: AlphReactor*)
```

the descriptors it watched stay open: close them yourself.

### `alph_rx_add`

```mettle
export fn alph_rx_add(r: AlphReactor*, fd: int64, events: int64, mode: int64,
                      data: int64) -> int64
```

starts watching fd for events (ALPH_RX_READ, ALPH_RX_WRITE,
ALPH_RX_PEER_CLOSED; errors and hang-ups always come), armed by mode. data
comes back in each event and must not be negative. returns 0 or a negative
errno: -17 when fd is already watched, -1 for a regular file.

### `alph_rx_modify`

```mettle
export fn alph_rx_modify(r: AlphReactor*, fd: int64, events: int64, mode: int64,
                         data: int64) -> int64
```

changes what fd is watched for, its mode or its data; for a one-shot fd this
arms it again. returns 0 or a negative errno.

### `alph_rx_remove`

```mettle
export fn alph_rx_remove(r: AlphReactor*, fd: int64) -> int64
```

call it before closing fd. returns 0 or a negative errno.

### `alph_rx_timer_at`

```mettle
export fn alph_rx_timer_at(r: AlphReactor*, deadline_ns: int64, data: int64) -> int64
```

starts a timer that fires once at deadline_ns (alph_now_ns time), with data.
returns its id (above 0), or 0 when out of memory.

### `alph_rx_timer`

```mettle
export fn alph_rx_timer(r: AlphReactor*, after_ns: int64, data: int64) -> int64
```

as alph_rx_timer_at, firing after after_ns nanoseconds.

### `alph_rx_cancel`

```mettle
export fn alph_rx_cancel(r: AlphReactor*, id: int64) -> bool
```

returns false when it already fired or was cancelled.

### `alph_rx_cancel_data`

```mettle
export fn alph_rx_cancel_data(r: AlphReactor*, id: int64, data: int64*) -> bool
```

as alph_rx_cancel, and stores the timer's data in *data so the caller can
free an allocation kept there. leaves *data alone when it returns false.

### `alph_rx_timers`

```mettle
export fn alph_rx_timers(r: AlphReactor*) -> int64
```

timers pending.

### `alph_rx_wake`

```mettle
export fn alph_rx_wake(r: AlphReactor*)
```

wakes the reactor: its current or next alph_rx_wait returns an ALPH_RX_WAKE
event; many wakes before a wait make one. thread: any, the one call another
thread may make.

### `alph_rx_signals`

```mettle
export fn alph_rx_signals(r: AlphReactor*, mask: int64) -> bool
```

delivers signals (mask bit n for signal n, such as 1 << 28 for sigwinch) as
ALPH_RX_SIGNAL events. they are blocked for the calling thread: call this
before starting other threads, which inherit the block. returns false when
the kernel refuses.

### `alph_rx_wait`

```mettle
export fn alph_rx_wait(r: AlphReactor*, out: AlphRxEvent*, cap: int64, timeout_ns: int64) -> int64
```

waits until something happens or timeout_ns passes (-1: no limit; 0: only
look), filling out with up to cap events. returns the count, 0 on a timeout,
or a negative errno (-4: a signal handler interrupted the wait). timers fire
to the nanosecond: epoll_pwait2 (a timerfd before linux 5.11) takes the
deadline, with timer slack 1 ns.

## alph/sched/exec

A work-stealing executor for plain tasks, one reactor per
worker; a task crash ends the process.

### `AlphExecConfig`

```mettle
export struct AlphExecConfig {
  threads: int64;
  spin_us: int64;
  stack_size: int64;
}
```

fill it with alph_exec_config, then change what you need:
```text
threads     worker threads; default one per cpu
spin_us     how long an idle worker looks for work before sleeping; default 50
stack_size  bytes of stack per worker; default 1 mib
```

### `AlphTaskCtx`

```mettle
export struct AlphTaskCtx {
  exec: AlphExec*;
  worker: int64;
  events: int64;
  self: int64;
}
```

worker is the index of the worker running the task; events is what was ready
for a task from alph_task_on_ready (ALPH_RX_READ, ...), else 0. the context
is valid until the task returns; self is the runtime's own.

### `AlphGroup`

```mettle
export struct AlphGroup {
  pending: int64;
}
```

a group of tasks to wait for, for fork and join. start it with
alph_group_init; tasks join it when spawned with an _in function and leave
when they return.

### `AlphExec`

```mettle
export struct AlphExec {
  workers: int64;    // AlphWorker array
  count: int64;
  spin_ns: int64;
  stop: int64;
  sleepers: int64;
  pending: int64;    // tasks queued or running, for alph_exec_wait_idle
  inj_lock: int64;
  inj: int64;        // AlphJob ring, grown under inj_lock
  inj_head: int64;
  inj_len: int64;
  inj_cap: int64;
}
```

declare one, start it with alph_exec_start, and keep it in place until
alph_exec_stop returns.

### `alph_exec_config`

```mettle
export fn alph_exec_config(cfg: AlphExecConfig*)
```

fills cfg with the defaults listed at AlphExecConfig.

### `alph_exec_start`

```mettle
export fn alph_exec_start(ex: AlphExec*, cfg: AlphExecConfig*) -> bool
```

returns false when threads, reactors or memory cannot be had.

### `alph_exec_spawn`

```mettle
export fn alph_exec_spawn(ex: AlphExec*, arg: int64,
                          f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> bool
```

queues a task through the injection queue: f(ctx, arg) runs on some worker.
returns false when memory runs out.

### `alph_exec_spawn_in`

```mettle
export fn alph_exec_spawn_in(ex: AlphExec*, g: AlphGroup*, arg: int64,
                             f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> bool
```

as alph_exec_spawn, and the task joins group g (0 for none) until it returns.

### `alph_task_spawn_in`

```mettle
export fn alph_task_spawn_in(tc: AlphTaskCtx*, g: AlphGroup*, arg: int64,
                             f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> bool
```

queues a subtask on this worker's own deque, where it runs next unless
another worker steals it. it joins group g (0 for none). returns false when
memory runs out. thread: a task.

### `alph_task_spawn`

```mettle
export fn alph_task_spawn(tc: AlphTaskCtx*, arg: int64,
                          f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> bool
```

as alph_task_spawn_in with no group. thread: a task.

### `alph_group_init`

```mettle
export fn alph_group_init(g: AlphGroup*)
```

starts group g empty.

### `alph_group_pending`

```mettle
export fn alph_group_pending(g: AlphGroup*) -> int64
```

tasks in g not yet finished.

### `alph_group_wait`

```mettle
export fn alph_group_wait(g: AlphGroup*)
```

blocks the calling thread until every task in g has returned. not for a task
(a worker blocked here runs nothing: use alph_task_help) or a worker thread.

### `alph_task_help`

```mettle
export fn alph_task_help(tc: AlphTaskCtx*, g: AlphGroup*)
```

runs other tasks until every task in g has returned, so a task can wait for
its subtasks without holding up its worker. thread: a task.

### `alph_exec_wait_idle`

```mettle
export fn alph_exec_wait_idle(ex: AlphExec*)
```

blocks until no task is queued or running (tasks waiting on fds or timers do
not count). thread: not a worker.

### `alph_task_on_ready`

```mettle
export fn alph_task_on_ready(
    tc: AlphTaskCtx*, fd: int64, events: int64, arg: int64,
    f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> int64
```

runs f(ctx, arg) on this worker once fd is ready for events (ALPH_RX_READ,
ALPH_RX_WRITE); ctx->events says which. one shot: call again only after the
previous wait on fd has run, or it is lost with its memory. fd must be
non-blocking; alph_rx_remove it before closing it. returns 0 or a negative
errno. thread: a task.

### `alph_task_after`

```mettle
export fn alph_task_after(tc: AlphTaskCtx*, ns: int64, arg: int64,
                          f: fn(AlphTaskCtx*, int64) -> int64 with alloc, syscall, asm) -> int64
```

runs f(ctx, arg) on this worker after ns nanoseconds. returns the timer's id
for alph_task_cancel, or 0 when memory runs out. thread: a task.

### `alph_task_cancel`

```mettle
export fn alph_task_cancel(tc: AlphTaskCtx*, id: int64) -> bool
```

cancels a timer from alph_task_after, on the worker that started it. returns
false when it already ran or was cancelled. thread: a task on the same
worker.

### `alph_task_reactor`

```mettle
export fn alph_task_reactor(tc: AlphTaskCtx*) -> AlphReactor*
```

this worker's reactor, to add or remove fds directly. thread: a task.

### `alph_exec_stop`

```mettle
export fn alph_exec_stop(ex: AlphExec*)
```

workers finish their current task and exit; queued tasks are dropped, so call
alph_exec_wait_idle first to run them. thread: not a worker.

## alph/core/node

Actors and the node that runs them.

```text
ALPH_SHUTDOWN      an orderly stop, from a supervisor
ALPH_NOCONNECTION  the actor was on another node, and the connection is gone
```

```mettle
export const ALPH_NORMAL: int64 = 0;
export const ALPH_KILL: int64 = 1;
export const ALPH_KILLED: int64 = 2;
export const ALPH_NOPROC: int64 = 3;
export const ALPH_CRASHED: int64 = 4;
export const ALPH_SHUTDOWN: int64 = 5;
export const ALPH_NOCONNECTION: int64 = 6;
export const ALPH_REASON_USER: int64 = 100;
```

tags the runtime delivers; yours start at ALPH_TAG_USER.

```text
ALPH_TAG_INIT       first message; from = parent (0 if none); arg = restarts
                    so far under a supervisor, else 0
ALPH_TAG_BUSY       a request the server shed for waiting too long; ref = the
                    request's
ALPH_TAG_EXIT       a linked actor exited (alph_trap_exits on); from = it,
                    arg = reason
ALPH_TAG_DOWN       a monitored actor exited; from = it, ref = the monitor,
                    arg = reason
ALPH_TAG_TIMEOUT    a request got no reply in time; ref = the request,
                    arg = the server
ALPH_TAG_CRASHED    to a medic: its patient crashed; from = it, arg = reason
ALPH_TAG_IO         an armed handle is ready; ref = the handle, arg =
                    ALPH_IO_ bits
ALPH_TAG_IO_GIVEN   a handle was handed to this actor; ref = it, from = the
                    giver
ALPH_TAG_PROC_EXIT  a child ended; ref = its handle, arg = exit code, or
                    128 + signal
ALPH_TAG_LINKED     to a proxy: from linked to it
ALPH_TAG_UNLINKED   to a proxy: from unlinked from it
```

```mettle
export const ALPH_TAG_INIT: int64 = 1;
export const ALPH_TAG_BUSY: int64 = 60;
export const ALPH_TAG_EXIT: int64 = 2;
export const ALPH_TAG_DOWN: int64 = 3;
export const ALPH_TAG_TIMEOUT: int64 = 4;
export const ALPH_TAG_CRASHED: int64 = 6;
export const ALPH_TAG_IO: int64 = 7;
export const ALPH_TAG_IO_GIVEN: int64 = 8;
export const ALPH_TAG_PROC_EXIT: int64 = 9;
export const ALPH_TAG_LINKED: int64 = 26;
export const ALPH_TAG_UNLINKED: int64 = 27;
export const ALPH_TAG_USER: int64 = 100;
```

what a handler returns. to exit, return alph_stop(ctx, reason), not ALPH_STOP
itself. a handler must not block or loop without bound: a scheduler switches
actors only between handlers.

```mettle
export const ALPH_CONTINUE: int64 = 0;
export const ALPH_STOP: int64 = 1;
```

what sending returns; all but ALPH_SENT mean nothing was sent.

```text
ALPH_SENT   in the receiver's mailbox
ALPH_FULL   the receiver's mailbox is full
ALPH_GONE   the receiver has exited
ALPH_NOMEM  no memory for a large payload
ALPH_BUSY   alph_request only: the server sheds load (alph_mailbox_shed)
```

```mettle
export const ALPH_SENT: int64 = 0;
export const ALPH_FULL: int64 = -1;
export const ALPH_GONE: int64 = -2;
export const ALPH_NOMEM: int64 = -3;
export const ALPH_BUSY: int64 = -4;
```

what a handle is ready for, in alph_io_arm and in m->arg of ALPH_TAG_IO.

```text
ALPH_IO_IN   readable, or a listener has a connection waiting
ALPH_IO_OUT  writable, or a connect finished (check alph_io_error)
ALPH_IO_ERR  an error is pending; only reported, never armed
ALPH_IO_HUP  the other end hung up; only reported, never armed
```

```mettle
export const ALPH_IO_IN: int64 = 1;
export const ALPH_IO_OUT: int64 = 4;
export const ALPH_IO_ERR: int64 = 8;
export const ALPH_IO_HUP: int64 = 16;
```

what alph_io_read, alph_io_write and alph_tcp_accept return when they would
have to wait: arm the handle and retry on ALPH_TAG_IO.

```mettle
export const ALPH_IO_AGAIN: int64 = -11;
```

flags for alph_tcp_listen: ALPH_TCP_REUSEPORT lets several listeners share a
port.

```mettle
export const ALPH_TCP_REUSEPORT: int64 = 1;
```

spawn flags; combine with |.

```text
ALPH_LINK     link the new actor to the caller
ALPH_MONITOR  the caller monitors the new actor
ALPH_BOUND    the new actor gets a thread of its own and may block
ALPH_PROXY    stands for an actor on another node (alph/net/dist): it may
              trap ALPH_KILL, hears ALPH_TAG_LINKED and ALPH_TAG_UNLINKED,
              and gets replies whatever their ref
```

```mettle
export const ALPH_LINK: int64 = 1;
export const ALPH_MONITOR: int64 = 2;
export const ALPH_BOUND: int64 = 4;
export const ALPH_PROXY: int64 = 8;
```

alph_outq_send writes before the end of the run once this much is held.

```mettle
export const ALPH_OUTQ_HOLD_BYTES: int64 = 16384;
export const ALPH_OUTQ_HOLD_SENDS: int64 = 32;
```

registry kinds, for alph_node_reg_new.

```mettle
export const ALPH_REG_UNIQUE: int64 = 0;     // a key has at most one holder
export const ALPH_REG_DUPLICATE: int64 = 1;  // a key may have many holders
```

### `AlphRegEntry`

```mettle
export struct AlphRegEntry {
  pid: int64;
  value: int64;
}
```

one holder of a registry key, as alph_reg_lookup returns it.

### `AlphConfig`

```mettle
export struct AlphConfig {
  schedulers: int64;
  max_actors: int64;
  mailbox_size: int64;
  stack_size: int64;
  heap_limit: int64;
  max_handles: int64;
  signals: int64;
  spin_us: int64;
  crash_reports: int64;
  keep_fd_limit: int64;
  mem_decay_ms: int64;
}
```

how to run a node. fill it with alph_config, then change what you need.

```text
schedulers    scheduler threads; default: one per cpu
max_actors    actors alive at once; default 65536
mailbox_size  messages a mailbox holds before senders get ALPH_FULL (unless
              the actor sets alph_mailbox_limit); default 64
stack_size    bytes of stack per scheduler, which bounds handler call depth;
              default 1 MiB
heap_limit    bytes one actor's heap may hold, state included; past it
              alph_alloc returns 0 and spawning fails. 0 (default) is no limit
max_handles   io handles open at once; default 65536
signals       os signals the node takes over, as bits (1 << ALPH_SIGINT);
              default 0. see alph_node_signals
spin_us       how long an idle scheduler checks for work before it sleeps;
              default 2. 0 sleeps at once
crash_reports 1 prints the full report (stack trace) for every actor crash;
              default 0, as a report costs about 60 us of scheduler time
mem_decay_ms  how long memory freed by actor heaps stays committed before a
              wholly free slab goes back to the system; default 10000. 0 keeps it
keep_fd_limit 1 leaves the limit on open descriptors as it is. default 0
              raises the soft limit to the hard one, since a low soft default
              (often 1024) turns accept into EMFILE. children get the old limit back
```

### `AlphStats`

```mettle
export struct AlphStats {
  live: int64;
  spawned: int64;
  crashed: int64;
  healed: int64;
  shed: int64;
  rehomed: int64;
  rescued: int64;
  io_demoted: int64;
  active: int64;
  refused: int64;
  yields: int64;
  isolated: int64;
  io_hup_rearms: int64;
  stolen: int64;
  moves_held: int64;
  timers_heaped: int64;
  timers_handed: int64;
  isolate_no_spare: int64;
  mem_purged: int64;
  bound_waits: int64;
  bound_wait_max_ns: int64;
}
```

counters from alph_node_stats.

```text
spawned           actors started since the node started
crashed           crashes that ended an actor
healed            crashes a medic repaired
rehomed           wakes that moved an actor to its sender's scheduler
rescued           schedulers the watchdog woke or activated for stuck work
io_demoted        handles watched one-shot since alph_io_fd took their fd
refused           requests refused at once with ALPH_BUSY
yields            actor runs cut short after ALPH_RUN_NS, with mail left
isolated          actors cut short twice and moved to a scheduler of their own
stolen            actors an idle scheduler took from another's queue
moves_held        optional moves refused by flap damping
io_hup_rearms     arms answered at once with a hang-up or error already reported
timers_heaped     timers no lane took, which went to the timer heap
isolate_no_spare  isolations wanted with every scheduler awake and active
bound_waits       bound spawns that waited for a spare on its way
bound_wait_max_ns the longest of those waits
mem_purged        bytes of actor-heap memory given back since the process started
timers_handed     times a scheduler handed its timers to scheduler 0
```

### `AlphNode`

```mettle
export struct AlphNode {
  procs: int64;
  capacity: int64;
  mailbox_size: int64;
  free_stack: int64;
  free_top: int64;
  free_lock: int64;
  scheds: int64;
  sched_count: int64;
  next_sched: int64;
  next_ref: int64;
  live: int64;
  spawned: int64;
  crashed: int64;
  healed: int64;
  halted: int64;
  halt_code: int64;
  heap_limit: int64;
  stack_size: int64;
  bound_list: int64;    // bound schedulers running an actor
  // bound schedulers whose actor exited, their threads parked for the next one
  bound_spare: int64;
  bound_dead: int64;    // bound schedulers whose thread ended, not yet joined
  // bound schedulers whose thread ended (trimmed), kept with their descriptors,
  // never freed
  bound_cold: int64;
  bound_unjoined: int64; // cold ones whose thread is not joined yet
  bound_live: int64;
  bound_warm: int64;    // spares with a parked thread
  // trimmed spares whose thread has not reached the cold list yet
  bound_ending: int64;
  // bound schedulers whose actor exited and that have not parked yet
  bound_parking: int64;
  bound_waits: int64;
  bound_wait_max: int64; // the longest such wait (ns)
  bound_peak: int64;    // the most bound actors lately live at once, decaying
  bound_peak_at: int64;
  mem_decay: int64;     // AlphConfig.mem_decay_ms in 100 ms epochs, 0 never
  purge_at: int64;
  // lane blocks no scheduler keeps, chained by their first word (never freed)
  lane_pool: int64;
  lane_pool_lock: int64;
  sysmon: AlphThread;
  sysmon_handle: int64;
  sysmon_word: int64;   // futex word it sleeps on; bumped to wake it
  // 1 while it sleeps long because nothing ran: work starting wakes it
  sysmon_idle: int64;
  bound_lock: int64;
  ios: int64;           // AlphIoSlot table
  io_capacity: int64;
  io_free_stack: int64;
  io_free_top: int64;
  io_lock: int64;
  names: int64;         // AlphReg: the default registry, for alph_register
  groups: int64;        // AlphTable of process groups
  names_lock: int64;    // guards groups and every group's members
  env: int64;
  env_lock: int64;
  roots: int64;         // AlphVec of top-level pids, in spawn order
  roots_lock: int64;
  shutting: int64;
  sigfd: int64;         // signalfd for cfg.signals, on scheduler 0, or -1
  sig_pid: int64;       // who gets os signals, or 0 to shut down
  sig_tag: int64;
  spin_ns: int64;       // AlphConfig.spin_us, in nanoseconds
  hungry: int64;
  spinners: int64;
  max_spinners: int64;
  // schedulers 0..active-1 take new work; the rest drain and sleep
  active: int64;
  balance_at: int64;    // when the next look at the load is due (ns)
  balance_lock: int64;
  balanced: int64;
  // looks in a row that asked for fewer active schedulers
  low_streak: int64;
  low_max: int64;
  rise_at: int64;       // when a busy scheduler last activated another (ns)
  shed: int64;
  // unused: moves are counted per scheduler (alph_place)
  rehomed: int64;
  moves_other: int64;   // moves made from a thread that is no scheduler
  rescued: int64;
  refused: int64;
  sysmon_looks: int64;
  io_demoted: int64;
  // CLOCK_REALTIME minus CLOCK_MONOTONIC (ns), refreshed by the watchdog
  rt_offset: int64;
  yields: int64;
  isolated: int64;
  io_hup_rearms: int64;
  timers_handed: int64;
  epoch: int64;         // bumped by every retire
  // pairs: block (bit 0 set: a plain block, else an AlphEntry*), epoch
  retired: AlphVec;
  retire_lock: int64;
}
```

a node: declare one, start it with alph_node_start, and keep it in place
until alph_node_wait returns.

### `AlphCtx`

```mettle
export struct AlphCtx {
  self: int64;
  state: rawptr;
  state_size: int64;
  node: AlphNode*;
  proc: int64;
  sched: int64;
  stop_reason: int64;
}
```

what a handler gets besides the message; valid until the handler returns.

```text
self        this actor's pid
state       this actor's state block; cast it to your state type
state_size  its size in bytes
node        the node, for the alph_node_ functions
```

### `alph_send`

```mettle
export fn alph_send(ctx: AlphCtx*, to: int64, tag: int64, arg: int64) -> int64
```

sends a tag (yours start at ALPH_TAG_USER) and one word arg to actor to.
returns ALPH_SENT, ALPH_FULL (mailbox full) or ALPH_GONE (receiver exited),
with nothing sent. messages from one sender arrive in order. outside the node
use alph_node_send.

### `alph_send_value`

```mettle
export fn alph_send_value<T>(ctx: AlphCtx*, to: int64, tag: int64, value: T*) -> int64
```

sends one T, copied, as the payload, read with alph_msg_value<T>. returns as
alph_send, plus ALPH_NOMEM when a payload over ALPH_INLINE bytes could not be
allocated.

### `alph_send_bytes`

```mettle
export fn alph_send_bytes(ctx: AlphCtx*, to: int64, tag: int64, data: rawptr,
                          size: int64) -> int64
```

sends size bytes at data, copied, read with alph_msg_bytes. returns as
alph_send_value.

### `alph_node_send`

```mettle
export fn alph_node_send(node: AlphNode*, to: int64, tag: int64, arg: int64) -> int64
```

as alph_send, from outside the node; m->from is 0.

### `alph_node_send_value`

```mettle
export fn alph_node_send_value<T>(node: AlphNode*, to: int64, tag: int64, value: T*) -> int64
```

as alph_node_send, with one T copied as the payload.

### `alph_node_send_bytes`

```mettle
export fn alph_node_send_bytes(node: AlphNode*, to: int64, tag: int64, data: rawptr,
                               size: int64) -> int64
```

as alph_node_send, with size bytes at data copied.

### `alph_backlog`

```mettle
export fn alph_backlog(ctx: AlphCtx*) -> int64
```

how many messages wait in this actor's mailbox, not counting the one being
handled.

### `alph_request`

```mettle
export fn alph_request(ctx: AlphCtx*, to: int64, tag: int64, arg: int64,
                       timeout_ms: int64) -> int64
```

sends a request: a message whose answer comes back with the same ref.
timeout_ms is how long to wait for the reply, 0 for ever. returns the
request's ref (above 0), ALPH_FULL or ALPH_NOMEM when it was not sent, or
ALPH_BUSY when the server sheds load (alph_mailbox_shed) and refuses it here:
answer your client at once, or try later. after a ref, exactly one of these
arrives, carrying it:

```text
the reply           tag and payload as the server sent them
ALPH_TAG_DOWN       the server exited first, or was gone; arg = its reason
ALPH_TAG_TIMEOUT    no reply within timeout_ms; arg = the server
ALPH_TAG_BUSY       the server shed it unhandled for waiting too long
```

anything later for that ref is dropped. alph_demonitor(ctx, ref) gives up on
a request. the server answers with alph_reply.

### `alph_request_at`

```mettle
export fn alph_request_at(ctx: AlphCtx*, to: int64, tag: int64, arg: int64, timeout_ms: int64,
                          sent_at: int64) -> int64
```

as alph_request, for a request that arrived at sent_at (monotonic ns, as
alph_now_ns; alph_io_recv gives one): a shedding server counts its wait from
then.

### `alph_request_value`

```mettle
export fn alph_request_value<T>(ctx: AlphCtx*, to: int64, tag: int64, value: T*,
                                timeout_ms: int64) -> int64
```

as alph_request, carrying one T.

### `alph_request_bytes`

```mettle
export fn alph_request_bytes(ctx: AlphCtx*, to: int64, tag: int64, data: rawptr, size: int64,
                             timeout_ms: int64) -> int64
```

as alph_request, carrying size bytes.

### `alph_reply`

```mettle
export fn alph_reply(ctx: AlphCtx*, request: AlphMsg*, tag: int64, arg: int64) -> int64
```

answers a request (as the handler received it) with a tag and one word.
returns as alph_send, except a full mailbox never refuses a reply. a
requester that timed out or exited drops it.

### `alph_reply_value`

```mettle
export fn alph_reply_value<T>(ctx: AlphCtx*, request: AlphMsg*, tag: int64, value: T*) -> int64
```

as alph_reply, with one T.

### `alph_reply_bytes`

```mettle
export fn alph_reply_bytes(ctx: AlphCtx*, request: AlphMsg*, tag: int64, data: rawptr,
                           size: int64) -> int64
```

as alph_reply, with size bytes at data.

### `alph_reply_full`

```mettle
export fn alph_reply_full(ctx: AlphCtx*, request: AlphMsg*, tag: int64, arg: int64, data: rawptr,
                          size: int64) -> int64
```

as alph_reply, with a tag, one word and size bytes.

### `alph_node_forward`

```mettle
export fn alph_node_forward(node: AlphNode*, to: int64, from: int64, tag: int64, arg: int64,
                            ref: int64, flags: int64, data: rawptr, size: int64) -> int64
```

posts a message as if from actor from, with another node's request or reply
marks: flags is ALPH_MSG_FLAG_REQUEST, ALPH_MSG_FLAG_REPLY or 0, ref that
message's ref. for alph/net/dist; other code uses alph_send.

request and reply marks of a message, for m->flags and alph_node_forward.

```mettle
export const ALPH_MSG_FLAG_REQUEST: int64 = 1;
export const ALPH_MSG_FLAG_REPLY: int64 = 2;
```

### `alph_link`

```mettle
export fn alph_link(ctx: AlphCtx*, pid: int64)
```

links this actor with pid, both ways: when either exits with a reason other
than ALPH_NORMAL, the other exits with it, or gets ALPH_TAG_EXIT if it traps
exits. a gone pid acts as if it exited with ALPH_NOPROC. linking twice is one
link.

### `alph_unlink`

```mettle
export fn alph_unlink(ctx: AlphCtx*, pid: int64)
```

removes the link with pid, both ways; does nothing if there is none.

### `alph_monitor`

```mettle
export fn alph_monitor(ctx: AlphCtx*, pid: int64) -> int64
```

watches pid, one way. when it exits, ALPH_TAG_DOWN arrives with the returned
ref and its exit reason in arg (ALPH_NOPROC if already gone). each call is a
separate monitor.

### `alph_monitors_held`

```mettle
export fn alph_monitors_held(ctx: AlphCtx*) -> int64
```

how many monitors watch this actor: one per alph_monitor on it and per
request it has taken and not yet answered.

### `alph_demonitor`

```mettle
export fn alph_demonitor(ctx: AlphCtx*, ref: int64)
```

stops a monitor (ref from alph_monitor); a DOWN already on its way is
dropped.

### `alph_trap_exits`

```mettle
export fn alph_trap_exits(ctx: AlphCtx*, on: bool)
```

with on, exits of linked actors arrive as ALPH_TAG_EXIT messages (from = the
linked actor, arg = its reason) instead of ending this actor. kills still end
it. off by default.

### `alph_exit_signal`

```mettle
export fn alph_exit_signal(ctx: AlphCtx*, pid: int64, reason: int64)
```

sends an exit signal to pid, as erlang:exit/2. the target exits with reason
unless it traps exits, then it gets ALPH_TAG_EXIT. ALPH_KILL cannot be
trapped (the target exits with ALPH_KILLED). ALPH_NORMAL is ignored by a
target that does not trap.

### `alph_node_exit_signal`

```mettle
export fn alph_node_exit_signal(node: AlphNode*, pid: int64, reason: int64)
```

as alph_exit_signal, from outside the node; the message's from is 0.

### `alph_stop`

```mettle
export fn alph_stop(ctx: AlphCtx*, reason: int64) -> int64
```

ends this actor once the handler returns: `return alph_stop(ctx, reason);`.
its links and monitors see reason. returns ALPH_STOP.

### `alph_exit_now`

```mettle
export fn alph_exit_now(reason: int64)
```

ends the running actor at once, from any call depth inside its handler, as if
the handler had returned alph_stop(reason). frames between are abandoned:
their defers do not run. does nothing outside a handler.

### `alph_parent`

```mettle
export fn alph_parent(ctx: AlphCtx*) -> int64
```

the pid of the actor that spawned this one, or 0 when the node did.

### `alph_mailbox_limit`

```mettle
export fn alph_mailbox_limit(ctx: AlphCtx*, limit: int64)
```

sets how many messages the mailbox holds before senders get ALPH_FULL,
replacing AlphConfig.mailbox_size; queued messages stay. limit is at least 1.

### `alph_on_exit`

```mettle
export fn alph_on_exit(ctx: AlphCtx*, hook: fn(AlphCtx*, int64) -> int64 with alloc, syscall, asm)
```

sets a hook run once when this actor exits, before its links and monitors are
told, on every exit (crash included) except a kill (ALPH_KILL) and a medic
giving up on its patient. it gets a ctx with the actor's state and the exit
reason; a crash inside it ends only the hook. setting it again replaces it.

### `alph_continue`

```mettle
export fn alph_continue(ctx: AlphCtx*, tag: int64, arg: int64)
```

delivers tag and arg to this actor before any message already in its mailbox
(as otp's handle_continue); signals (exits, timers) may still come first.

### `alph_mailbox_shed`

```mettle
export fn alph_mailbox_shed(ctx: AlphCtx*, target_us: int64, interval_us: int64)
```

sheds requests by waiting time (adaptive codel): once requests have waited
over target_us for interval_us with the queue never emptying, every one still
above the target is dropped and answered at once with ALPH_TAG_BUSY (ref =
the request's, arg = wait in us). alph_request to a dropping server returns
ALPH_BUSY unsent. replies, DOWN, TIMEOUT, EXIT and plain sends are not shed
(see alph_mailbox_shed_casts). while on, senders stamp messages: one clock
read per send. target_us 0 turns it off.

### `alph_mailbox_shed_casts`

```mettle
export fn alph_mailbox_shed_casts(ctx: AlphCtx*, on: bool)
```

with on, alph_mailbox_shed also drops plain user messages that waited too
long: use it only where losing one is fine (telemetry, gossip). off by
default.

### `alph_send_after`

```mettle
export fn alph_send_after(ctx: AlphCtx*, ms: int64, to: int64, tag: int64, arg: int64)
```

sends a tag and one word to `to` after ms milliseconds. it cannot be
cancelled and is never dropped for a full mailbox.

### `alph_start_timer`

```mettle
export fn alph_start_timer(ctx: AlphCtx*, ms: int64, tag: int64, arg: int64) -> int64
```

starts a timer for this actor: after ms milliseconds a message with tag and
arg arrives, its ref the returned value, unless alph_cancel_timer is called
first.

### `alph_cancel_timer`

```mettle
export fn alph_cancel_timer(ctx: AlphCtx*, ref: int64)
```

cancels a timer from alph_start_timer: its message never arrives, even if
already due.

### `alph_alloc`

```mettle
export fn alph_alloc(ctx: AlphCtx*, size: int64) -> rawptr
```

allocates size bytes from this actor's own heap: 16-byte aligned, not zeroed,
no lock. freed on exit even after a crash. returns 0 when the heap limit
(AlphConfig.heap_limit) would be passed or memory ran out.

### `alph_free`

```mettle
export fn alph_free(ctx: AlphCtx*, ptr: rawptr)
```

frees memory from alph_alloc or alph_realloc; freeing 0 does nothing.

### `alph_realloc`

```mettle
export fn alph_realloc(ctx: AlphCtx*, ptr: rawptr, size: int64) -> rawptr
```

resizes memory from alph_alloc, keeping contents up to the smaller size; ptr
0 allocates. returns the new address (may differ), or 0 when there is no room
(ptr is then unchanged).

### `alph_scratch`

```mettle
export fn alph_scratch(ctx: AlphCtx*, size: int64) -> rawptr
```

allocates size bytes valid until this handler call returns; do not keep the
address. returns 0 when memory ran out.

### `alph_heap_used`

```mettle
export fn alph_heap_used(ctx: AlphCtx*) -> int64
```

bytes this actor's heap holds, its state included.

### `alph_spawn`

```mettle
export fn alph_spawn(ctx: AlphCtx*, flags: int64,
                     handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

spawns an actor with no state.

```text
flags    0, or any of ALPH_LINK, ALPH_MONITOR and ALPH_BOUND. link and
         monitor are set up before the new actor runs, so a crash in its
         INIT reaches the caller; its DOWN has from = the new pid.
         ALPH_BOUND gives it a thread of its own, so its handler may block.
handler  its handler; its first message is ALPH_TAG_INIT
```

returns the new pid, or 0 when the node is full (max_actors) or out of
memory. from outside the node use alph_node_spawn.

### `alph_spawn_value`

```mettle
export fn alph_spawn_value<T>(
    ctx: AlphCtx*, flags: int64, state: T*,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

as alph_spawn, with a copy of *state as the state (read as (T*)ctx->state).

### `alph_spawn_bytes`

```mettle
export fn alph_spawn_bytes(
    ctx: AlphCtx*, flags: int64, state: rawptr, size: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

as alph_spawn, with a copy of size bytes at state as the state.

### `alph_spawn_bytes_arg`

```mettle
export fn alph_spawn_bytes_arg(
    ctx: AlphCtx*, flags: int64, state: rawptr, size: int64, arg: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

spawns an actor whose INIT message carries arg: supervisors pass how many
times the child started before (0 the first time). otherwise as
alph_spawn_bytes.

### `alph_node_spawn`

```mettle
export fn alph_node_spawn(
    node: AlphNode*, flags: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

spawns an actor with no state from outside the node: no parent, INIT from 0,
nothing linked. flags is 0 or ALPH_BOUND. returns the pid, or 0.

### `alph_node_spawn_value`

```mettle
export fn alph_node_spawn_value<T>(
    node: AlphNode*, flags: int64, state: T*,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

as alph_node_spawn, with a copy of *state as the state.

### `alph_node_spawn_bytes`

```mettle
export fn alph_node_spawn_bytes(
    node: AlphNode*, flags: int64, state: rawptr, size: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

as alph_node_spawn, with a copy of size bytes at state as the state.

### `alph_node_reg_new`

```mettle
export fn alph_node_reg_new(node: AlphNode*, kind: int64) -> int64
```

makes a registry of keys held by actors, each holder with a value. lookups
from handlers take no lock; a holder's keys are dropped when it exits, before
its links and monitors are told.

```text
kind  ALPH_REG_UNIQUE: a key has at most one holder (names, sessions);
      ALPH_REG_DUPLICATE: any number (subscribers, roles)
```

returns the registry, which lives as long as the node, or 0 when out of
memory.

### `alph_reg_register`

```mettle
export fn alph_reg_register(ctx: AlphCtx*, reg: int64, key: string, value: int64) -> bool
```

registers key for the calling actor with value in reg (key copied). a unique
registry refuses a key another live actor holds; a duplicate one adds an
entry on every call. returns false when taken, key is empty, or memory runs
out.

### `alph_reg_unregister`

```mettle
export fn alph_reg_unregister(ctx: AlphCtx*, reg: int64, key: string)
```

drops every entry the calling actor holds for key in reg.

### `alph_reg_update`

```mettle
export fn alph_reg_update(ctx: AlphCtx*, reg: int64, key: string, value: int64) -> bool
```

sets the value of every entry the calling actor holds for key in reg; false
when it holds none.

### `alph_reg_lookup`

```mettle
export fn alph_reg_lookup(ctx: AlphCtx*, reg: int64, key: string, out: AlphRegEntry*,
                          cap: int64) -> int64
```

copies up to cap holders of key in reg into out and returns how many there
are (maybe more than cap). takes no lock; each may exit at any time.

### `alph_reg_whereis`

```mettle
export fn alph_reg_whereis(ctx: AlphCtx*, reg: int64, key: string) -> int64
```

the holder of key in reg (the first, in a duplicate registry), or 0; takes no
lock.

### `alph_reg_send`

```mettle
export fn alph_reg_send(ctx: AlphCtx*, reg: int64, key: string, tag: int64, arg: int64) -> int64
```

sends a tag and one word to every holder of key in reg, each as alph_send.
returns how many got it, or ALPH_GONE when key has no holder.

### `alph_reg_dispatch`

```mettle
export fn alph_reg_dispatch(ctx: AlphCtx*, reg: int64, key: string, mask: int64, tag: int64,
                            arg: int64) -> int64
```

as alph_reg_send, but only to holders whose value has a bit of mask set (mask
-1 reaches every holder). returns how many got it, or ALPH_GONE when none
did.

### `alph_node_reg_count`

```mettle
export fn alph_node_reg_count(node: AlphNode*, reg: int64) -> int64
```

entries in reg: one per holder per key; approximate while actors come and go.

### `alph_register`

```mettle
export fn alph_register(ctx: AlphCtx*, name: string) -> bool
```

registers name (copied) for the calling actor; it may hold several. dropped
when the actor exits or by alph_unregister. returns true when the name is the
caller's, false when another live actor holds it, name is empty, or memory
runs out.

### `alph_unregister`

```mettle
export fn alph_unregister(ctx: AlphCtx*, name: string)
```

drops name if the calling actor holds it.

### `alph_node_whereis`

```mettle
export fn alph_node_whereis(node: AlphNode*, name: string) -> int64
```

the pid registered as name, or 0. the actor may exit before a send, which
then returns ALPH_GONE.

### `alph_whereis`

```mettle
export fn alph_whereis(ctx: AlphCtx*, name: string) -> int64
```

as alph_node_whereis, but from a handler; takes no lock.

### `alph_group_join`

```mettle
export fn alph_group_join(ctx: AlphCtx*, group: string) -> bool
```

adds the calling actor to group, creating it if needed (name copied). it
leaves when it exits or by alph_group_leave; an empty group is gone. returns
true when the caller is a member, false when group is empty or memory runs
out.

### `alph_group_leave`

```mettle
export fn alph_group_leave(ctx: AlphCtx*, group: string)
```

takes the calling actor out of group; does nothing if it is not a member.

### `alph_node_group_size`

```mettle
export fn alph_node_group_size(node: AlphNode*, group: string) -> int64
```

how many actors are in group; 0 when there is no such group.

### `alph_node_group_send`

```mettle
export fn alph_node_group_send(node: AlphNode*, group: string, tag: int64, arg: int64) -> int64
```

sends a tag and one word to every member of group from outside the node (from
= 0). returns how many members got it; a full mailbox or an exited member is
skipped.

### `alph_group_send`

```mettle
export fn alph_group_send(ctx: AlphCtx*, group: string, tag: int64, arg: int64) -> int64
```

sends a tag and one word to every member of group, the caller too if it is
one. returns how many members got it; a full mailbox or an exited member is
skipped.

### `alph_group_send_value`

```mettle
export fn alph_group_send_value<T>(ctx: AlphCtx*, group: string, tag: int64, value: T*) -> int64
```

as alph_group_send, with one T copied for each member.

### `alph_group_send_bytes`

```mettle
export fn alph_group_send_bytes(ctx: AlphCtx*, group: string, tag: int64, data: rawptr,
                                size: int64) -> int64
```

as alph_group_send, with size bytes at data copied for each member.

### `alph_io_open`

```mettle
export fn alph_io_open(ctx: AlphCtx*, fd: int64) -> int64
```

makes the calling actor the owner of fd: non-blocking, closed when the actor
exits (crash included) unless closed or given away. a file epoll cannot watch
is owned too, but alph_io_arm refuses it. returns the handle (above 0), a
negative errno when fd is invalid, or ALPH_NOMEM when max_handles are open.

### `alph_io_arm`

```mettle
export fn alph_io_arm(ctx: AlphCtx*, h: int64, events: int64) -> int64
```

asks for one ALPH_TAG_IO message when handle h is next ready for events
(ALPH_IO_IN, ALPH_IO_OUT, or both): ref is h, arg is what is ready, possibly
with ALPH_IO_ERR or ALPH_IO_HUP. one message disarms every direction, so arm
again after each. readiness that came while unarmed is reported at once, so a
read may then return ALPH_IO_AGAIN. returns 0, -9 when h is not owned, or -1
when h cannot be watched (a regular file).

### `alph_io_read`

```mettle
export fn alph_io_read(ctx: AlphCtx*, h: int64, buf: rawptr, size: int64) -> int64
```

reads up to size bytes from h into buf without blocking. returns the count, 0
at end of stream, ALPH_IO_AGAIN (arm ALPH_IO_IN and retry), or a negative
errno (-9 when h is not owned).

### `alph_io_stamps`

```mettle
export fn alph_io_stamps(ctx: AlphCtx*, h: int64, on: bool) -> int64
```

turns kernel arrival stamps on or off for socket handle h (see alph_io_recv);
on costs a clock read per packet host-wide. returns 0 or a negative errno.

### `alph_io_recv`

```mettle
export fn alph_io_recv(ctx: AlphCtx*, h: int64, buf: rawptr, size: int64, from_ns: int64*,
                       to_ns: int64*) -> int64
```

as alph_io_read, and says when the bytes arrived: all between *from_ns and
*to_ns (monotonic ns, as alph_now_ns). *to_ns is the kernel stamp of the last
packet read. without alph_io_stamps both are the call time.

### `alph_io_write`

```mettle
export fn alph_io_write(ctx: AlphCtx*, h: int64, buf: rawptr, size: int64) -> int64
```

writes up to size bytes from buf to h without blocking. returns the count
(maybe less than size), ALPH_IO_AGAIN (arm ALPH_IO_OUT and retry), or a
negative errno.

### `alph_io_close`

```mettle
export fn alph_io_close(ctx: AlphCtx*, h: int64)
```

closes handle h and its descriptor; does nothing when this actor does not own
h.

### `alph_io_fd`

```mettle
export fn alph_io_fd(ctx: AlphCtx*, h: int64) -> int64
```

the descriptor behind handle h, or -9 when this actor does not own h. close h
with alph_io_close, not the descriptor. h is then watched one-shot (a system
call per alph_io_arm); alph_node_stats counts these as io_demoted.

### `alph_io_give`

```mettle
export fn alph_io_give(ctx: AlphCtx*, h: int64, to: int64) -> int64
```

hands handle h to actor `to`, which gets ALPH_TAG_IO_GIVEN (ref = h, from =
this actor) and arms it anew. if `to` exits before taking it, h is closed.
returns ALPH_SENT, ALPH_GONE when `to` has exited (h stays), or -9 when this
actor does not own h.

### `alph_io_error`

```mettle
export fn alph_io_error(ctx: AlphCtx*, h: int64) -> int64
```

the pending error on a socket handle: after a connect reports ALPH_IO_OUT, 0
means connected. returns a positive errno, 0, or -9 when h is not owned.

### `alph_ip4`

```mettle
export fn alph_ip4(a: int64, b: int64, c: int64, d: int64) -> int64
```

an IPv4 address in host order, for the alph_tcp_ functions.

### `alph_tcp_listen`

```mettle
export fn alph_tcp_listen(ctx: AlphCtx*, ip4: int64, port: int64, backlog: int64,
                          flags: int64) -> int64
```

opens a tcp listener owned by the calling actor.

```text
ip4      address to listen on: alph_ip4(0, 0, 0, 0) for all
port     port, or 0 to let the system pick (see alph_tcp_port)
flags    0, or ALPH_TCP_REUSEPORT so several actors can listen on one port
```

arm it with ALPH_IO_IN; on ALPH_TAG_IO call alph_tcp_accept until
ALPH_IO_AGAIN, then arm again. returns the handle, or a negative errno (-98
when the address is in use).

### `alph_tcp_accept`

```mettle
export fn alph_tcp_accept(ctx: AlphCtx*, listener: int64) -> int64
```

accepts one waiting connection on a listener handle; the new handle is owned
by the caller. returns it, ALPH_IO_AGAIN when none waits, or a negative
errno.

### `alph_tcp_connect`

```mettle
export fn alph_tcp_connect(ctx: AlphCtx*, ip4: int64, port: int64) -> int64
```

starts connecting to ip4:port and returns the handle at once: arm
ALPH_IO_OUT; alph_io_error is 0 once connected. returns a negative errno when
it fails at once.

### `alph_tcp_port`

```mettle
export fn alph_tcp_port(ctx: AlphCtx*, h: int64) -> int64
```

the local port of a socket handle (the port a listener opened with port 0
got), or a negative errno.

### `alph_tcp_peer`

```mettle
export fn alph_tcp_peer(ctx: AlphCtx*, h: int64, ip4: int64*, port: int64*) -> int64
```

the address of the other end of a connected tcp handle: *ip4 (host order) and
*port. returns 0, -107 when not connected, or -9 when h is not owned.

### `alph_tcp_local`

```mettle
export fn alph_tcp_local(ctx: AlphCtx*, h: int64, ip4: int64*, port: int64*) -> int64
```

the local address of a tcp handle, as alph_tcp_peer; 0 or a negative errno.

### `alph_tcp_nodelay`

```mettle
export fn alph_tcp_nodelay(ctx: AlphCtx*, h: int64, on: bool) -> int64
```

disables nagle's algorithm (on true) for a tcp handle; 0 or a negative errno.

### `AlphOutq`

```mettle
export struct AlphOutq {
  data: rawptr;
  len: int64;
  sent: int64;
  cap: int64;
  limit: int64;
  // alph_outq_send state: handle, sends since the last write, 1 while on the
  // actor's list
  h: int64;
  held: int64;
  listed: int64;
  // len when the current handler started: after a crash only bytes before it
  // are trusted
  mark: int64;
}
```

an output queue of bytes waiting for a handle, in the actor's heap. keep it
in the actor's state and start it with alph_outq_init; past limit bytes
alph_outq_push returns ALPH_FULL.

### `alph_outq_init`

```mettle
export fn alph_outq_init(q: AlphOutq*, limit: int64)
```

starts q empty, holding at most limit bytes.

### `alph_outq_send`

```mettle
export fn alph_outq_send(ctx: AlphCtx*, q: AlphOutq*, h: int64, data: rawptr,
                         size: int64) -> int64
```

queues size bytes at data for handle h and writes them when this run ends,
batched with the other sends through q. writes early at ALPH_OUTQ_HOLD_BYTES
or ALPH_OUTQ_HOLD_SENDS held, and before h is closed or given away. after a
crash, earlier handlers' bytes are still written but the crashing handler's
are dropped, as it may have corrupted them. returns ALPH_SENT, ALPH_FULL
(nothing queued), ALPH_NOMEM, or a negative errno from an early write.

### `alph_outq_pending`

```mettle
export fn alph_outq_pending(q: AlphOutq*) -> int64
```

bytes waiting in q.

### `alph_outq_push`

```mettle
export fn alph_outq_push(ctx: AlphCtx*, q: AlphOutq*, data: rawptr, size: int64) -> int64
```

copies size bytes at data to the end of q. returns ALPH_SENT, ALPH_FULL when
that would pass the limit (nothing is queued), or ALPH_NOMEM.

### `alph_outq_flush`

```mettle
export fn alph_outq_flush(ctx: AlphCtx*, q: AlphOutq*, h: int64) -> int64
```

writes q to handle h until the socket stops accepting, then arms h for
ALPH_IO_OUT: flush again on the next ALPH_TAG_IO. returns the bytes still
waiting (0 when all went out), or a negative errno.

### `alph_outq_free`

```mettle
export fn alph_outq_free(ctx: AlphCtx*, q: AlphOutq*)
```

frees q's buffer; q is empty afterwards.

flags for AlphProcSpec.flags. an unpiped stream goes to spec.log if set, else
to /dev/null with QUIET, else is inherited; stdin never goes to the log.

```text
ALPH_PROC_IN          pipe stdin
ALPH_PROC_OUT         pipe stdout
ALPH_PROC_ERR         pipe stderr
ALPH_PROC_MERGE       stderr into the stdout pipe; needs ALPH_PROC_OUT
ALPH_PROC_QUIET       unpiped streams go to /dev/null
ALPH_PROC_KEEP_GROUP  stay in the node's process group
```

```mettle
export const ALPH_PROC_IN: int64 = 1;
export const ALPH_PROC_OUT: int64 = 2;
export const ALPH_PROC_ERR: int64 = 4;
export const ALPH_PROC_MERGE: int64 = 8;
export const ALPH_PROC_QUIET: int64 = 16;
export const ALPH_PROC_KEEP_GROUP: int64 = 32;
```

### `AlphProcSpec`

```mettle
export struct AlphProcSpec {
  argv: cstring*;
  envp: cstring*;
  cwd: cstring;
  log: cstring;
  flags: int64;
  stdin_h: int64;
  stdout_h: int64;
  stderr_h: int64;
}
```

what to run, for alph_proc_spawn, which fills the three handles.

```text
argv      program and arguments, ending with 0; PATH is searched without a slash
envp      environment, ending with 0; 0 means this process's own
cwd       working directory; 0 means the node's
log       file for unpiped stdout and stderr, created or emptied (mode 0644); 0 none
stdin_h, stdout_h, stderr_h  out: handles for the piped streams, or 0
```

### `alph_proc_spawn`

```mettle
export fn alph_proc_spawn(ctx: AlphCtx*, spec: AlphProcSpec*) -> int64
```

starts a child owned by the caller, in its own process group (the node's with
ALPH_PROC_KEEP_GROUP). its end arrives once as ALPH_TAG_PROC_EXIT (ref =
handle, arg = exit code or 128 + signal, 127 if it could not run). closing
the handle or the owner's exit kills it; close the piped stream handles when
done. returns the handle, or a negative errno with nothing started (-2 not
found, -22 empty argv, -12 out of memory or handles, or the errno of the log
open).

### `alph_proc_kill`

```mettle
export fn alph_proc_kill(ctx: AlphCtx*, h: int64, sig: int64) -> int64
```

sends os signal sig to the child's process group (the child alone with
ALPH_PROC_KEEP_GROUP). returns 0, -9 when the caller does not own h, -3 when
the child has ended, or another negative errno.

### `alph_proc_os_pid`

```mettle
export fn alph_proc_os_pid(ctx: AlphCtx*, h: int64) -> int64
```

the os pid of the child behind process handle h, or 0 when the caller does
not own h or the child is reaped.

### `alph_spawn_medic`

```mettle
export fn alph_spawn_medic(
    ctx: AlphCtx*, state: rawptr, size: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

spawns the calling actor's medic, which gets ALPH_TAG_CRASHED (from =
patient, arg = reason) and answers with alph_patient_resume, _reset or _fail.
the crashed patient is held with its pid, links and mailbox (still accepting)
and its state as the crash left it, which may be corrupt. only _fail makes
the crash visible to links, monitors and supervisors. state is copied; a live
medic is kept. returns its pid, or 0.

### `alph_patient_state`

```mettle
export fn alph_patient_state(ctx: AlphCtx*, pid: int64, size: int64*) -> rawptr
```

for a medic: the crashed patient's state, which it may change; *size gets its
size. valid until resume, reset or fail. 0 when pid is not its patient.

### `alph_patient_message`

```mettle
export fn alph_patient_message(ctx: AlphCtx*, pid: int64) -> AlphMsg*
```

for a medic: the message the patient crashed on; valid until resume, reset or
fail. 0 when pid is not its patient.

### `alph_patient_resume`

```mettle
export fn alph_patient_resume(ctx: AlphCtx*, pid: int64, retry: bool) -> bool
```

for a medic: lets the patient go on with its state; with retry the message it
crashed on is handled again, else dropped. false when pid is not its patient.

### `alph_patient_reset`

```mettle
export fn alph_patient_reset(ctx: AlphCtx*, pid: int64, state: rawptr, size: int64) -> bool
```

for a medic: restarts the patient from a copy of size bytes at state (heap
emptied, INIT again; pid, links, monitors and mailbox stay). it exits with
ALPH_CRASHED if the state exceeds its heap limit. false when pid is not its
patient.

### `alph_patient_fail`

```mettle
export fn alph_patient_fail(ctx: AlphCtx*, pid: int64, reason: int64) -> bool
```

for a medic: the patient exits with reason, which its links, monitors and
supervisor see. false when pid is not its patient.

### `alph_node_shutdown`

```mettle
export fn alph_node_shutdown(node: AlphNode*, deadline_ms: int64, code: int64) -> bool
```

stops the node in order: top-level actors get ALPH_SHUTDOWN, newest first; at
deadline_ms (0 = no limit) the rest are killed and the node halts with code.
a bound actor blocked in a system call cannot be killed: give it timeouts.
returns false when a shutdown has begun.

### `alph_shutdown`

```mettle
export fn alph_shutdown(ctx: AlphCtx*, deadline_ms: int64, code: int64) -> bool
```

stops the node in order, as alph_node_shutdown.

### `alph_node_signals`

```mettle
export fn alph_node_signals(node: AlphNode*, pid: int64, tag: int64)
```

sends the signals taken over (AlphConfig.signals) to actor pid as messages
(tag, arg = signal number). with pid 0 or an exited pid the first signal
shuts the node down (5000 ms, code 128 + signal), a second halts it.
call alph_node_start from main before other threads: it blocks the signals.

### `alph_config`

```mettle
export fn alph_config(cfg: AlphConfig*)
```

fills cfg with the defaults: one scheduler per cpu, 65536 actors and handles.

### `alph_node_start`

```mettle
export fn alph_node_start(node: AlphNode*, cfg: AlphConfig*) -> bool
```

starts the node; node must stay in place until alph_node_wait returns. cfg
is not kept. returns false when cfg is out of range or resources run out.

### `alph_node_halt`

```mettle
export fn alph_node_halt(node: AlphNode*, code: int64)
```

stops the node; alph_node_wait returns code. live actors are not told.

### `alph_halt`

```mettle
export fn alph_halt(ctx: AlphCtx*, code: int64)
```

stops the node as alph_node_halt; the handler still returns normally.

### `alph_node_wait`

```mettle
export fn alph_node_wait(node: AlphNode*) -> int64
```

waits for the halt and the scheduler threads to stop; returns the halt code.
call it once, not from a scheduler thread.

### `alph_node_stats`

```mettle
export fn alph_node_stats(node: AlphNode*, stats: AlphStats*)
```

copies the node's counters into *stats; they are read one by one, so they
may be a moment apart.

## alph/core/mailbox

Messages, and the bounded multi-producer, single-consumer
mailbox that holds them.

payloads up to this many bytes travel inside the message; larger ones cost
one allocation, freed after the handler returns.

```mettle
export const ALPH_INLINE: int64 = 40;
```

### `AlphMsg`

```mettle
export struct AlphMsg {
  tag: int64;
  from: int64;
  to: int64;
  ref: int64;
  arg: int64;
  flags: int64;
  size: int64;
  heap: int64;      // payload address when size > ALPH_INLINE, else 0
  data: uint8[40];
}
```

a message as a handler receives it. tags below ALPH_TAG_USER (100) belong to
the runtime. from is the sender's pid, 0 when sent from outside the node; ref
is the request this answers, else 0; arg is one word of data (the exit reason
on EXIT and DOWN). the payload is valid until the handler returns.

### `alph_msg_value`

```mettle
export fn alph_msg_value<T>(m: AlphMsg*, out: T*) -> bool
```

copies the payload into *out when it is exactly sizeof(T) bytes, else returns
false and leaves *out alone. thread: the handler that received m.

### `alph_msg_bytes`

```mettle
export fn alph_msg_bytes(m: AlphMsg*, size: int64*) -> rawptr
```

the payload's address; *size, if size is not 0, receives its length. returns
the address even for an empty payload: check the size. thread: the handler
that received m.

### `AlphMailbox`

```mettle
export struct AlphMailbox {
  head: int64;
  limit: int64;  // messages it holds before senders are refused
  spare: int64;  // an emptied segment kept for reuse, or 0
  // 1: senders note when each message was sent (alph_mailbox_stamp)
  stamp: int64;
  // enq and tail are written by every sender, deq by the receiver for every
  // message: on one cache line each write would take the line from the other
  // side, so the padding keeps them 64 bytes apart.
  pad_a: int64[8];
  enq: int64;    // next position to claim; senders
  tail: int64;   // the segment holding position enq; senders
  pad_b: int64[8];
  deq: int64;    // next position to read; the receiver
  pad_c: int64[8];
}
```

a bounded multi-producer, single-consumer queue. position pos is cell pos %
ALPH_LAP of its segment, and each lap's last position is an end mark where a
sender waits for the next segment. messages from one sender arrive in order;
a full mailbox refuses with ALPH_FULL.

### `alph_mailbox_init`

```mettle
export fn alph_mailbox_init(mb: AlphMailbox*, limit: int64) -> bool
```

returns false when out of memory. call it before the mailbox is used.

### `alph_mailbox_set_limit`

```mettle
export fn alph_mailbox_set_limit(mb: AlphMailbox*, limit: int64)
```

sets how many messages the mailbox holds before senders are refused. messages
already in it stay.

### `alph_mailbox_count`

```mettle
export fn alph_mailbox_count(mb: AlphMailbox*) -> int64
```

messages waiting, roughly: senders may be mid-way.

### `alph_mailbox_push`

```mettle
export fn alph_mailbox_push(mb: AlphMailbox*, m: AlphMsg*) -> bool
```

copies *m into the mailbox. returns false when it holds its limit, or when a
new segment was needed and memory ran out.

### `alph_mailbox_push_at`

```mettle
export fn alph_mailbox_push_at(mb: AlphMailbox*, m: AlphMsg*, at: int64) -> bool
```

as alph_mailbox_push, noting at (monotonic ns, above 0) as the send time
while the mailbox stamps: the time a request arrived, before it waited
elsewhere.

### `alph_mailbox_push_any`

```mettle
export fn alph_mailbox_push_any(mb: AlphMailbox*, m: AlphMsg*) -> bool
```

as alph_mailbox_push, but past the limit too: for messages the receiver asked
for, such as replies, which its own outstanding requests already bound.
returns false only when memory runs out.

### `alph_mailbox_stamp`

```mettle
export fn alph_mailbox_stamp(mb: AlphMailbox*, on: bool)
```

makes senders note when each message was sent (on true), so the receiver can
see how long it waited (alph_mailbox_pop_at). costs a clock read per send.

### `alph_mailbox_pop`

```mettle
export fn alph_mailbox_pop(mb: AlphMailbox*, out: AlphMsg*) -> bool
```

moves the oldest message into *out. returns false when there is none, or when
its sender is still writing it. thread: the mailbox's one consumer.

### `alph_mailbox_pop_at`

```mettle
export fn alph_mailbox_pop_at(mb: AlphMailbox*, out: AlphMsg*, sent_at: int64*) -> bool
```

as alph_mailbox_pop, and stores in *sent_at when the message was sent (ns),
or 0 when the mailbox was not stamping.

## alph/heal/supervisor

Starts children in order and restarts them by strategy
and restart type.

restart strategies, for AlphSupSpec.strategy.
```text
ALPH_ONE_FOR_ONE   restart only the child that exited
ALPH_ONE_FOR_ALL   stop every other child, then restart all of them
ALPH_REST_FOR_ONE  stop the children started after it, then restart it and them
```

```mettle
export const ALPH_ONE_FOR_ONE: int64 = 0;
export const ALPH_ONE_FOR_ALL: int64 = 1;
export const ALPH_REST_FOR_ONE: int64 = 2;
```

restart types, for AlphChildSpec.restart.
```text
ALPH_PERMANENT  always restarted
ALPH_TRANSIENT  restarted unless it exited with ALPH_NORMAL or ALPH_SHUTDOWN
ALPH_TEMPORARY  never restarted
```

```mettle
export const ALPH_PERMANENT: int64 = 0;
export const ALPH_TRANSIENT: int64 = 1;
export const ALPH_TEMPORARY: int64 = 2;
```

children one supervisor can hold; nest supervisors, or use alph/heal/dynamic
for many alike.

```mettle
export const ALPH_SUP_MAX_CHILDREN: int64 = 64;
```

AlphChildSpec.shutdown_ms: wait for the child to stop, however long.

```mettle
export const ALPH_SUP_WAIT: int64 = -1;
```

the tag a sync_start child acknowledges with, through alph_sup_ack.

```mettle
export const ALPH_TAG_ACK: int64 = 10;
```

the request alph_sup_which sends; both supervisor kinds answer it.

```mettle
export const ALPH_TAG_SUP_WHICH: int64 = 44;
```

the request alph_sup_terminate sends: arg is the child's pid.

```mettle
export const ALPH_TAG_SUP_STOP: int64 = 45;
```

the request alph_sup_restart sends: arg is the child's index.

```mettle
export const ALPH_TAG_SUP_RESTART: int64 = 46;
```

a supervisor's note to itself: a stopping child is past its shutdown_ms; arg
is its pid.

```mettle
export const ALPH_TAG_SUP_KILL: int64 = 47;
```

the answer to alph_sup_which: arg is the child count, the payload that many
AlphChildInfo.

```mettle
export const ALPH_TAG_CHILDREN: int64 = 48;
```

the answer to alph_sup_terminate and alph_sup_restart: arg is 1 (stopped),
the new pid, or 0 on failure.

```mettle
export const ALPH_TAG_SUP_ANSWER: int64 = 49;
```

### `AlphChildInfo`

```mettle
export struct AlphChildInfo {
  pid: int64;
  index: int64;
  starts: int64;
}
```

one child, as alph_sup_which lists it. pid is 0 while it is not running;
index is its place in a static supervisor's spec, -1 in a dynamic one.

### `AlphChildSpec`

```mettle
export struct AlphChildSpec {
  restart: int64;
  shutdown_ms: int64;
  sync_start: bool;
  flags: int64;
  // the AlphSupSpec of a nested supervisor, until spawned, or 0.
  sup: int64;
  state: rawptr;
  state_size: int64;
  state_at: int64;
  handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm;
}
```

one child, as alph_sup_add returns it; change these:
```text
restart      ALPH_PERMANENT (default), ALPH_TRANSIENT or ALPH_TEMPORARY
shutdown_ms  0 kills at once; ALPH_SUP_WAIT waits as long as it takes (default for a nested supervisor); default 5000
sync_start   when true, the next child starts only after this one calls alph_sup_ack; default false
flags        spawn flags besides ALPH_LINK, such as ALPH_BOUND for a child that may block
```

### `AlphSupSpec`

```mettle
export struct AlphSupSpec {
  strategy: int64;
  max_restarts: int64;
  period_ms: int64;
  backoff_ms: int64;
  backoff_max_ms: int64;
  jitter_pct: int64;
  start_timeout_ms: int64;
  count: int64;
  children: AlphChildSpec[64];
}
```

a supervisor's definition: alph_sup_init, then alph_sup_add fills count and
children; change these, then spawn:
```text
max_restarts      restarts allowed within period_ms before giving up; default 1, at most 63
period_ms         default 5000; 0 never gives up
backoff_ms        wait before the first of consecutive restarts, doubling; 0 (default) is none
backoff_max_ms    cap on the backoff; 0 means no cap
jitter_pct        each backoff is cut by a random 0..jitter_pct percent; default 0
start_timeout_ms  how long a sync_start child has to ack; default 5000
```
past max_restarts it stops every child in reverse start order (ALPH_SHUTDOWN,
then ALPH_KILL after shutdown_ms) and exits with ALPH_SHUTDOWN. a restarted
child has a new pid; its ALPH_TAG_INIT arg counts its earlier starts.

### `alph_sup_init`

```mettle
export fn alph_sup_init(spec: AlphSupSpec*, strategy: int64)
```

starts a definition with no children and the defaults listed at AlphSupSpec.
thread: any.

### `alph_sup_add_bytes`

```mettle
export fn alph_sup_add_bytes(
    spec: AlphSupSpec*, state: rawptr, size: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> AlphChildSpec*
```

adds a child whose state starts as a copy of size bytes at state, read at
spawn. children start in the order added. returns the child spec, or 0 when
spec holds ALPH_SUP_MAX_CHILDREN already. thread: any.

### `alph_sup_add_value`

```mettle
export fn alph_sup_add_value<T>(
    spec: AlphSupSpec*, state: T*,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> AlphChildSpec*
```

adds a child whose state starts as a copy of *state; otherwise as
alph_sup_add_bytes. thread: any.

### `alph_sup_add`

```mettle
export fn alph_sup_add(
    spec: AlphSupSpec*,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> AlphChildSpec*
```

adds a child with no state. otherwise as alph_sup_add_bytes. thread: any.

### `alph_sup_add_sup`

```mettle
export fn alph_sup_add_sup(spec: AlphSupSpec*, child: AlphSupSpec*) -> AlphChildSpec*
```

adds supervisor child as a child, so trees nest; keep child and the states
its children copy alive until the parent is spawned. its shutdown_ms is
ALPH_SUP_WAIT. returns the child spec, or 0 when spec is full.

### `alph_sup_ack`

```mettle
export fn alph_sup_ack(ctx: AlphCtx*, init: AlphMsg*)
```

tells the supervisor a sync_start child finished starting; call it from the
ALPH_TAG_INIT handler, passing that message.

### `alph_sup_which`

```mettle
export fn alph_sup_which(ctx: AlphCtx*, sup: int64, timeout_ms: int64) -> int64
```

asks supervisor sup (static or dynamic) for its children; answered by
ALPH_TAG_CHILDREN, arg the count and the payload that many AlphChildInfo
(read with alph_msg_bytes). returns as alph_request.

### `alph_sup_terminate`

```mettle
export fn alph_sup_terminate(ctx: AlphCtx*, sup: int64, pid: int64, timeout_ms: int64) -> int64
```

asks supervisor sup (static or dynamic) to stop child pid and not restart it.
answered by ALPH_TAG_SUP_ANSWER: arg 1 once it exited, 0 at once if pid is
not its child or it is busy restarting. a static supervisor keeps the spec
for alph_sup_restart. returns as alph_request.

### `alph_sup_restart`

```mettle
export fn alph_sup_restart(ctx: AlphCtx*, sup: int64, index: int64, timeout_ms: int64) -> int64
```

asks static supervisor sup to restart child index, stopped by
alph_sup_terminate. answered by ALPH_TAG_SUP_ANSWER: the new pid, or 0 when
that child is not stopped, the index is wrong or sup is dynamic. returns as
alph_request.

### `alph_sup_handle`

```mettle
export fn alph_sup_handle(ctx: AlphCtx*, m: AlphMsg*) -> int64
```

a supervisor's handler, for use where a handler is asked for, with a state
from alph_sup_bytes.

### `alph_sup_bytes`

```mettle
export fn alph_sup_bytes(spec: AlphSupSpec*, size: int64*) -> rawptr
```

builds a supervisor's initial state from spec, for starts that take a state
and handler, such as alph_dyn_start_with with alph_sup_handle. returns a
malloc'd block (size in *size; free it once copied), or 0 when out of memory.
thread: any.

### `alph_spawn_sup`

```mettle
export fn alph_spawn_sup(ctx: AlphCtx*, spec: AlphSupSpec*) -> int64
```

spawns a supervisor linked to the caller; spec is copied with every child's
initial state. returns the pid, or 0 when the node is full or out of memory.

### `alph_node_spawn_sup`

```mettle
export fn alph_node_spawn_sup(node: AlphNode*, spec: AlphSupSpec*) -> int64
```

as alph_spawn_sup, but a top-level supervisor with no parent; stop it with
alph_node_exit_signal(node, pid, ALPH_SHUTDOWN). thread: any.

## alph/heal/medic

A repair actor attached to another actor, so a crash keeps
its pid and mailbox.

what a repair function returns.
```text
ALPH_HEAL_RESUME  go on; drop that message
ALPH_HEAL_RETRY   go on, and handle that message again
ALPH_HEAL_RESET   start over from the state at attach; ALPH_TAG_INIT runs again
ALPH_HEAL_FAIL    the actor exits and its supervisor takes over
```

```mettle
export const ALPH_HEAL_RESUME: int64 = 0;
export const ALPH_HEAL_RETRY: int64 = 1;
export const ALPH_HEAL_RESET: int64 = 2;
export const ALPH_HEAL_FAIL: int64 = 3;
```

### `AlphRepair`

```mettle
export struct AlphRepair {
  patient: int64;
  reason: int64;
  state: rawptr;
  state_size: int64;
  message: AlphMsg*;
  repairs: int64;
}
```

one crash, as given to a repair function; valid only during the call. state
is the actor's state as the crash left it (repair may change it); message is
the one it was handling; repairs counts this period's, this one included.

### `AlphMedicSpec`

```mettle
export struct AlphMedicSpec {
  max_repairs: int64;
  period_ms: int64;
  repair: fn(AlphCtx*, AlphRepair*) -> int64 with alloc, syscall, asm;
}
```

a medic's definition: fill it with alph_medic_init, then change:
```text
max_repairs  repairs allowed within period_ms, one more is ALPH_HEAL_FAIL (default 3, at most 63)
period_ms    default 10000
```
a repair return that is not an ALPH_HEAL_ value counts as ALPH_HEAL_FAIL.

### `alph_medic_init`

```mettle
export fn alph_medic_init(spec: AlphMedicSpec*,
                          repair: fn(AlphCtx*, AlphRepair*) -> int64 with alloc, syscall, asm)
```

fills spec with the defaults (3 repairs per 10000 ms) and the repair
function. thread: any.

### `alph_attach_medic`

```mettle
export fn alph_attach_medic(ctx: AlphCtx*, spec: AlphMedicSpec*) -> int64
```

attaches a medic to the calling actor; ALPH_HEAL_RESET returns to the state
at the call, so attach at the end of ALPH_TAG_INIT. spec is copied. returns
the medic's pid, or 0 when the node is full or out of memory. while a medic
lives, attaching again keeps it; if it dies, the actor runs on and its next
crash goes to its supervisor. thread: the actor's own handler.

## alph/heal/dynamic

Supervisors whose children are added at run time, as in
otp's DynamicSupervisor.

the reply to a start request: m->ref is the request, m->arg the new child's
pid, or 0 when not started.

```mettle
export const ALPH_TAG_STARTED: int64 = 12;
```

### `AlphDynSpec`

```mettle
export struct AlphDynSpec {
  restart: int64;
  shutdown_ms: int64;
  max_restarts: int64;
  period_ms: int64;
  max_children: int64;
  backoff_ms: int64;
  backoff_max_ms: int64;
  jitter_pct: int64;
  handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm;
}
```

a dynamic supervisor's definition: alph_dyn_init, change these, then
alph_spawn_dyn.
```text
restart         ALPH_PERMANENT (default), ALPH_TRANSIENT or ALPH_TEMPORARY; alph_dyn_start_opts overrides
shutdown_ms     time to stop before ALPH_KILL; 0 kills at once; default 5000
max_restarts    restarts allowed within period_ms before giving up; default 3, at most 63
period_ms       default 5000; 0 means no limit
max_children    0 (default) is no limit
backoff_ms      wait before restarting a failing child, doubling up to backoff_max_ms; 0 (default) is none
backoff_max_ms  cap on the backoff; 0 means no cap
jitter_pct      each backoff is cut by a random 0..jitter_pct percent; default 0
```
past max_restarts it exits with ALPH_SHUTDOWN; its children get
ALPH_SHUTDOWN, then ALPH_KILL.

### `AlphDynOpts`

```mettle
export struct AlphDynOpts {
  restart: int64;
  shutdown_ms: int64;
  flags: int64;
}
```

options for one child, for alph_dyn_start_opts: fill with alph_dyn_opts, then
change.
```text
restart      ALPH_PERMANENT (default), ALPH_TRANSIENT or ALPH_TEMPORARY
shutdown_ms  0 kills at once; ALPH_SUP_WAIT waits as long as it takes; default 5000
flags        spawn flags besides ALPH_LINK, such as ALPH_BOUND; default 0
```

### `AlphDyn`

```mettle
export struct AlphDyn {
  spec: AlphDynSpec;
  children: int64;
  count: int64;
  cap: int64;
  stopping: int64;
  exit_reason: int64;
  timer: int64;
  restarts: int64[64];
  restart_count: int64;
  next_id: int64;
  rng: int64;
}
```

a dynamic supervisor's state for alph_sup_add_dyn; the fields are private.

### `alph_dyn_init`

```mettle
export fn alph_dyn_init(spec: AlphDynSpec*,
                        handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm)
```

fills spec with the defaults listed at AlphDynSpec for children that run
handler. thread: any.

### `alph_dyn_handle`

```mettle
export fn alph_dyn_handle(ctx: AlphCtx*, m: AlphMsg*) -> int64
```

a dynamic supervisor's handler; alph_sup_add_dyn uses it.

### `alph_spawn_dyn`

```mettle
export fn alph_spawn_dyn(ctx: AlphCtx*, spec: AlphDynSpec*) -> int64
```

spawns a dynamic supervisor linked to the caller; spec is copied. returns the
pid, or 0 when the node is full or out of memory.

### `alph_node_spawn_dyn`

```mettle
export fn alph_node_spawn_dyn(node: AlphNode*, spec: AlphDynSpec*) -> int64
```

as alph_spawn_dyn, but with no parent; stop it with
alph_node_exit_signal(node, pid, ALPH_SHUTDOWN). thread: any.

### `alph_dyn_start_bytes`

```mettle
export fn alph_dyn_start_bytes(ctx: AlphCtx*, sup: int64, data: rawptr, size: int64,
                               timeout_ms: int64) -> int64
```

asks dynamic supervisor sup to start a child whose state is size bytes at
data (copied). answered by ALPH_TAG_STARTED (arg the new pid, or 0),
ALPH_TAG_DOWN or ALPH_TAG_TIMEOUT. returns as alph_request.

### `alph_dyn_start_value`

```mettle
export fn alph_dyn_start_value<T>(ctx: AlphCtx*, sup: int64, state: T*,
                                  timeout_ms: int64) -> int64
```

asks sup to start a child whose state is one T, copied. otherwise as
alph_dyn_start_bytes.

### `alph_dyn_start`

```mettle
export fn alph_dyn_start(ctx: AlphCtx*, sup: int64, arg: int64, timeout_ms: int64) -> int64
```

asks sup to start a child whose state is one int64 holding arg. otherwise as
alph_dyn_start_bytes.

### `alph_dyn_start_with`

```mettle
export fn alph_dyn_start_with(
    ctx: AlphCtx*, sup: int64, data: rawptr, size: int64, timeout_ms: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

asks sup to start a child that runs handler instead of the spec's, with size
bytes at data (copied) as its state. for a supervisor child, pass
alph_sup_bytes(&spec, &size) as data and free it after.

### `alph_dyn_opts`

```mettle
export fn alph_dyn_opts(opts: AlphDynOpts*)
```

fills opts with the defaults listed at AlphDynOpts. thread: any.

### `alph_dyn_start_opts`

```mettle
export fn alph_dyn_start_opts(
    ctx: AlphCtx*, sup: int64, data: rawptr, size: int64, opts: AlphDynOpts*, timeout_ms: int64,
    handler: fn(AlphCtx*, AlphMsg*) -> int64 with alloc, syscall, asm) -> int64
```

as alph_dyn_start_with, with the restart type, shutdown_ms and spawn flags
from opts.

### `alph_node_dyn_start_bytes`

```mettle
export fn alph_node_dyn_start_bytes(node: AlphNode*, sup: int64, data: rawptr,
                                    size: int64) -> int64
```

as alph_dyn_start_bytes with the spec's handler, from outside the node;
nobody hears the answer. returns ALPH_SENT, or as alph_node_send. thread:
any.

### `alph_sup_add_dyn`

```mettle
export fn alph_sup_add_dyn(spec: AlphSupSpec*, dyn: AlphDyn*,
                           dyn_spec: AlphDynSpec*) -> AlphChildSpec*
```

adds dynamic supervisor dyn as a child of spec; dyn must stay alive until the
parent is spawned. returns the child spec, or 0 when spec is full. thread:
any.

## alph/work/pool

Threads for blocking work such as file io, run by ALPH_BOUND
workers a dispatcher feeds.

the answers to alph_offload. a job that times out still runs and its result
is dropped.
```text
ALPH_TAG_DONE    arg is the work function's return, the payload the bytes it put in its AlphOut
ALPH_TAG_FAILED  arg is ALPH_CRASHED (trap), ALPH_FULL (queue full) or the reason given to alph_exit_now
```

```mettle
export const ALPH_TAG_DONE: int64 = 15;
export const ALPH_TAG_FAILED: int64 = 16;
```

### `AlphOut`

```mettle
export struct AlphOut {
  ctx: AlphCtx*;
  data: int64;
  len: int64;
  cap: int64;
}
```

where a work function puts its result bytes; fill it with alph_out_bytes.

### `alph_out_bytes`

```mettle
export fn alph_out_bytes(out: AlphOut*, data: rawptr, size: int64) -> bool
```

appends size bytes at data to out. returns false when the worker's heap is
full (heap_limit), leaving out as it was. thread: the work function that got
out.

### `alph_spawn_pool`

```mettle
export fn alph_spawn_pool(ctx: AlphCtx*, workers: int64, queue: int64) -> int64
```

spawns a pool of workers threads (at least 1) that holds up to queue waiting
jobs (at least 1; more fail with ALPH_FULL), linked to the caller so it exits
with it. returns its pid, or 0.

### `alph_node_spawn_pool`

```mettle
export fn alph_node_spawn_pool(node: AlphNode*, workers: int64, queue: int64) -> int64
```

as alph_spawn_pool, but a top-level pool with no parent; stop it with
alph_node_exit_signal(node, pid, ALPH_SHUTDOWN). thread: any.

### `alph_offload`

```mettle
export fn alph_offload(ctx: AlphCtx*, pool: int64, input: rawptr, size: int64, timeout_ms: int64,
                       work: fn(rawptr, int64, AlphOut*) -> int64 with alloc, syscall, asm) -> int64
```

runs work(copy of input, size, out) on a worker thread, where it may block;
work must not keep pointers into input or out. returns the ref, or ALPH_FULL
or ALPH_NOMEM when not sent.

## alph/work/limiter

A counting semaphore as an actor, first come first served.

the answer to alph_acquire: the permit is the caller's. m->ref is the ref
alph_acquire returned.

```mettle
export const ALPH_TAG_GRANTED: int64 = 19;
```

### `alph_spawn_limiter`

```mettle
export fn alph_spawn_limiter(ctx: AlphCtx*, permits: int64) -> int64
```

spawns a limiter with permits permits (at least 1), linked to the caller.
returns its pid, or 0.

### `alph_node_spawn_limiter`

```mettle
export fn alph_node_spawn_limiter(node: AlphNode*, permits: int64) -> int64
```

as alph_spawn_limiter, but a top-level limiter with no parent. thread: any.

### `alph_acquire`

```mettle
export fn alph_acquire(ctx: AlphCtx*, limiter: int64) -> int64
```

asks limiter for a permit, answered by ALPH_TAG_GRANTED or ALPH_TAG_DOWN with
the returned ref. has no timeout: to give up, use alph_release. returns the
ref, or ALPH_FULL or ALPH_NOMEM.

### `alph_release`

```mettle
export fn alph_release(ctx: AlphCtx*, limiter: int64, ref: int64) -> int64
```

gives back the permit named by ref, or withdraws the request if it still
waits. returns as alph_send; on ALPH_FULL try again later, or exit, which
also gives it back.

## alph/work/task

One-shot tasks and a bounded parallel map, answered by
message. a late answer after ALPH_TAG_TIMEOUT is dropped.

the answer to alph_task: arg is what the function returned and ref is the ref
alph_task returned.

```mettle
export const ALPH_TAG_TASK_DONE: int64 = 51;
```

the answer to alph_task_map: arg is how many items failed, the payload is one
AlphTaskResult per item in item order, and ref is the ref alph_task_map
returned.

```mettle
export const ALPH_TAG_TASK_ALL: int64 = 52;
```

### `AlphTaskResult`

```mettle
export struct AlphTaskResult {
  ok: int64;
  value: int64;
}
```

one item's outcome in an ALPH_TAG_TASK_ALL answer: ok is 1 when the function
returned, 0 when it crashed or timed out; value is what it returned, 0 when
it failed.

### `alph_task`

```mettle
export fn alph_task(ctx: AlphCtx*, data: rawptr, size: int64, timeout_ms: int64,
                    work: fn(AlphCtx*, rawptr, int64) -> int64 with alloc, syscall, asm) -> int64
```

runs work on a copy of size bytes at data in a task; answered by
ALPH_TAG_TASK_DONE, ALPH_TAG_DOWN if it crashes, or ALPH_TAG_TIMEOUT after
timeout_ms (0 waits for ever; a late answer is dropped). work may allocate,
send and spawn, but must not block. returns the ref, 0 when the node is full,
or as alph_request.

### `alph_task_map`

```mettle
export fn alph_task_map(
    ctx: AlphCtx*, items: rawptr, count: int64, item_size: int64, max_tasks: int64,
    item_timeout_ms: int64, timeout_ms: int64,
    work: fn(AlphCtx*, rawptr, int64) -> int64 with alloc, syscall, asm) -> int64
```

runs work over count items of item_size bytes at items (copied), at most
max_tasks at once, each given item_timeout_ms; timeout_ms bounds the whole
map (0 means no limit for both). answered by ALPH_TAG_TASK_ALL, or
ALPH_TAG_DOWN if the coordinator crashes. returns the ref, or as alph_task.

## alph/work/agent

State behind an actor, read and updated one message at a
time.

the answer to alph_agent_get: the payload is a copy of the state.

```mettle
export const ALPH_TAG_AGENT_STATE: int64 = 55;
```

the answer to alph_agent_update: arg is what the function returned.

```mettle
export const ALPH_TAG_AGENT_DONE: int64 = 56;
```

### `alph_agent_handle`

```mettle
export fn alph_agent_handle(ctx: AlphCtx*, m: AlphMsg*) -> int64
```

an agent's handler, for alph_sup_add_bytes(spec, state, size,
&alph_agent_handle).

### `alph_spawn_agent`

```mettle
export fn alph_spawn_agent(ctx: AlphCtx*, flags: int64, state: rawptr, size: int64) -> int64
```

spawns an agent holding a copy of size bytes at state; flags as alph_spawn.
returns its pid, or 0 when the node is full or out of memory.

### `alph_agent_get`

```mettle
export fn alph_agent_get(ctx: AlphCtx*, agent: int64, timeout_ms: int64) -> int64
```

asks agent for a copy of its state, answered by ALPH_TAG_AGENT_STATE. returns
as alph_request.

### `alph_agent_update`

```mettle
export fn alph_agent_update(ctx: AlphCtx*, agent: int64, arg: int64, timeout_ms: int64,
                            f: fn(rawptr, int64, int64) -> int64 with alloc, syscall, asm) -> int64
```

runs f(state, size, arg) inside agent, which may change the state in place.
answered by ALPH_TAG_AGENT_DONE, or ALPH_TAG_DOWN if f crashes. returns as
alph_request.

### `alph_agent_cast`

```mettle
export fn alph_agent_cast(ctx: AlphCtx*, agent: int64, arg: int64,
                          f: fn(rawptr, int64, int64) -> int64 with alloc, syscall, asm) -> int64
```

as alph_agent_update with no answer. returns as alph_send.

## alph/net/port

Wait until a tcp port accepts connections.

the waiter's answer to its parent: arg is 1 when a connection was accepted, 0
after tries failed attempts.

```mettle
export const ALPH_TAG_PORT_READY: int64 = 24;
```

### `alph_spawn_port_wait`

```mettle
export fn alph_spawn_port_wait(ctx: AlphCtx*, ip4: int64, port: int64, interval_ms: int64,
                               tries: int64) -> int64
```

spawns an actor, linked to the caller, that tries ip4:port (alph_ip4) every
interval_ms, at most tries times (each at least 1), and answers once with
ALPH_TAG_PORT_READY. an exit signal stops it early. returns its pid, or 0
when an argument is out of range or the node is full.

## alph/net/dist

Actors on other nodes, as on beam, over tcp encrypted with
noise (alph/net/noise), reached through local proxy actors.

the answer to alph_dist_connect: arg is the connection's pid, or 0.

```mettle
export const ALPH_TAG_DIST_UP: int64 = 30;
export const ALPH_TAG_DIST_FOUND: int64 = 31;
export const ALPH_TAG_DIST_PORT: int64 = 41;
export const ALPH_TAG_DIST_READY: int64 = 42;
```

### `alph_dist_start`

```mettle
export fn alph_dist_start(ctx: AlphCtx*, ip4: int64, port: int64, cookie: string) -> int64
```

starts this node's dist manager, linked to the caller, listening on ip4:port
(port 0 picks a free port). it registers as "alph.dist" and sends the caller
ALPH_TAG_DIST_READY with the port; connect and look up names only after that.
nodes connect only with the same cookie, whose sha-256 is the noise
pre-shared key and never crosses the network: keep it secret, long and
random. returns the pid, or 0 when the cookie is empty, there is no
randomness for the key or the node is full. if listening fails, the manager
exits at once with ALPH_SHUTDOWN.

### `alph_dist_connect`

```mettle
export fn alph_dist_connect(ctx: AlphCtx*, ip4: int64, port: int64, timeout_ms: int64) -> int64
```

connects to the node listening on ip4:port. answered by ALPH_TAG_DIST_UP, arg
the connection's pid, or 0 when the node is unreachable or holds another
cookie. monitor that pid to hear when the node goes away; a connection whose
send queue fills is closed and everything over it sees ALPH_NOCONNECTION.
returns the ref, or ALPH_GONE when no dist manager runs, or ALPH_FULL.

### `alph_dist_whereis`

```mettle
export fn alph_dist_whereis(ctx: AlphCtx*, conn: int64, name: string, timeout_ms: int64) -> int64
```

looks up name in the registry of the node at the other end of conn. answered
by ALPH_TAG_DIST_FOUND with arg a local proxy for that actor, or 0 when the
name is not registered there. the proxy exits with the remote actor's reason,
or ALPH_NOCONNECTION when the connection is lost; links are two way and an
exit signal to it, kill included, reaches the remote actor. returns as
alph_request.

### `alph_dist_port`

```mettle
export fn alph_dist_port(ctx: AlphCtx*, timeout_ms: int64) -> int64
```

asks this node's dist manager for the port it listens on, for one started
with port 0. answered by ALPH_TAG_DIST_PORT with arg the port. returns the
ref, or ALPH_GONE when no manager runs.

## alph/net/noise

The Noise_XXpsk3_25519_ChaChaPoly_SHA256 handshake and
ciphers (noiseprotocol.org, revision 34).

the longest noise message, and the most plaintext one transport message can
carry.

```mettle
export const ALPH_NOISE_MAX: int64 = 65535;
export const ALPH_NOISE_PLAIN_MAX: int64 = 65519;
```

### `AlphNoiseCipher`

```mettle
export struct AlphNoiseCipher {
  k: CrKey32;
  n: int64;
}
```

one direction of an established session.

### `AlphNoise`

```mettle
export struct AlphNoise {
  initiator: int64;
  step: int64;
  h: uint8[32];
  ck: uint8[32];
  c: AlphNoiseCipher;
  has_key: int64;
  s_sk: CrX25519Secret;
  s_pk: CrX25519Public;
  e_sk: CrX25519Secret;
  e_pk: CrX25519Public;
  fixed_e: int64;      // alph_noise_set_ephemeral was called
  re: CrX25519Public;
  rs: CrX25519Public;
  psk: uint8[32];
}
```

a handshake in progress; fill it with alph_noise_init.

### `alph_noise_init`

```mettle
export fn alph_noise_init(n: AlphNoise*, initiator: bool, s_sk: CrX25519Secret*,
                          psk: uint8*) -> bool
```

starts a handshake; initiator is true on the side that connects. psk is 32
bytes both sides share (alph uses the sha-256 of the cluster cookie). returns
false when cryptex fails. thread: any.

### `alph_noise_set_ephemeral`

```mettle
export fn alph_noise_set_ephemeral(n: AlphNoise*, e_sk: CrX25519Secret*) -> bool
```

uses e_sk as the next ephemeral key instead of a random one. for tests
against fixed vectors only; a handshake in use must never reuse one.

### `alph_noise_write`

```mettle
export fn alph_noise_write(n: AlphNoise*, out: uint8*, cap: int64, out_len: int64*) -> bool
```

writes this side's next handshake message to out (cap at least 96 bytes), its
length to *out_len. returns false when it is not this side's turn or cryptex
fails. thread: the state's owner.

### `alph_noise_read`

```mettle
export fn alph_noise_read(n: AlphNoise*, msg: uint8*, len: int64) -> bool
```

reads the other side's next handshake message. returns false when it is not
its turn, the length is wrong or it does not authenticate (a wrong pre-shared
key shows up on the responder's side of the third message). thread: the
state's owner.

### `alph_noise_done`

```mettle
export fn alph_noise_done(n: AlphNoise*) -> bool
```

true once all three handshake messages are done. thread: the owner.

### `alph_noise_peer`

```mettle
export fn alph_noise_peer(n: AlphNoise*, out: CrX25519Public*)
```

the other side's static public key, valid once the handshake is done. thread:
the state's owner.

### `alph_noise_split`

```mettle
export fn alph_noise_split(n: AlphNoise*, send: AlphNoiseCipher*, recv: AlphNoiseCipher*) -> bool
```

ends a finished handshake: fills the sending and receiving ciphers and wipes
the handshake's secrets. returns false when it is not done. thread: the
state's owner.

### `alph_noise_seal`

```mettle
export fn alph_noise_seal(c: AlphNoiseCipher*, out: uint8*, pt: uint8*, len: int64) -> bool
```

encrypts len bytes at pt (at most ALPH_NOISE_PLAIN_MAX) to out (len + 16
bytes). returns false when len is too long or the nonce is exhausted. thread:
the cipher's owner.

### `alph_noise_open`

```mettle
export fn alph_noise_open(c: AlphNoiseCipher*, out: uint8*, ct: uint8*, len: int64) -> bool
```

decrypts a transport message of len bytes at ct to out (len - 16 bytes).
returns false when it does not authenticate. thread: the cipher's owner.

## alph/sys/atomic

64-bit atomics on x86-64 (tso: plain loads acquire, plain
stores release).

### `alph_atomic_load`

```mettle
export fn alph_atomic_load(p: int64*) -> int64
```

reads *p with acquire order: later reads and writes stay after it.

### `alph_atomic_store`

```mettle
export fn alph_atomic_store(p: int64*, v: int64)
```

writes v to *p with release order. a later load may still pass it; use
alph_atomic_store_sc when that matters.

### `alph_atomic_store_sc`

```mettle
export fn alph_atomic_store_sc(p: int64*, v: int64)
```

writes v to *p, sequentially consistent: no later load is reordered before
it.

### `alph_atomic_swap`

```mettle
export fn alph_atomic_swap(p: int64*, v: int64) -> int64
```

stores v in *p and returns the value it replaced. sequentially consistent.

### `alph_atomic_cas`

```mettle
export fn alph_atomic_cas(p: int64*, expected: int64, desired: int64) -> int64
```

stores desired in *p if *p equals expected. returns the value *p held before.
sequentially consistent.

### `alph_atomic_add`

```mettle
export fn alph_atomic_add(p: int64*, delta: int64) -> int64
```

adds delta to *p and returns the value from before the add. sequentially
consistent.

### `alph_atomic_fence`

```mettle
export fn alph_atomic_fence()
```

a full barrier: a locked no-op on the stack, as linux's smp_mb(), cheaper
than mfence on x86. it writes the red zone, which a leaf may use.

### `alph_cpu_relax`

```mettle
export fn alph_cpu_relax()
```

a hint inside spin loops: lets the sibling hyperthread run. no effect on
memory.

## alph/sys/clock

Monotonic time and futex parking.

### `alph_now_ns`

```mettle
export fn alph_now_ns() -> int64
```

monotonic ns, never going backwards; only differences mean anything.

### `alph_realtime_ns`

```mettle
export fn alph_realtime_ns() -> int64
```

wall-clock ns since 1970. it jumps when the time is set: use it only to
convert kernel timestamps.

### `alph_now_ms`

```mettle
export fn alph_now_ms() -> int64
```

monotonic time in milliseconds, as alph_now_ns.

### `alph_futex_wait`

```mettle
export fn alph_futex_wait(word: int64*, expected: int64, timeout_ns: int64)
```

sleeps while the low 32 bits of *word equal expected, at most timeout_ns
(negative: no limit). callers re-check: it returns on any wake.

### `alph_futex_wake`

```mettle
export fn alph_futex_wake(word: int64*, count: int64)
```

wakes up to count threads sleeping in alph_futex_wait on word.

## alph/sys/thread

Threads with a guard page, an alternate signal stack and a
crash recovery registration.

### `AlphThread`

```mettle
export struct AlphThread {
  body: fn(int64) -> int64;
  arg: int64;
  stack_size: int64;
  guard: int64;
  altstack: int64;
  result: int64;
  recover: AlphRecover;
}
```

keep it in place until alph_thread_join returns. result is what body
returned.

### `alph_thread_start`

```mettle
export fn alph_thread_start(t: AlphThread*, body: fn(int64) -> int64, arg: int64,
                            stack_size: int64) -> int64
```

at least 64 kib of stack (smaller values are raised). t belongs to the thread
until joined. returns the handle, or 0 when it could not start.

### `alph_thread_join`

```mettle
export fn alph_thread_join(handle: int64, t: AlphThread*) -> int64
```

returns what body returned. handle is from alph_thread_start and t is the
same storage. thread: any but the joined one.

### `alph_cpu_count`

```mettle
export fn alph_cpu_count() -> int64
```

the number of cpus this process may run on, at least 1.

## alph/sys/recover

Crash recovery points on x86-64 linux, hooked into the
mettle runtime.

### `AlphRecover`

```mettle
export struct AlphRecover {
  // rbx, rbp, 2 unused, r12, r13, r14, r15, rsp, rip: the layout the runtime's
  // signal path restores (crash_handler.c).
  regs: int64[10];
  stack_lo: int64;
  stack_hi: int64;
  armed: int64;
  crashes: int64;
  owner: int64;
}
```

one thread's recovery point: register it, then save into regs. crashes counts
resumes; owner is free for the registrant.

### `alph_recover_save`

```mettle
export fn alph_recover_save(regs: int64*) -> int64
```

saves callee-saved registers, rsp and the return address. returns 0, and 1
again when a crash resumes here: arm first, keep the frame alive, re-read
locals from memory after a resume. programs need -s (an inline trap exit
skips the hook). the safe build mode is not supported: the jump does not
unwind its shadow call stack.

### `alph_recover_resume`

```mettle
export fn alph_recover_resume(regs: int64)
```

jumps back to the point saved in regs, where alph_recover_save returns 1.
thread: the one that saved regs. never call it with a frame that has
returned.

### `alph_recover_quiet`

```mettle
export fn alph_recover_quiet(on: bool)
```

with on true, a crash the hook recovers prints no stack trace or report. it
sets a process-wide flag.

### `alph_recover_hook_point`

```mettle
export fn alph_recover_hook_point(stack: int64) -> int64
```

called by the runtime on a crash, inside a signal handler, so it only reads:
the armed point of the thread whose stack holds stack, or 0 to end the
process.

### `alph_recover_current`

```mettle
export fn alph_recover_current() -> AlphRecover*
```

the armed recovery point of the calling thread, or 0 when none is armed.

### `alph_recover_hook_wait`

```mettle
export fn alph_recover_hook_wait(slot: int64) -> int64
```

called by the runtime: always resumes, disarming the point. regs is the first
field, so the slot is the AlphRecover.

### `alph_recover_hook_jump`

```mettle
export fn alph_recover_hook_jump(slot: int64)
```

called by the runtime on the trap path: jumps to the recovery point.

### `alph_recover_register`

```mettle
export fn alph_recover_register(r: AlphRecover*, lo: int64, hi: int64) -> bool
```

registers r for the thread whose stack is [lo, hi) and installs the crash
hook on first use. keep r in place until alph_recover_unregister. returns
false when 256 threads are registered.

### `alph_recover_register_here`

```mettle
export fn alph_recover_register_here(r: AlphRecover*, below: int64, above: int64) -> bool
```

registers the calling thread when alph did not create it, such as the main
thread: its stack runs from here minus below to here plus above. returns
false when the table is full.

### `alph_recover_unregister`

```mettle
export fn alph_recover_unregister(r: AlphRecover*)
```

frees r's table slot for the next thread.

### `alph_recover_arm`

```mettle
export fn alph_recover_arm(r: AlphRecover*)
```

arms r: a crash on its thread resumes at the last alph_recover_save. arm
before saving.

### `alph_recover_disarm`

```mettle
export fn alph_recover_disarm(r: AlphRecover*)
```

disarms r: a crash on its thread ends the process again.

## alph/sys/fd

Thin wrappers over descriptor, epoll and socket system calls.

### `alph_sys_read`

```mettle
export fn alph_sys_read(fd: int64, buf: rawptr, size: int64) -> int64
```

returns the count, 0 at end of file, or a negative errno (-ALPH_EAGAIN when a
non-blocking descriptor is empty).

### `alph_sys_write`

```mettle
export fn alph_sys_write(fd: int64, buf: rawptr, size: int64) -> int64
```

returns the count written, which may be less than size, or a negative errno.

### `alph_sys_close`

```mettle
export fn alph_sys_close(fd: int64) -> int64
```

returns 0 or a negative errno.

### `alph_sys_nonblock`

```mettle
export fn alph_sys_nonblock(fd: int64) -> int64
```

returns 0 or a negative errno.

### `alph_sys_epoll`

```mettle
export fn alph_sys_epoll() -> int64
```

closed on exec. returns the descriptor or a negative errno.

### `alph_sys_epoll_ctl`

```mettle
export fn alph_sys_epoll_ctl(ep: int64, op: int64, fd: int64, events: int64, data: int64) -> int64
```

op is ALPH_EPOLL_CTL_ADD, _MOD or _DEL; data comes back with each event for
fd. returns 0 or a negative errno. thread: any.

### `alph_sys_epoll_wait`

```mettle
export fn alph_sys_epoll_wait(ep: int64, events: rawptr, max: int64, timeout_ms: int64) -> int64
```

waits up to timeout_ms (negative: no limit); stores up to max events of 12
bytes. returns how many, or a negative errno (-4: a signal interrupted).

### `alph_sys_epoll_wait_ns`

```mettle
export fn alph_sys_epoll_wait_ns(ep: int64, events: rawptr, max: int64,
                                 timeout_ns: int64) -> int64
```

epoll_pwait2 (linux 5.11): the timeout is in nanoseconds (negative: no
limit). returns -38 (enosys) on older kernels.

### `alph_sys_event_mask`

```mettle
export fn alph_sys_event_mask(events: rawptr, i: int64) -> int64
```

the events mask of event i.

### `alph_sys_event_data`

```mettle
export fn alph_sys_event_data(events: rawptr, i: int64) -> int64
```

the data word of event i.

### `alph_sys_eventfd`

```mettle
export fn alph_sys_eventfd() -> int64
```

non-blocking, closed on exec. writing 8 bytes to it makes it readable until
it is read.

### `alph_sys_sockaddr`

```mettle
export fn alph_sys_sockaddr(addr: uint8*, ip4: int64, port: int64)
```

fills a 16 byte sockaddr_in for ip4 (host order, as from alph_ip4) and port.

### `alph_sys_tcp_socket`

```mettle
export fn alph_sys_tcp_socket() -> int64
```

non-blocking, closed on exec. returns the descriptor or a negative errno.

### `alph_sys_setsockopt`

```mettle
export fn alph_sys_setsockopt(fd: int64, level: int64, name: int64, value: int64) -> int64
```

returns 0 or a negative errno.

## alph/sys/linux

The linux x86-64 system call numbers and flags alph uses.

system call numbers.

```mettle
export const ALPH_SYS_READ: int64 = 0;
export const ALPH_SYS_WRITE: int64 = 1;
export const ALPH_SYS_CLOSE: int64 = 3;
export const ALPH_SYS_MMAP: int64 = 9;
export const ALPH_SYS_MADVISE: int64 = 28;
export const ALPH_MADV_NOHUGEPAGE: int64 = 15;
export const ALPH_MADV_DONTNEED: int64 = 4;
export const ALPH_MAP_NORESERVE: int64 = 0x4000;
export const ALPH_SYS_MPROTECT: int64 = 10;
export const ALPH_SYS_MUNMAP: int64 = 11;
export const ALPH_SYS_SOCKET: int64 = 41;
export const ALPH_SYS_CONNECT: int64 = 42;
export const ALPH_SYS_SHUTDOWN: int64 = 48;
export const ALPH_SYS_BIND: int64 = 49;
export const ALPH_SYS_LISTEN: int64 = 50;
export const ALPH_SYS_GETSOCKNAME: int64 = 51;
export const ALPH_SYS_SETSOCKOPT: int64 = 54;
export const ALPH_SYS_RECVMSG: int64 = 47;
export const ALPH_SYS_GETSOCKOPT: int64 = 55;
export const ALPH_SYS_FCNTL: int64 = 72;
export const ALPH_SYS_SIGALTSTACK: int64 = 131;
export const ALPH_SYS_FUTEX: int64 = 202;
export const ALPH_SYS_SCHED_GETAFFINITY: int64 = 204;
export const ALPH_SYS_CLOCK_GETTIME: int64 = 228;
export const ALPH_SYS_EPOLL_WAIT: int64 = 232;
export const ALPH_SYS_EPOLL_PWAIT2: int64 = 441;
export const ALPH_SYS_PRCTL: int64 = 157;
export const ALPH_PR_SET_TIMERSLACK: int64 = 29;
export const ALPH_PR_SET_NAME: int64 = 15;
export const ALPH_SYS_PRLIMIT64: int64 = 302;
export const ALPH_SYS_SCHED_YIELD: int64 = 24;
export const ALPH_RLIMIT_NOFILE: int64 = 7;
export const ALPH_SYS_EPOLL_CTL: int64 = 233;
export const ALPH_SYS_ACCEPT4: int64 = 288;
export const ALPH_SYS_EVENTFD2: int64 = 290;
export const ALPH_SYS_EPOLL_CREATE1: int64 = 291;
export const ALPH_SYS_OPEN: int64 = 2;
export const ALPH_SYS_RT_SIGPROCMASK: int64 = 14;
export const ALPH_SYS_RT_SIGACTION: int64 = 13;
export const ALPH_SYS_ACCESS: int64 = 21;
export const ALPH_SYS_DUP2: int64 = 33;
export const ALPH_SYS_CLONE: int64 = 56;
export const ALPH_SYS_EXECVE: int64 = 59;
export const ALPH_SYS_KILL: int64 = 62;
export const ALPH_SYS_CHDIR: int64 = 80;
export const ALPH_SYS_SETPGID: int64 = 109;
export const ALPH_SYS_EXIT_GROUP: int64 = 231;
export const ALPH_SYS_WAITID: int64 = 247;
export const ALPH_SYS_PIPE2: int64 = 293;
export const ALPH_SYS_PIDFD_OPEN: int64 = 434;
export const ALPH_SYS_SIGNALFD4: int64 = 289;
export const ALPH_SYS_GETPID: int64 = 39;
export const ALPH_SYS_GETPGID: int64 = 121;
```

flags for those calls.

```mettle
export const ALPH_PROT_NONE: int64 = 0;
export const ALPH_PROT_READ_WRITE: int64 = 3;
export const ALPH_MAP_PRIVATE_ANONYMOUS: int64 = 0x22;
export const ALPH_SS_DISABLE: int64 = 2;
export const ALPH_CLOCK_MONOTONIC: int64 = 1;
export const ALPH_FUTEX_WAIT_PRIVATE: int64 = 128;
export const ALPH_FUTEX_WAKE_PRIVATE: int64 = 129;
export const ALPH_O_NONBLOCK: int64 = 2048;
export const ALPH_O_CLOEXEC: int64 = 524288;
export const ALPH_F_GETFL: int64 = 3;
export const ALPH_F_SETFL: int64 = 4;
export const ALPH_EPOLL_CTL_ADD: int64 = 1;
export const ALPH_EPOLL_CTL_DEL: int64 = 2;
export const ALPH_EPOLL_CTL_MOD: int64 = 3;
export const ALPH_EPOLLIN: int64 = 1;
export const ALPH_EPOLLOUT: int64 = 4;
export const ALPH_EPOLLERR: int64 = 8;
export const ALPH_EPOLLHUP: int64 = 16;
export const ALPH_EPOLLRDHUP: int64 = 8192;
export const ALPH_EPOLLONESHOT: int64 = 1073741824;
export const ALPH_AF_INET: int64 = 2;
export const ALPH_SOCK_STREAM: int64 = 1;
export const ALPH_SOCK_NONBLOCK: int64 = 2048;
export const ALPH_SOCK_CLOEXEC: int64 = 524288;
export const ALPH_SOL_SOCKET: int64 = 1;
export const ALPH_SO_TIMESTAMPING: int64 = 37;
export const ALPH_SOF_RX_SOFTWARE: int64 = 8;
export const ALPH_SOF_SOFTWARE: int64 = 16;
export const ALPH_SO_REUSEADDR: int64 = 2;
export const ALPH_SO_ERROR: int64 = 4;
export const ALPH_SO_REUSEPORT: int64 = 15;
export const ALPH_IPPROTO_TCP: int64 = 6;
export const ALPH_TCP_NODELAY: int64 = 1;
export const ALPH_EAGAIN: int64 = 11;
export const ALPH_EINPROGRESS: int64 = 115;
export const ALPH_ENOENT: int64 = 2;
export const ALPH_O_RDONLY: int64 = 0;
export const ALPH_O_RDWR: int64 = 2;
export const ALPH_O_WRONLY: int64 = 1;
export const ALPH_O_CREAT: int64 = 64;
export const ALPH_O_TRUNC: int64 = 512;
export const ALPH_X_OK: int64 = 1;
export const ALPH_SIGCHLD: int64 = 17;
export const ALPH_SIGKILL: int64 = 9;
export const ALPH_SIGHUP: int64 = 1;
export const ALPH_SIGINT: int64 = 2;
export const ALPH_SIGTERM: int64 = 15;
export const ALPH_SIG_BLOCK: int64 = 0;
export const ALPH_SIG_SETMASK: int64 = 2;
export const ALPH_IDTYPE_PID: int64 = 1;
export const ALPH_WNOHANG: int64 = 1;
export const ALPH_WEXITED: int64 = 4;
export const ALPH_CLD_EXITED: int64 = 1;
```

the memory page size, for guard pages.

```mettle
export const ALPH_PAGE_SIZE: int64 = 4096;
```

## alph/core/heap

Per-actor heaps and per-scheduler chunk pools (internal;
actors use alph_alloc from alph/core/node).

### `AlphPool`

```mettle
export struct AlphPool {
  lock: int64;
  // per chunk size: a bitmap over the region's slabs that have a chunk to give,
  // or 0 before the first
  bits: int64[3];
  hint: int64[3];      //   no set bit below this word
  empty_head: int64;   // empty slabs not yet purged, oldest first
  empty_tail: int64;
  empties: int64[3];
  next_pool: int64;    // every pool, for alph_pool_purge_all
}
```

chunks of each size, ready for reuse, one pool per scheduler; zeroed memory
is an empty pool. a chunk comes from the lowest-address slab that has one, so
slabs at the top empty out after a peak and the watchdog purges them.

### `AlphHeap`

```mettle
export struct AlphHeap {
  free: int64[11];
  cur: int64;
  end: int64;
  chunks: int64;    // every chunk the heap owns, linked through their headers
  next_size: int64;
  large: int64;
  used: int64;      // bytes in blocks handed out, headers included
  limit: int64;     // 0 for none
}
```

one actor's memory. only that actor allocates from it, so there is no lock;
blocks over 32 KiB are mapped on their own, and on exit the chunks go back to
the pool as a whole.

### `AlphScratch`

```mettle
export struct AlphScratch {
  first: int64;     // the chunk kept across resets
  cur: int64;
  end: int64;
  extra: int64;
}
```

memory valid until the scratch is reset: after every handler call.

### `alph_pool_take`

```mettle
export fn alph_pool_take(pool: AlphPool*, index: int64) -> int64
```

returns a chunk of the given size index, or 0 when memory ran out.

### `alph_pool_give`

```mettle
export fn alph_pool_give(pool: AlphPool*, chunks: int64)
```

gives back chunks linked through their first word, each to the pool its slab
belongs to (an actor that moved returns its chunks here).

### `alph_pool_tick`

```mettle
export fn alph_pool_tick(decay: int64)
```

advances the purge clock one epoch (the watchdog calls it every 100 ms) and
purges every pool. decay: epochs a slab must stay empty, 0 for never.

### `alph_heap_init`

```mettle
export fn alph_heap_init(heap: AlphHeap*, limit: int64)
```

makes heap empty with the given byte limit (0 for none).

### `alph_heap_alloc`

```mettle
export fn alph_heap_alloc(heap: AlphHeap*, pool: AlphPool*, size: int64) -> rawptr
```

allocates size bytes, 16-byte aligned and not zeroed. returns 0 when the
heap's limit would be passed or memory ran out. thread: the heap's owner.

### `alph_heap_size`

```mettle
export fn alph_heap_size(ptr: rawptr) -> int64
```

the usable size of a block from alph_heap_alloc.

### `alph_heap_free`

```mettle
export fn alph_heap_free(heap: AlphHeap*, ptr: rawptr)
```

returns a block to the heap. ptr must come from this heap; 0 is ignored.
thread: the heap's owner.

### `alph_heap_release`

```mettle
export fn alph_heap_release(heap: AlphHeap*, pool: AlphPool*)
```

chunks go back to pool, mapped blocks to the system. the heap is empty
afterwards, with the same limit. thread: any thread that is the only one
touching heap.

### `alph_scratch_alloc`

```mettle
export fn alph_scratch_alloc(s: AlphScratch*, pool: AlphPool*, size: int64) -> rawptr
```

allocates size bytes valid until the next alph_scratch_reset, 16-byte aligned
and not zeroed. returns 0 when memory ran out. thread: the scratch's owner.

### `alph_scratch_reset`

```mettle
export fn alph_scratch_reset(s: AlphScratch*, pool: AlphPool*)
```

frees everything allocated since the last reset, keeping the first chunk.
thread: the scratch's owner.

## alph/core/queue

Intrusive multi-producer, single-consumer queue (vyukov).

### `AlphQueue`

```mettle
export struct AlphQueue {
  head: int64;  // last pushed node; producers swap it
  tail: int64;  // next node to pop; consumer only
  stub: int64;  // a node made of only a next field
}
```

a queue holds the address of its own stub, so it must not move after
alph_queue_init.

### `alph_queue_init`

```mettle
export fn alph_queue_init(q: AlphQueue*)
```

makes q empty. thread: any, before q is used.

### `alph_queue_push`

```mettle
export fn alph_queue_push(q: AlphQueue*, node: rawptr)
```

appends node, whose first field must be `next: int64`. the queue keeps the
node until it is popped; do not push it again before then. thread: any.

### `alph_queue_pop`

```mettle
export fn alph_queue_pop(q: AlphQueue*) -> int64
```

removes and returns the oldest node, or 0 when empty. it also returns 0 while
a push is between its two steps; every pusher wakes the consumer after, so
treating that 0 as empty loses nothing. thread: the one consumer.
