# Using the alph runtime

Every function named here is in the [API reference](api.md). Longer programs are in [examples/](../examples).

## Starting a node

Inside a handler, functions take `ctx`. Outside, they start with `alph_node_` and take the node.

```mettle
var cfg: AlphConfig;
alph_config(&cfg);              // defaults; change fields before starting
if (!alph_node_start(&g_node, &cfg)) { return 1; }
alph_node_spawn(&g_node, 0, &root);
return (int32)alph_node_wait(&g_node);   // the code from alph_halt or a finished shutdown
```

## Actors

An actor has private state, a bounded mailbox and a handler. The handler takes one message, handles it to the end and returns.

```mettle
fn counter(ctx: AlphCtx*, m: AlphMsg*) -> int64 {
  var c: Counter* = (Counter*)ctx->state;
  if (m->tag == TAG_ADD) { c->total = c->total + m->arg; }
  return ALPH_CONTINUE;
}
var pid: int64 = alph_spawn_value<Counter>(ctx, ALPH_LINK, &state, &counter);
```

- Never block in a handler, and never loop without bound. Declare `where cycles < 5000` and the compiler checks it.
- The first message is `ALPH_TAG_INIT`, with `from` the spawner.
- An actor ends when its handler returns `alph_stop(ctx, reason)`, crashes, or receives a fatal exit signal.
- Spawn flags are `ALPH_LINK`, `ALPH_MONITOR` and `ALPH_BOUND`. A bound actor has its own thread and may block, so keep them few. `alph_node_spawn` accepts only `ALPH_BOUND`.

## Messages

A message has a `tag`, the sender in `from`, one word in `arg` and an optional payload. Use tags from `ALPH_TAG_USER` up.

```mettle
alph_send(ctx, to, TAG_ADD, 42);
alph_send_value<Point>(ctx, to, TAG_MOVE, &p);
if (alph_msg_value<Point>(m, &p)) { ... }   // false when the payload is not one Point
```

A send returns `ALPH_SENT`, `ALPH_FULL`, `ALPH_GONE` or `ALPH_NOMEM`, and only `ALPH_SENT` delivered. Messages from one sender arrive in order. A payload is valid until the handler returns.

## Requests

Exactly one of a reply, `ALPH_TAG_DOWN` or `ALPH_TAG_TIMEOUT` arrives for each request, carrying its `ref`. From [examples/request.mettle](../examples/request.mettle):

```mettle
alph_reply(ctx, m, TAG_RESULT, m->arg * m->arg);                 // server
c->asking = alph_request(ctx, c->server, TAG_SQUARE, 12, 1000);  // client
if (m->tag == TAG_RESULT && m->ref == c->asking) { ... }
```

## Links and monitors

- `alph_link(ctx, pid)` is two way. A reason other than `ALPH_NORMAL` ends the other actor, or sends it `ALPH_TAG_EXIT` after `alph_trap_exits(ctx, true)`.
- `alph_monitor(ctx, pid)` returns a ref. When pid exits, `ALPH_TAG_DOWN` arrives with that ref and the reason in `arg`.
- `alph_exit_signal(ctx, pid, reason)` sends an exit signal. `ALPH_KILL` cannot be trapped.

## Timers

`alph_send_after(ctx, ms, to, tag, arg)` sends a message later. `alph_start_timer(ctx, ms, tag, arg)` sends one to this actor and returns a ref for `alph_cancel_timer`. A cancelled timer never arrives.

## Supervisors

From [examples/supervised.mettle](../examples/supervised.mettle):

```mettle
var spec: AlphSupSpec;
alph_sup_init(&spec, ALPH_ONE_FOR_ONE);   // or ALPH_ONE_FOR_ALL, ALPH_REST_FOR_ONE
var child: AlphChildSpec* = alph_sup_add_value<Worker>(&spec, &w, &worker);
child->restart = ALPH_TRANSIENT;          // restart only after a crash
alph_spawn_sup(ctx, &spec);
```

More than `spec.max_restarts` within `spec.period_ms` ends the supervisor with `ALPH_SHUTDOWN`, so its parent handles it. A restarted child gets a different pid and its initial state.

A dynamic supervisor starts children of one handler on request. The answer is `ALPH_TAG_STARTED`, with `arg` the child's pid or 0 when refused.

```mettle
alph_dyn_init(&spec, &conn);    // spec is an AlphDynSpec
var sup: int64 = alph_spawn_dyn(ctx, &spec);
var ref: int64 = alph_dyn_start_value<Conn>(ctx, sup, &c, 1000);
```

A handle cannot go in a child's start state. Wait for `ALPH_TAG_STARTED`, then `alph_io_give` the handle to the child.

## Medics

A medic repairs a crashed actor in place, so it keeps its pid, links, mailbox and state. Based on [examples/medic.mettle](../examples/medic.mettle):

```mettle
fn repair(ctx: AlphCtx*, r: AlphRepair*) -> int64 {
  if (r->message->tag == TAG_SHARE && r->message->arg == 0) {
    return ALPH_HEAL_RESUME;        // drop the bad message, keep going
  }
  return ALPH_HEAL_FAIL;            // let the supervisor deal with it
}
alph_medic_init(&spec, &repair);    // spec is an AlphMedicSpec
alph_attach_medic(ctx, &spec);      // in the worker's INIT
```

The other answers are `ALPH_HEAL_RETRY` (handle the message again) and `ALPH_HEAL_RESET` (back to the state at attach time).

## IO and TCP

An IO handle is an open descriptor owned by one actor, and no call on it blocks. Arm it, and one `ALPH_TAG_IO` message reports readiness in `arg`. Arm again after each message. From [examples/echo.mettle](../examples/echo.mettle):

```mettle
a->listener = alph_tcp_listen(ctx, alph_ip4(127, 0, 0, 1), 0, 16, 0);
alph_io_arm(ctx, a->listener, ALPH_IO_IN);
var h: int64 = alph_tcp_accept(ctx, a->listener);
if (h <= 0) { alph_io_arm(ctx, a->listener, ALPH_IO_IN); }   // none waiting: wait for the next
```

`alph_io_read` and `alph_io_write` return a byte count, `ALPH_IO_AGAIN` or a negative errno. An `AlphOutq` in the state queues what the socket did not take.

- A handle belongs to one actor. A call on another actor's handle returns -9.
- The runtime closes a handle when its owner exits, a crash included.
- `alph_io_give(ctx, h, pid)` moves a handle. The receiver gets `ALPH_TAG_IO_GIVEN` and arms it. On `ALPH_GONE` the giver still owns it.
- Regular files can be owned but not armed. Read them from a bound actor.

## Names and groups

```mettle
alph_register(ctx, "log");                   // false when another live actor holds the name
alph_group_join(ctx, "room:1");
var log: int64 = alph_whereis(ctx, "log");   // 0 when not found
var reached: int64 = alph_group_send(ctx, "room:1", TAG_SAY, 42);
```

Names and memberships end when the actor exits, so a restarted actor registers again in `INIT`. A pid from `alph_whereis` can be stale. A group send skips members with a full mailbox.

## Child processes

From [examples/jobs.mettle](../examples/jobs.mettle):

```mettle
var spec: AlphProcSpec;
memset((rawptr)&spec, 0, (int64)sizeof(AlphProcSpec));
spec.argv = &argv[0];            // "sh", "-c", "echo hello", then 0
spec.flags = ALPH_PROC_OUT;
var proc: int64 = alph_proc_spawn(ctx, &spec);
alph_io_arm(ctx, spec.stdout_h, ALPH_IO_IN);
```

- The end arrives once as `ALPH_TAG_PROC_EXIT`, with `arg` the exit code, or 128 plus the signal.
- Piped streams are IO handles owned by the caller. Read until `alph_io_read` returns 0.
- The child's process group is killed when the owner exits or closes the handle.
- `alph_spawn_port_wait(ctx, ip4, port, interval_ms, tries)` answers once with `ALPH_TAG_PORT_READY`, `arg` 1 when a connection was accepted.

## Worker pools and limiters

A pool runs blocking jobs on bound worker threads. The answer is `ALPH_TAG_DONE` (`arg` is the return value) or `ALPH_TAG_FAILED`.

```mettle
fn shout(input: rawptr, size: int64, out: AlphOut*) -> int64 { ... }
var pool: int64 = alph_spawn_pool(ctx, 4, 1024);   // 4 workers, 1024 queued jobs
var ref: int64 = alph_offload(ctx, pool, (rawptr)"hello", 5, 5000, &shout);
if (m->tag == ALPH_TAG_DONE && m->ref == ref) { var text: rawptr = alph_msg_bytes(m, &n); }
```

A limiter hands out a fixed number of permits. A holder that exits gives its permit back.

```mettle
var limiter: int64 = alph_spawn_limiter(ctx, 2);
j->permit = alph_acquire(ctx, j->limiter);
if (m->tag == ALPH_TAG_GRANTED && m->ref == j->permit) { ... }
alph_release(ctx, j->limiter, j->permit);   // also withdraws a request still waiting
```

## Shutdown and OS signals

`alph_shutdown(ctx, deadline_ms, code)` and `alph_node_shutdown(node, deadline_ms, code)` stop the node in order. Top level actors get an `ALPH_SHUTDOWN` exit signal newest first. An actor that traps exits gets `ALPH_TAG_EXIT` with `from` 0 and should stop. At `deadline_ms` (0 for no limit), everything left is killed.

To take over OS signals, set `cfg.signals` and call `alph_node_start` from `main` before starting other threads. Without `alph_node_signals`, the first signal starts a shutdown with a 5000 ms deadline and a second halts the node.

```mettle
cfg.signals = ((int64)1 << ALPH_SIGINT) | ((int64)1 << ALPH_SIGTERM);
alph_node_signals(&g_node, pid, TAG_SIGNAL);   // optional: pid gets the signal number in arg
```

## Distribution

A local proxy stands for an actor on another node. From [examples/cluster.mettle](../examples/cluster.mettle):

```mettle
import "alph/net/dist";

alph_dist_start(ctx, alph_ip4(0, 0, 0, 0), 4370, COOKIE);   // node B; ALPH_TAG_DIST_READY has the port
alph_dist_connect(ctx, alph_ip4(10, 0, 0, 2), 4370, 2000);  // node A
if (m->tag == ALPH_TAG_DIST_UP) {                           // m->arg is the connection, or 0
  alph_dist_whereis(ctx, m->arg, "counter", 2000);
}
if (m->tag == ALPH_TAG_DIST_FOUND) {                        // m->arg is a proxy, or 0
  b->asking = alph_request(ctx, m->arg, TAG_ADD, 1, 2000);
}
```

- Connect and look up names only after `ALPH_TAG_DIST_READY`. Trap exits in the caller of `alph_dist_start`.
- Send, request, link, monitor and exit signals work through a proxy.
- When a connection is lost, every proxy and the connection pid exit with `ALPH_NOCONNECTION`.
- A node with another cookie cannot connect. Keep the cookie long and random.
- `alph/net/dist` is not in `alph/alph`. Import it and map `cryptex=<path>/cryptex/src` in `mettle.deps` beside alph.

## Rules to keep

1. Handlers return quickly. Blocking work goes to a bound actor or a worker pool.
2. Do not keep `ctx` or a message past the handler call.
3. Use tags from `ALPH_TAG_USER` up.
4. Check what `alph_send` returns where losing a message matters.
5. Put a supervisor above everything that should come back.
6. Memory and handles belong to one actor. Never send a pointer into your heap, and move a handle with `alph_io_give`.
7. An actor that links to something that may exit traps exits.
8. Give every blocking call in a bound actor a timeout, so a shutdown can finish.
9. Build with `-s`, as in `mettle --build -s --release app.mettle`, so alph can catch a failed bounds or divide check.
