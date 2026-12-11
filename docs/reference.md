# alph reference

This page lists the structs, constants and functions of alph, with the comment from the source above each. It is built by `tools/apidoc.sh` from the source files, so do not edit it by hand. [docs/start.md](start.md) shows how to use the layers. A function named `Type_name__ptr` is a method: the line under its signature shows how to call it.

## alph/machine/machine

a machine: the layers in one call, sized for 16 cores, 64 actors a core and 32 other machines.

other machines one machine joins, at most. AlphMachine's arrays by machine are 32, asked 256,
seats 53 (16 cores, the gpu and 4 boards more), far_times 288 and watches 576.

```mettle
export const ALPH_PEERS: Word = 32;
```

### `AlphMachine`

```mettle
export struct AlphMachine {
  cores: AlphCores;
  link: AlphLink;
  names: AlphNames;
  life: AlphLife;
  door: AlphDoor;
  time: AlphTime;
  places: AlphPlaces;
  // the place that sends work to the first other machine, and to each in the order they were added.
  far_place: AlphPid;
  far_places: AlphPid[32];
  peer_count: Word;
  found: AlphFound[32];
  found_count: Word;
  steward: AlphPid;
  told: AlphPid;     // the program's actor told of machines up and down
  served: Word;
  shared: Word[8];
  // by other machine and kind: the ref of the question to its door.
  asked: Word[256];
  asked_round: Word[256];  // the sweep the question out was asked in
  watched: AlphPid[256];  // by other machine and kind: the worker watched, 0 for none
  watch_refs: Word[256];  // the ref of the watch on each worker in watched
  sweeps: Word;
  serving: AlphServing[8];
  taken: AlphTaken[32];
  done: AlphOnce[8];
  done_rows: AlphOnceRow[320];  // 40 askers a kind: the other machines and their boards
  // the line to the first board on this machine's own lines, and to the second, third and fourth.
  tether: AlphTether;
  more: AlphTether[3];
  lines: Word;
  boards: AlphOnLine[4];
  board_count: Word;
  round_at: Word;
  // the word to ask them could not be sent: send it with the next message.
  round_owed: Word;
  round_on: Word;
  // refs for questions to boards: small, to fit the 32 bits a line carries.
  board_refs: Word;
  core: AlphCore[16];
  actors: AlphActor[1024];
  mail: AlphMsg[16384];
  peers: AlphPeer[32];
  parcels: AlphParcel[128];
  name_slots: AlphName[32];
  watches: AlphWatch[576];  // two for each other machine and kind, and 64 for the program
  keeps: AlphKeep[32];
  timers: AlphTimer[128];   // 64 kept for the machine's places and clocks, 64 for the program
  seats: AlphPlace[53];
  gives: Word[8];
  records: AlphRecord[16];  // by core: the last messages it ran (record)
  recorded: Word;
  heaps: AlphHeaps;         // memory for each actor (memory)
  heap: AlphHeap[1024];
  longs: AlphLong[16];
  // the batch of the last work (work): its counts are the program's to read.
  worked: AlphBatch;
  work_actor: AlphPid;
  work_kind: Word;
  work_total: Word;
  work_fill: fn(AlphBatch*, AlphJob*, Word) -> void;
  work_took: fn(AlphBatch*, AlphJob*, Word) -> void;
  work_ctx: rawptr;
  run: Word;            // pieces in one job
  run_first: Word;      // the next piece to hand out
  run_total: Word;
  run_least: Word;      // the least ns one piece took alone here
  run_least_far: Word;  // the same on another machine, the way there and back included
  run_undone: Word;
  run_took: fn(Word, Word, rawptr) -> void;  // the program's function for each answer
  run_ctx: rawptr;
  run_outs: Word*;      // pieces_into's answers by piece, 0 with run_took
  // pieces with bytes: every piece's bytes one after another, 0 for none, and how many a piece has.
  run_bytes: uint8*;
  run_each: Word;
  rows_actor: AlphPid;
  rows_on: Word;
  rows_out: Word;
  rows_free: Word;
  rows_nudged: Word;
  // by slot: the first piece of the job it carries, how many pieces, and which
  // half of the gpu's answers it has, plus one.
  rows_from: Word[128];
  rows_len: Word[128];
  rows_half: Word[128];
  // by slot: the long buffer that holds a big far job's answers and the other
  // machine it was for plus one, 0 for none.
  rows_long: AlphLong*[128];
  rows_peer: Word[128];
  // by other machine: how many pieces its big jobs hold, how many of them are
  // out, and 1 once one was not done there, after which they stay that size.
  far_run: Word[32];
  far_big: Word[32];
  far_stop: Word[32];
  rows_again: Word;
  rows_again_from: Word[130];
  rows_again_len: Word[130];
  rows_by: Word[3];       // pieces done by ALPH_CPU, ALPH_GPU, ALPH_FAR
  // by kind: the program's memory for the gpu's answers (piece_gpu), and how many fit there.
  gpu_outs: Word*[8];
  gpu_room: Word[8];
  gpu_used: Word[2];
  gpu_run: Word;
  // what each job of several pieces gives back: 4096 bytes a slot.
  outs: uint8[589824];
  timekeeper: AlphPid;
  // what is added to this machine's own clock to give that time, in ns.
  time_off: Word;
  // the time when the offset last moved, and that clock reading. odd seq while they move.
  time_floor: Word;
  time_floor_at: Word;
  time_seq: int32;
  // the way there and back of the asking it came from, in ns: -1 before any.
  time_trip: Word;
  // the ref of the asking that is out, 0 for none, and when it went, by this machine's own clock.
  time_asked: Word;
  time_sent: Word;
  time_rounds: Word;
  time_skew: Word;        // for tests: added to this machine's own clock
  slots: AlphBatchSlot[512];
  slots_used: Word;
  // each other machine's and board's own times, eight kinds each.
  far_times: AlphTimes[288];
  kinds: AlphKind[8];
}
```

one machine of a cluster: its cores, places, link, door and the work it shares.

### `AlphMachine_init__ptr`

```mettle
export fn AlphMachine_init__ptr(m: AlphMachine*, cores: Word, first: Word, gpu: bool)
```

Call it as `m->init(cores, first, gpu)`, or `m.init(cores, first, gpu)` on a value.

sets the machine up with cores cores (1 to 16), its places starting at first. with gpu the last
core is the gpu's place, which works for the cores once no gpu way works. call it first.

### `AlphMachine_peer__ptr`

```mettle
export fn AlphMachine_peer__ptr(
  m: AlphMachine*,
  first: Word,
  count: Word,
  ip: uint32,
  port: int64
) -> Word
```

Call it as `m->peer(first, count, ip, port)`, or `m.peer(first, count, ip, port)` on a value.

another machine: where its places start, how many it has and where it listens. work for it
goes through a place of its own here. returns ALPH_FULL after ALPH_PEERS.

### `AlphMachine_board__ptr`

```mettle
export fn AlphMachine_board__ptr(m: AlphMachine*, first: Word, count: Word) -> Word
```

Call it as `m->board(first, count)`, or `m.board(first, count)` on a value.

a board on this machine's serial line opened last (alph_line_open). call it before start and
run, up to four times. returns ALPH_FULL when there is no room.

### `AlphMachine_line__ptr`

```mettle
export fn AlphMachine_line__ptr(m: AlphMachine*, n: Word) -> AlphTether*
```

Call it as `m->line(n)`, or `m.line(n)` on a value.

the line to the n-th board added with board, counted from 0. 0 when n is not 0 to 3.

### `AlphMachine_beyond__ptr`

```mettle
export fn AlphMachine_beyond__ptr(m: AlphMachine*, peer: Word, first: Word, count: Word) -> Word
```

Call it as `m->beyond(peer, first, count)`, or `m.beyond(peer, first, count)` on a value.

a board on another machine's serial line: peer is that machine's first place and must be a
peer already. returns ALPH_GONE when it is not, ALPH_FULL when there is no room.

### `AlphMachine_kind__ptr`

```mettle
export fn AlphMachine_kind__ptr(
  m: AlphMachine*,
  kind: Word,
  cpu: fn(AlphJob*) -> Word,
  gpu: fn(AlphJob*) -> Word
)
```

Call it as `m->kind(kind, cpu, gpu)`, or `m.kind(kind, cpu, gpu)` on a value.

says how a kind of job (0 to 7) is done on a core and on the gpu, 0 for a way it does not have.

### `AlphMachine_share__ptr`

```mettle
export fn AlphMachine_share__ptr(m: AlphMachine*, kind: Word) -> Word
```

Call it as `m->share(kind)`, or `m.share(kind)` on a value.

shares a kind with the other machines. call it after kind, on every machine that takes part.
returns ALPH_FULL when core 0 has no room for an actor, ALPH_GONE for a kind not 0 to 7.

### `AlphMachine_longs__ptr`

```mettle
export fn AlphMachine_longs__ptr(m: AlphMachine*, memory: uint8*, each: Word, count: Word)
```

Call it as `m->longs(memory, each, count)`, or `m.longs(memory, each, count)` on a value.

count long buffers (up to 16) of each bytes in memory, for jobs too big for a parcel. a job's
bytes, or its answer and 8 more, must fit one. call it on every machine, before start.

### `AlphMachine_gives__ptr`

```mettle
export fn AlphMachine_gives__ptr(m: AlphMachine*, kind: Word, bytes: Word)
```

Call it as `m->gives(kind, bytes)`, or `m.gives(kind, bytes)` on a value.

a job of this kind (0 to 7) gives back up to bytes. needed only past ALPH_BACK_BYTES, when a
job taken for another machine gets a long buffer. call it on every machine.

### `AlphMachine_batch__ptr`

```mettle
export fn AlphMachine_batch__ptr(m: AlphMachine*, b: AlphBatch*)
```

Call it as `m->batch(b)`, or `m.batch(b)` on a value.

ties a batch to this machine in place of its own init: two pieces out per core at work, each
board's hold and sixteen answers. call it after the last peer and board.

### `AlphMachine_once__ptr`

```mettle
export fn AlphMachine_once__ptr(m: AlphMachine*, kind: Word)
```

Call it as `m->once(kind)`, or `m.once(kind)` on a value.

a job of this kind (0 to 7) is never done twice (see AlphPlaces_once). call it after kind, on
every machine. a piece whose worker was lost comes back with the status ALPH_LOST.

### `AlphMachine_tell__ptr`

```mettle
export fn AlphMachine_tell__ptr(m: AlphMachine*, pid: AlphPid)
```

Call it as `m->tell(pid)`, or `m.tell(pid)` on a value.

the program's actor that is told ALPH_UP and ALPH_DOWN as other machines come and go.

### `AlphMachine_find__ptr`

```mettle
export fn AlphMachine_find__ptr(m: AlphMachine*, port: int64, ip: uint32) -> Word
```

Call it as `m->find(port, ip)`, or `m.find(port, ip)` on a value.

finds the other machines with no peer calls: each says where it is once a second to ip on
port. call it before start. returns ALPH_GONE when the port cannot be had.

### `AlphMachine_start__ptr`

```mettle
export fn AlphMachine_start__ptr(m: AlphMachine*, port: int64) -> Word
```

Call it as `m->start(port)`, or `m.start(port)` on a value.

listens on a port and joins the other machines. returns ALPH_GONE when
the port cannot be had. a machine with no peers need not call it.

### `AlphMachine_memory__ptr`

```mettle
export fn AlphMachine_memory__ptr(
  m: AlphMachine*,
  memory: uint8*,
  bytes: Word,
  page: Word
) -> Word
```

Call it as `m->memory(memory, bytes, page)`, or `m.memory(memory, bytes, page)` on a value.

gives each actor of every core pages of memory, page bytes each, for m->heaps.alloc in its
handler. call it after init, before run. returns the pages.

### `AlphMachine_record__ptr`

```mettle
export fn AlphMachine_record__ptr(m: AlphMachine*, memory: uint8*, bytes: Word) -> Word
```

Call it as `m->record(memory, bytes)`, or `m.record(memory, bytes)` on a value.

keeps a record of the last messages every core ran, in memory or a file (alph_record_file).
call it after init, before run. returns the messages kept per core, 0 for too little memory.

### `AlphMachine_now__ptr`

```mettle
export fn AlphMachine_now__ptr(m: AlphMachine*) -> Word
```

Call it as `m->now()`, or `m.now()` on a value.

the time the machines agree on, in ns, within half the way to the lowest machine reached. once
agreed it never goes back: it runs at half speed through a correction back.

### `AlphMachine_board_now__ptr`

```mettle
export fn AlphMachine_board_now__ptr(m: AlphMachine*, first: Word, ticks: Word) -> Word
```

Call it as `m->board_now(first, ticks)`, or `m.board_now(first, ticks)` on a value.

the machines' time at which board first on this machine's line read ticks on its clock, to a
millisecond or two. returns -1 while the board's clock has not been heard.

### `AlphMachine_apart__ptr`

```mettle
export fn AlphMachine_apart__ptr(m: AlphMachine*) -> Word
```

Call it as `m->apart()`, or `m.apart()` on a value.

how far now may be from the followed machine's time, in ns: half the way there and back. 0 on
the machine the others follow, -1 before it has heard from it.

### `AlphMachine_work__ptr`

```mettle
export fn AlphMachine_work__ptr(
  m: AlphMachine*,
  kind: Word,
  total: Word,
  fill: fn(AlphBatch*, AlphJob*, Word) -> void,
  took: fn(AlphBatch*, AlphJob*, Word) -> void,
  ctx: rawptr
) -> Word
```

Call it as `m->work(kind, total, fill, took, ctx)`, or `m.work(kind, total, fill, took, ctx)` on a value.

does total pieces of a kind and returns when all are answered. fill and took are a batch's,
fill may be 0. call it from the main thread after kind, peers and start. returns pieces undone.

### `AlphMachine_piece__ptr`

```mettle
export fn AlphMachine_piece__ptr(m: AlphMachine*, kind: Word, run: fn(Word) -> Word)
```

Call it as `m->piece(kind, run)`, or `m.piece(kind, run)` on a value.

one piece of a kind (0 to 7) is a function from a number to a number, so any core of any machine
or a board (AlphBoard_share) can run it. call it on every machine, then share.

### `AlphMachine_piece_of__ptr`

```mettle
export fn AlphMachine_piece_of__ptr(
  m: AlphMachine*,
  kind: Word,
  run: fn(Word, uint8*, Word) -> Word
)
```

Call it as `m->piece_of(kind, run)`, or `m.piece_of(kind, run)` on a value.

as piece, for pieces with bytes of their own: run gets the piece's number, its bytes and how
many, and must read nothing else. call it on every machine, then share.

### `AlphMachine_piece_rows__ptr`

```mettle
export fn AlphMachine_piece_rows__ptr(
  m: AlphMachine*,
  kind: Word,
  rows: fn(Word, uint8*, Word, Word, Word*) -> Word
)
```

Call it as `m->piece_rows(kind, rows)`, or `m.piece_rows(kind, rows)` on a value.

rows(first, bytes, each, count, outs) does count pieces of a kind on a core in one call, as
piece_gpu's run does, so the piece can be inlined. @alph_piece writes it. call it after piece.

### `AlphMachine_piece_gpu__ptr`

```mettle
export fn AlphMachine_piece_gpu__ptr(
  m: AlphMachine*,
  kind: Word,
  run: fn(Word, uint8*, Word, Word, Word*) -> Word,
  outs: Word*,
  room: Word
)
```

Call it as `m->piece_gpu(kind, run, outs, room)`, or `m.piece_gpu(kind, run, outs, room)` on a value.

run(first, bytes, each, count, outs) does count pieces on the gpu's core, answers in outs, and
returns non-zero with no gpu. outs has room for room answers, two jobs. call it after piece.

### `AlphMachine_rule__ptr`

```mettle
export fn AlphMachine_rule__ptr(m: AlphMachine*, kind: Word, gpu_from: Word)
```

Call it as `m->rule(kind, gpu_from)`, or `m.rule(kind, gpu_from)` on a value.

as places' rule, each pieces call as big as its count: all of one call's pieces go one way, to
the gpu from gpu_from pieces while its way works. call it after piece_gpu.

### `AlphMachine_pieces__ptr`

```mettle
export fn AlphMachine_pieces__ptr(
  m: AlphMachine*,
  kind: Word,
  total: Word,
  took: fn(Word, Word, rawptr) -> void,
  ctx: rawptr
) -> Word
```

Call it as `m->pieces(kind, total, took, ctx)`, or `m.pieces(kind, total, took, ctx)` on a value.

does pieces 0 up to total of a kind set up with piece. took gets each piece's number, answer
and ctx. runs grow for a gpu and other machines. returns pieces not done, m->rows_by by way.

### `AlphMachine_pieces_into__ptr`

```mettle
export fn AlphMachine_pieces_into__ptr(
  m: AlphMachine*,
  kind: Word,
  total: Word,
  outs: Word*
) -> Word
```

Call it as `m->pieces_into(kind, total, outs)`, or `m.pieces_into(kind, total, outs)` on a value.

as pieces, with each answer put in outs[piece], which must hold total. a run is as long as its
time asks, where pieces stops at 512. the entries of undone pieces may hold anything.

### `AlphMachine_pieces_of__ptr`

```mettle
export fn AlphMachine_pieces_of__ptr(
  m: AlphMachine*,
  kind: Word,
  total: Word,
  bytes: uint8*,
  each: Word,
  took: fn(Word, Word, rawptr) -> void,
  ctx: rawptr
) -> Word
```

Call it as `m->pieces_of(kind, total, bytes, each, took, ctx)`, or `m.pieces_of(kind, total, bytes, each, took, ctx)` on a value.

as pieces, for piece_of: bytes holds every piece's bytes, each a piece, and must stay until this
returns. pieces bigger than a parcel need long buffers to leave this machine.

### `AlphMachine_pieces_of_into__ptr`

```mettle
export fn AlphMachine_pieces_of_into__ptr(
  m: AlphMachine*,
  kind: Word,
  total: Word,
  bytes: uint8*,
  each: Word,
  outs: Word*
) -> Word
```

Call it as `m->pieces_of_into(kind, total, bytes, each, outs)`, or `m.pieces_of_into(kind, total, bytes, each, outs)` on a value.

as pieces_of, with each answer put in outs[piece], which must hold total.

### `AlphMachine_run__ptr`

```mettle
export fn AlphMachine_run__ptr(m: AlphMachine*)
```

Call it as `m->run()`, or `m.run()` on a value.

runs the cores until stop, the first on this thread.

### `AlphMachine_stop__ptr`

```mettle
export fn AlphMachine_stop__ptr(m: AlphMachine*)
```

Call it as `m->stop()`, or `m.stop()` on a value.

stops the cores, so run returns. any actor or thread may call it.

### `AlphMachine_shut__ptr`

```mettle
export fn AlphMachine_shut__ptr(m: AlphMachine*)
```

Call it as `m->shut()`, or `m.shut()` on a value.

ends the timers and leaves the other machines. call it after run has returned.

## alph/batch/batch

a batch: one kind of work in pieces for the places, owned by an actor that passes it its mail.

### `AlphBatchSlot`

```mettle
export struct AlphBatchSlot {
  job: AlphJob;
  piece: Word;
  free: Word;   // a list of slots not in use
  again: Word;  // a list of pieces to hand out again
}
```

room for one piece that is out: its job and three words of the batch's lists.

### `AlphBatch`

```mettle
export struct AlphBatch {
  places: AlphPlaces*;
  kind: Word;
  total: Word;
  next: Word;
  back: Word;
  // gone: pieces no place could run. lost: at most once pieces whose worker was lost (done or not,
  // no one can say). crashed: pieces whose way crashed, given to took and not handed out again
  gone: Word;
  lost: Word;
  crashed: Word;
  out: Word;
  by_way: Word[3];   // how many each way did: ALPH_CPU, ALPH_GPU, ALPH_FAR
  fill: fn(AlphBatch*, AlphJob*, Word) -> void;
  each: fn(AlphBatch*, AlphJob*, Word) -> void;
  ctx: rawptr;
  nudged: Word;
  begun: Word;
  again_count: Word;
  free_count: Word;
  slots: AlphBatchSlot*;  // its own, or the room the program gave (wide)
  room: Word;
  own: AlphBatchSlot[16];
}
```

one batch, and the sixteen slots its pieces go out in.

### `AlphBatch_init__ptr`

```mettle
export fn AlphBatch_init__ptr(b: AlphBatch*, places: AlphPlaces*)
```

Call it as `b->init(places)`, or `b.init(places)` on a value.

ties a batch to the places its pieces will go to. call it once, before begin.

### `AlphBatch_wide__ptr`

```mettle
export fn AlphBatch_wide__ptr(b: AlphBatch*, slots: AlphBatchSlot*, count: Word)
```

Call it as `b->wide(slots, count)`, or `b.wide(slots, count)` on a value.

gives a batch room for `count` pieces out at once, in place of its own
sixteen. call it after init, while no batch is running.

### `AlphBatch_begin__ptr`

```mettle
export fn AlphBatch_begin__ptr(
  b: AlphBatch*,
  a: AlphActor*,
  kind: Word,
  total: Word,
  fill: fn(AlphBatch*, AlphJob*, Word) -> void,
  took: fn(AlphBatch*, AlphJob*, Word) -> void,
  ctx: rawptr
) -> Word
```

Call it as `b->begin(a, kind, total, fill, took, ctx)`, or `b.begin(a, kind, total, fill, took, ctx)` on a value.

hands out total pieces of a kind, answered to a. returns ALPH_FULL while a batch has pieces out.
fill may be 0. took gets ALPH_OK, ALPH_GONE, ALPH_LOST or ALPH_CRASHED in each job's status.

### `AlphBatch_took__ptr`

```mettle
export fn AlphBatch_took__ptr(b: AlphBatch*, a: AlphActor*, m: AlphMsg*) -> bool
```

Call it as `b->took(a, m)`, or `b.took(a, m)` on a value.

gives the batch every message its actor gets. returns true when it was the
batch's: an answer, passed to took, or its own word to itself.

### `AlphBatch_over__ptr`

```mettle
export fn AlphBatch_over__ptr(b: AlphBatch*) -> bool
```

Call it as `b->over()`, or `b.over()` on a value.

whether every piece of a begun batch has been answered. a batch of no pieces is over at once.

## alph/gpu/gpu

one function for the cores and the gpu: @alph_piece writes a piece's gpu way.

answers a generated gpu way has room for: the machine runs up to half of them at once

```mettle
export const ALPH_GPU_ROOM: Word = 65536;
```

### `alph_gpu_room`

```mettle
export fn alph_gpu_room(at: int64*, room: Word*, bytes: Word) -> bool
```

true once the gpu is ready and *at holds bytes of its memory, *room being what it holds. call
it only from the gpu place's core.

### `alph_piece`

```mettle
@generate export fn alph_piece(f: FunctionInfo) -> Generated
```

writes f as a gpu kernel and a run for the cores, f__on(m, kind) for both, f__on_exact for the
cores alone if f holds a float, f__all(m, kind, items, count, outs) for fn(n, x: T*). f is pure.

## alph/board/board

a board: a node, its line to the machine at the other end, and an actor for each kind of work.

### `AlphBoard`

```mettle
export struct AlphBoard {
  node: AlphNode;
  tether: AlphTether;
  served: Word;
  // counts each ask to this board's door. a sharing machine asks twice a second, so a count
  // unchanged for a second or two means the machine is gone or the line is cut: the board stops.
  heard: Word;
  workers: AlphPid[8];  // by kind: the actor that does it, 0 for none
  // by kind: the actor down the line that does it, 0 while not known
  helpers: AlphPid[8];
  door: AlphPid;
  // the board's own clock, 0 for none: its door says what it reads, so the machine at the other
  // end can turn the board's stamps into shared time (AlphMachine_board_now).
  clock: fn() -> Word;
  kinds: AlphBoardKind[8];
  actors: AlphActor[12];
  mail: AlphMsg[96];
}
```

a board: its node, its line, what it shares, and the memory they work in.

### `AlphBoard_init__ptr`

```mettle
export fn AlphBoard_init__ptr(b: AlphBoard*, place: Word, first: Word, count: Word)
```

Call it as `b->init(place, first, count)`, or `b.init(place, first, count)` on a value.

sets the board up as place `place`, tied by the port's line to a machine whose places are first,
first + 1, ... call it before anything else. the program's own actors are spawned on b->node.

### `AlphBoard_share__ptr`

```mettle
export fn AlphBoard_share__ptr(b: AlphBoard*, kind: Word, run: fn(Word) -> Word) -> Word
```

Call it as `b->share(kind, run)`, or `b.share(kind, run)` on a value.

does a kind of work (0 to 7): run maps a job's in to its out. a machine takes the board for lost
after two silent seconds. returns ALPH_FULL (no actor left) or ALPH_GONE (bad or shared kind).

### `AlphBoard_ask__ptr`

```mettle
export fn AlphBoard_ask__ptr(b: AlphBoard*, a: AlphActor*, kind: Word, in: Word) -> Word
```

Call it as `b->ask(a, kind, in)`, or `b.ask(a, kind, in)` on a value.

asks the other machine for a job of a shared kind. ALPH_WORKED or ALPH_REFUSED answers `a` with
the out in arg and the ref returned. ALPH_FULL: ask again later. ALPH_GONE: no kind or worker.

### `AlphBoard_run__ptr`

```mettle
export fn AlphBoard_run__ptr(b: AlphBoard*)
```

Call it as `b->run()`, or `b.run()` on a value.

runs the board until stop.

### `AlphBoard_stop__ptr`

```mettle
export fn AlphBoard_stop__ptr(b: AlphBoard*)
```

Call it as `b->stop()`, or `b.stop()` on a value.

stops the board, so run returns.

## alph/board/once

work a board does at most once, apart from alph/board/board so a board without it pays nothing.

### `AlphBoardOnce`

```mettle
export struct AlphBoardOnce {
  board: AlphBoard*;
  run: fn(Word) -> Word;
  memory: AlphOnce;
  rows: AlphOnceRow[8];  // eight machines that ask at once
}
```

one kind done at most once. a job sent again is answered from memory (alph/place/once), and one
from an asker the board does not know is refused as lost.

### `AlphBoard_share_once__ptr`

```mettle
export fn AlphBoard_share_once__ptr(
  b: AlphBoard*,
  kind: Word,
  run: fn(Word) -> Word,
  once: AlphBoardOnce*
) -> Word
```

Call it as `b->share_once(kind, run, once)`, or `b.share_once(kind, run, once)` on a value.

as AlphBoard_share, with each job done at most once: `once` is its memory. the machines must ask
for the kind the same way (AlphMachine_once). returns what AlphBoard_share returns.

## alph/board/asks

a board asks the other machine for work done at most once: the asker's side of alph/place/once.

### `AlphBoardAsks`

```mettle
export struct AlphBoardAsks {
  board: AlphBoard*;
  kind: Word;
  // 0 the worker must be said hello to, 1 hello sent, 2 it answered
  known: Word;
  run: Word;
  hello: Word;
  last: Word;
  ref: Word[4];     // jobs out: the ref of each, 0 for none
  in: Word[4];
  resent: Word[4];
  told: Word;       // what took last had to tell: how many jobs ended
  told_ref: Word[4];
  told_status: Word[4];
  told_out: Word[4];
}
```

one kind asked for at most once of the other end's AlphBoard_share_once or AlphMachine_once.
the actor gives took every message it gets and calls tick a few times a second.

### `AlphBoardAsks_init__ptr`

```mettle
export fn AlphBoardAsks_init__ptr(s: AlphBoardAsks*, b: AlphBoard*, kind: Word)
```

Call it as `s->init(b, kind)`, or `s.init(b, kind)` on a value.

sets up one kind (0 to 7) to ask of the machine at the other end of b's line.

### `AlphBoardAsks_ask__ptr`

```mettle
export fn AlphBoardAsks_ask__ptr(s: AlphBoardAsks*, a: AlphActor*, in: Word) -> Word
```

Call it as `s->ask(a, in)`, or `s.ask(a, in)` on a value.

asks for one job with `in`, always from the same actor. returns the job's ref, which took ends,
or ALPH_FULL while the worker is unknown or four jobs are out: ask again after the next tick.

### `AlphBoardAsks_took__ptr`

```mettle
export fn AlphBoardAsks_took__ptr(s: AlphBoardAsks*, a: AlphActor*, m: AlphMsg*) -> Word
```

Call it as `s->took(a, m)`, or `s.took(a, m)` on a value.

returns how many jobs the message ended, 0 for most. s->told_ref, told_status and told_out say
which. status is ALPH_OK with out, ALPH_FULL or ALPH_GONE (never taken), or ALPH_LOST.

### `AlphBoardAsks_tick__ptr`

```mettle
export fn AlphBoardAsks_tick__ptr(s: AlphBoardAsks*, a: AlphActor*)
```

Call it as `s->tick(a)`, or `s.tick(a)` on a value.

call it a few times a second, no more often than four job times: it resends every job with the
same ref, which the worker answers from memory if done, and repeats an unanswered hello.

### `AlphBoardAsks_lost__ptr`

```mettle
export fn AlphBoardAsks_lost__ptr(s: AlphBoardAsks*) -> Word
```

Call it as `s->lost()`, or `s.lost()` on a value.

the program's word that the worker is gone: every job out ends as ALPH_LOST, told as took tells,
and the next ask says hello again. returns how many jobs that was.

## alph/board/irq

interrupts as messages to a source's actor, the source in arg and the count so far in ref.

### `AlphIrq`

```mettle
export struct AlphIrq {
  source: Word;
  to: AlphPid;
  tag: Word;
  count: Word;
  quiet: fn(Word) -> void;
}
```

one source: who is told, and how.

### `alph_irqs`

```mettle
export fn alph_irqs(node: AlphNode*, irqs: AlphIrq*, room: Word)
```

gives the interrupts their node and the memory for `room` sources. call it
once, before the first on.

### `alph_irq`

```mettle
export fn alph_irq(source: Word, to: AlphPid, tag: Word, quiet: fn(Word) -> void) -> Word
```

each interrupt from `source` sends `to` a message with this tag. quiet, if not 0, runs in the
interrupt first. a full mailbox loses the message but ref counts it. ALPH_FULL: no source free.

## alph/actor/actor

alph's core: actors, messages and the loop that runs them.

what a send returns: sent, the mailbox is full, or there is no such actor.

```mettle
export const ALPH_OK: Word = 0;
export const ALPH_FULL: Word = -1;
export const ALPH_GONE: Word = -2;
```

a handler returns ALPH_END when its actor is finished. ALPH_CRASHED is the reason when a handler
crashes. ALPH_LOST is the reason when a machine was lost, and a job's status when it is unknown.

```mettle
export const ALPH_END: Word = 1;
export const ALPH_CRASHED: Word = -9;
export const ALPH_LOST: Word = -8;
```

the reason a supervisor gives an actor it ends from outside (AlphNode_end).

```mettle
export const ALPH_STOPPED: Word = -12;
```

the reason when a handler ran past its time and a send of its own ended its turn (cores.limit).

```mettle
export const ALPH_STUCK: Word = -15;
```

the tag of the message cores.limit's actor gets: arg is the pid whose handler is past its time.

```mettle
export const ALPH_OVERDUE: Word = -16;
```

to a sender that asked with AlphActor_room: the actor in arg has room again, or has ended.

```mettle
export const ALPH_ROOMY: Word = -40;
```

### `AlphMsg`

```mettle
export struct AlphMsg {
  tag: Word;
  from: AlphPid;
  arg: Word;
  ref: Word;
}
```

a message is four words.

### `alph_msg_copy`

```mettle
@inline export fn alph_msg_copy(to: AlphMsg*, from: AlphMsg*)
```

a copy of a whole message, word by word: a struct copy goes through the stack first.

### `alph_pid_slot`

```mettle
@inline export fn alph_pid_slot(pid: AlphPid) -> Word
```

the slot a pid names in its node.

### `alph_pid_place`

```mettle
@inline export fn alph_pid_place(pid: AlphPid) -> Word
```

the place of the node a pid's actor lives on.

### `alph_pid_gen`

```mettle
@inline export fn alph_pid_gen(pid: AlphPid) -> Word
```

how many times a pid's slot was used before it.

### `alph_pid_of`

```mettle
@inline export fn alph_pid_of(place: Word, gen: Word, slot: Word) -> AlphPid
```

the pid made of a place, a generation and a slot.

### `AlphActor`

```mettle
export struct AlphActor {
  pid: AlphPid;  // this slot's pid, the next one's once the actor is gone
  node: AlphNode*;
  handle: fn(AlphActor*, AlphMsg*) -> Word;
  state: rawptr;
  head: int16;   // where the oldest message of its mailbox is
  count: int16;  // its messages, first counted
  alive: int8;
  queued: int8;
  urgent: int8;  // 1: it waits before every actor that is not urgent
  held: int8;    // 1: first is its oldest message. read only while count is above 0
  next: AlphActor*;
  // the message sent to it while it had none waits here, so its mailbox is not touched for it
  first: AlphMsg;
  mail: AlphMsg*;
  doom: Word;  // not 0: the reason it ends with at its next turn (AlphNode_end)
}
```

an actor: a state, a handler and a mailbox.

the most messages a mailbox takes: its head and count are 16 bits, and their sum must fit too.

```mettle
export const ALPH_ROOM_MOST: Word = 16383;
```

### `AlphClear`

```mettle
export struct AlphClear {
  clear: fn(AlphNode*, AlphActor*, Word, rawptr) -> void;
  of: rawptr;
}
```

a layer's hook for an actor that fails or ends: clear runs on the actor's thread with the node,
the actor, the reason and of, before on_end's hook decides whether the actor goes on.

### `AlphIdle`

```mettle
export struct AlphIdle {
  to: AlphPid;
  tag: Word;
}
```

an actor told tag once its node has nothing else to run (AlphActor_when_idle).

### `AlphRoom`

```mettle
export struct AlphRoom {
  to: AlphPid;
  waiter: AlphPid;  // its pid, 0 while the entry is free
}
```

a sender waiting for room in the mailbox of the actor to (AlphNode_rooms).

### `AlphLaneTurn`

```mettle
export struct AlphLaneTurn {
  queued: AlphActor*;  // the actor whose turn waits to run one, or 0
  runs: Word;  // 1 while that turn runs
  lane: rawptr;
  first: AlphMsg*;
  count: Word;
  stride: Word;  // bytes from one letter's message to the next
  ran: fn(AlphNode*, rawptr, Word) -> void;  // gives the lane back the room of the letters run
}
```

a turn of letters a lane holds for one actor that waits for no turn, which reads them in place.
src/cores keeps one for each core with lanes.

### `AlphNode`

```mettle
export struct AlphNode {
  gate: AlphGate;
  // set once, read by every sender: kept apart from what the node writes as it runs
  actors: AlphActor*;
  slots: Word;
  room: Word;
  place: Word;
  far: fn(AlphNode*, AlphPid, AlphMsg*) -> Word;
  near: fn(AlphNode*, AlphPid, AlphMsg*) -> Word;  // far for send_last, or 0
  world: rawptr;
  frees: Word;  // 1 once a free actor was spawned here
  ended: fn(AlphNode*, AlphActor*, Word) -> Word;
  life: rawptr;
  clears: AlphClear[2];
  heaps: rawptr;  // the heaps of its slots, when src/heap gave them
  // entries for senders waiting for room here, and far_room for actors on other places
  rooms: AlphRoom*;
  room_count: Word;
  idles: AlphIdle*;
  idle_room: Word;
  idle_count: Word;
  far_room: fn(AlphNode*, AlphPid, AlphPid) -> Word;
  // set by src/link: while *held is not 0, mail for other machines waits for this node to send it.
  held: int32*;
  seen: fn(AlphNode*, AlphActor*, AlphMsg*) -> void;
  seer: rawptr;
  free: AlphActor*;       // the next slot used: the one freed last, unless it rests
  free_last: AlphActor*;
  first: AlphActor*;
  last: AlphActor*;
  // the last urgent actor waiting: the urgent ones wait from first to it, before the rest
  urgent_last: AlphActor*;
  live: Word;
  waiting: Word;  // entries of rooms in use
  stopped: Word;
  away: Word;  // 1 while its thread runs a free actor of another node
  owes: AlphNode*;  // put_near gave a free actor of it mail: this node's thread runs one next
  refs: Word;
  guard: AlphGuard;
  running: AlphActor*;
  // the turn that runs, kept here for the run to go on from after a crash
  batch: AlphMsg[ALPH_DRAIN];
  take: Word;
  done: Word;  // the message of batch that runs, or in a lane's turn where its letter is
  ran: Word;
  turn: AlphLaneTurn*;  // set by src/cores where lanes bring mail, else 0
  // set by a watcher to ran + done + 1 as it found them twice: the message that runs is past its
  // time, and a send its handler makes ends the turn. any other value names no message that runs
  overdue: Word;
  // the actor run next on one message, or 0 (ALPH_DIRECT). a send writes the message at
  // next_free, and the turn that reads it points next_free at the other, for its own sends
  next_up: AlphActor*;
  next_free: AlphMsg*;
  next_msg: AlphMsg[2];
}
```

a node: the actors of one place.

### `AlphNode_init__ptr`

```mettle
export fn AlphNode_init__ptr(
  n: AlphNode*,
  actors: AlphActor*,
  slots: Word,
  mail: AlphMsg*,
  room: Word
)
```

Call it as `n->init(actors, slots, mail, room)`, or `n.init(actors, slots, mail, room)` on a value.

mail holds slots * room messages. a mailbox takes ALPH_ROOM_MOST of them at most.

### `AlphNode_join__ptr`

```mettle
export fn AlphNode_join__ptr(
  n: AlphNode*,
  place: Word,
  far: fn(AlphNode*, AlphPid, AlphMsg*) -> Word,
  world: rawptr
)
```

Call it as `n->join(place, far, world)`, or `n.join(place, far, world)` on a value.

makes the node one place of many: far takes the mail for the others.
call it before the first spawn.

### `AlphNode_on_end__ptr`

```mettle
export fn AlphNode_on_end__ptr(
  n: AlphNode*,
  ended: fn(AlphNode*, AlphActor*, Word) -> Word,
  life: rawptr
)
```

Call it as `n->on_end(ended, life)`, or `n.on_end(ended, life)` on a value.

calls ended whenever a handler returns non-zero, with the actor and the return, before the actor
is gone. if ended returns non-zero the actor is not ended: it keeps its pid and mail.

### `AlphNode_on_clear__ptr`

```mettle
export fn AlphNode_on_clear__ptr(
  n: AlphNode*,
  clear: fn(AlphNode*, AlphActor*, Word, rawptr) -> void,
  of: rawptr
) -> bool
```

Call it as `n->on_clear(clear, of)`, or `n.on_clear(clear, of)` on a value.

adds a hook for actors that fail or end: a layer that holds something for each actor gives it
back there. a node takes two. false when it has both.

### `AlphNode_off_clear__ptr`

```mettle
export fn AlphNode_off_clear__ptr(n: AlphNode*, of: rawptr)
```

Call it as `n->off_clear(of)`, or `n.off_clear(of)` on a value.

takes a hook away, once nothing it holds is used.

### `AlphNode_on_run__ptr`

```mettle
export fn AlphNode_on_run__ptr(
  n: AlphNode*,
  seen: fn(AlphNode*, AlphActor*, AlphMsg*) -> void,
  seer: rawptr
)
```

Call it as `n->on_run(seen, seer)`, or `n.on_run(seen, seer)` on a value.

calls seen with each message right before its handler runs, on the node's own thread. seen must
not send. only in a port whose ALPH_ON_RUN is not 0. a board's port leaves it out to stay small.

### `AlphNode_bury__ptr`

```mettle
export fn AlphNode_bury__ptr(n: AlphNode*, a: AlphActor*) provides AlphGated
```

Call it as `n->bury(a)`, or `n.bury(a)` on a value.

for ended to call, on an actor it will let end: mail for it is refused and it
counts as gone, so whoever is told next that it ended cannot still reach it.

### `AlphNode_alive__ptr`

```mettle
export fn AlphNode_alive__ptr(n: AlphNode*, pid: AlphPid) -> bool provides AlphGated
```

Call it as `n->alive(pid)`, or `n.alive(pid)` on a value.

whether a pid names an actor here that is alive.

### `AlphNode_spawn__ptr`

```mettle
export fn AlphNode_spawn__ptr(
  n: AlphNode*,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `n->spawn(handle, state)`, or `n.spawn(handle, state)` on a value.

returns the spawned actor's pid, or 0 when every slot is taken.

### `AlphNode_spawn_free__ptr`

```mettle
export fn AlphNode_spawn_free__ptr(
  n: AlphNode*,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `n->spawn_free(handle, state)`, or `n.spawn_free(handle, state)` on a value.

spawns an actor that an idle core of the same cores may run while it waits here (see AlphCores
spawn_free). its pid and mail stay on this node. returns the pid, or 0 when every slot is taken.

### `AlphActor_pace__ptr`

```mettle
@inline export fn AlphActor_pace__ptr(a: AlphActor*)
```

Call it as `a->pace()`, or `a.pace()` on a value.

for a handler in a long loop that sends nothing: ends its turn here with ALPH_STUCK once
cores.limit found it past its time, as a send does. costs a load and a test.

### `AlphNode_put__ptr`

```mettle
export fn AlphNode_put__ptr(n: AlphNode*, to: AlphPid, m: AlphMsg*) -> Word
```

Call it as `n->put(to, m)`, or `n.put(to, m)` on a value.

delivers a whole message. ALPH_FULL and ALPH_GONE are refusals.

### `AlphNode_put_words__ptr`

```mettle
export fn AlphNode_put_words__ptr(
  n: AlphNode*,
  to: AlphPid,
  tag: Word,
  from: AlphPid,
  arg: Word,
  ref: Word
) -> Word provides AlphGated
```

Call it as `n->put_words(to, tag, from, arg, ref)`, or `n.put_words(to, tag, from, arg, ref)` on a value.

as put, with the message's four words passed alone, so a sender builds no message to copy.

### `AlphNode_put_run__ptr`

```mettle
export fn AlphNode_put_run__ptr(
  n: AlphNode*,
  to: AlphPid*,
  m: AlphMsg*,
  count: Word
) -> Word provides AlphGated
```

Call it as `n->put_run(to, m, count)`, or `n.put_run(to, m, count)` on a value.

as put for count messages under one hold of the gate, m[i] for to[i]. returns how many it
delivered, in order up to the first that is refused or for another node.

### `AlphNode_put_near__ptr`

```mettle
export fn AlphNode_put_near__ptr(
  n: AlphNode*,
  by: AlphNode*,
  to: AlphPid,
  m: AlphMsg*
) -> Word provides AlphGated
```

Call it as `n->put_near(by, to, m)`, or `n.put_near(by, to, m)` on a value.

as put, by the thread that runs node by: a free actor's mail does not wake n, and by runs a free
actor of n once its turn ends unless n runs it first. one node at a time per turn of by.

### `AlphNode_put_args__ptr`

```mettle
export fn AlphNode_put_args__ptr(
  n: AlphNode*,
  to: AlphPid,
  m: AlphMsg*,
  args: int64*,
  count: Word
) -> Word provides AlphGated
```

Call it as `n->put_args(to, m, args, count)`, or `n.put_args(to, m, args, count)` on a value.

as put_run for count messages to one actor that differ only in arg: m with args[i]. returns how
many it delivered, in order up to the first its mailbox has no room for.

### `AlphNode_lane_actor__ptr`

```mettle
@inline export fn AlphNode_lane_actor__ptr(
  n: AlphNode*,
  to: AlphPid
) -> AlphActor* requires AlphGated
```

Call it as `n->lane_actor(to)`, or `n.lane_actor(to)` on a value.

inside the gate, for src/cores: the actor to when a turn may read its letters in place, which it
may while it waits for no turn, so it has no mail and no end due, and the hand is empty. else 0.

### `AlphNode_lane_turn__ptr`

```mettle
export fn AlphNode_lane_turn__ptr(
  n: AlphNode*,
  a: AlphActor*,
  lane: rawptr,
  first: AlphMsg*,
  count: Word
) requires AlphGated
```

Call it as `n->lane_turn(a, lane, first, count)`, or `n.lane_turn(a, lane, first, count)` on a value.

inside the gate, for src/cores: queues a's turn to read count letters of lane from first on.

### `AlphNode_deliver__ptr`

```mettle
@noinline export fn AlphNode_deliver__ptr(
  n: AlphNode*,
  to: AlphPid,
  m: AlphMsg*
) -> Word requires AlphGated
```

Call it as `n->deliver(to, m)`, or `n.deliver(to, m)` on a value.

put for an actor here, by code already inside the node's gate. returns
ALPH_OK, ALPH_FULL or ALPH_GONE.

### `AlphNode_idles__ptr`

```mettle
export fn AlphNode_idles__ptr(n: AlphNode*, idles: AlphIdle*, count: Word)
```

Call it as `n->idles(idles, count)`, or `n.idles(idles, count)` on a value.

gives the node count entries for actors that wait for it to run out of work. call it before run.

### `AlphActor_when_idle__ptr`

```mettle
export fn AlphActor_when_idle__ptr(a: AlphActor*, tag: Word) -> Word provides AlphGated
```

Call it as `a->when_idle(tag)`, or `a.when_idle(tag)` on a value.

a is told tag once its node has nothing else to run, as an output batch waits for: ALPH_OK, or
ALPH_FULL with no entry free. asked again before then, the first tag stays.

### `AlphNode_rooms__ptr`

```mettle
export fn AlphNode_rooms__ptr(n: AlphNode*, rooms: AlphRoom*, count: Word)
```

Call it as `n->rooms(rooms, count)`, or `n.rooms(rooms, count)` on a value.

gives the node count entries for senders that wait for room here. call it before run.

### `AlphNode_has_room__ptr`

```mettle
export fn AlphNode_has_room__ptr(n: AlphNode*, to: AlphPid) -> bool
```

Call it as `n->has_room(to)`, or `n.has_room(to)` on a value.

whether a put for to, a pid here, would not meet a full mailbox, read without the gate: a hint
that may be stale by the time it returns.

### `AlphNode_wait_room__ptr`

```mettle
export fn AlphNode_wait_room__ptr(
  n: AlphNode*,
  to: AlphPid,
  waiter: AlphPid
) -> Word provides AlphGated
```

Call it as `n->wait_room(to, waiter)`, or `n.wait_room(to, waiter)` on a value.

notes that waiter waits for room in the mailbox of to, an actor here: ALPH_OK (then ALPH_ROOMY
comes), ALPH_ROOMY when to has room now, ALPH_GONE, or ALPH_FULL with no entry free.

### `AlphActor_room__ptr`

```mettle
export fn AlphActor_room__ptr(a: AlphActor*, to: AlphPid) -> Word
```

Call it as `a->room(to)`, or `a.room(to)` on a value.

after a send to `to` came back ALPH_FULL: a is sent ALPH_ROOMY once to's mailbox is half empty
or to ends. returns as AlphNode_wait_room, and ALPH_FULL for an actor on another machine.

### `AlphNode_send__ptr`

```mettle
export fn AlphNode_send__ptr(n: AlphNode*, to: AlphPid, tag: Word, arg: Word) -> Word
```

Call it as `n->send(to, tag, arg)`, or `n.send(to, tag, arg)` on a value.

sends from outside an actor: another thread, an interrupt, main.

### `AlphActor_send__ptr`

```mettle
export fn AlphActor_send__ptr(a: AlphActor*, to: AlphPid, tag: Word, arg: Word) -> Word
```

Call it as `a->send(to, tag, arg)`, or `a.send(to, tag, arg)` on a value.

sends a message from this actor. returns ALPH_OK, ALPH_FULL when the
mailbox it is for is full, ALPH_GONE when there is no such actor.

### `AlphActor_send_last__ptr`

```mettle
export fn AlphActor_send_last__ptr(a: AlphActor*, to: AlphPid, tag: Word, arg: Word) -> Word
```

Call it as `a->send_last(to, tag, arg)`, or `a.send_last(to, tag, arg)` on a value.

as send, as the last thing a handler does: a free actor's core is not woken, and the actor runs
on this thread once this turn ends unless its core runs it first.

### `AlphActor_ask__ptr`

```mettle
export fn AlphActor_ask__ptr(
  a: AlphActor*,
  to: AlphPid,
  tag: Word,
  arg: Word
) -> Word provides AlphGated
```

Call it as `a->ask(to, tag, arg)`, or `a.ask(to, tag, arg)` on a value.

sends a request. returns its ref (above 0), which the reply carries, or ALPH_FULL or ALPH_GONE.

### `AlphActor_reply__ptr`

```mettle
export fn AlphActor_reply__ptr(a: AlphActor*, m: AlphMsg*, tag: Word, arg: Word) -> Word
```

Call it as `a->reply(m, tag, arg)`, or `a.reply(m, tag, arg)` on a value.

answers m: the same ref goes back to its sender.

### `AlphNode_urgent__ptr`

```mettle
export fn AlphNode_urgent__ptr(n: AlphNode*, pid: AlphPid, on: bool) -> Word provides AlphGated
```

Call it as `n->urgent(pid, on)`, or `n.urgent(pid, on)` on a value.

on: from its next wait the actor runs before every waiting actor that is not urgent, and one that
always has mail keeps them from running. ALPH_GONE when pid is not alive here.

### `AlphNode_end__ptr`

```mettle
export fn AlphNode_end__ptr(n: AlphNode*, pid: AlphPid, why: Word) -> Word provides AlphGated
```

Call it as `n->end(pid, why)`, or `n.end(pid, why)` on a value.

ends actor pid at its next turn with reason why, not 0: its mail is dropped and its watchers are
told. a handler that runs is never cut short. ALPH_GONE: no such actor here, or a board.

### `AlphNode_stop__ptr`

```mettle
export fn AlphNode_stop__ptr(n: AlphNode*) provides AlphGated
```

Call it as `n->stop()`, or `n.stop()` on a value.

makes run return once the handler in progress is done. before run, the next run returns at once.

### `AlphNode_lendable__ptr`

```mettle
export fn AlphNode_lendable__ptr(home: AlphNode*) -> bool
```

Call it as `home->lendable()`, or `home.lendable()` on a value.

whether home has a free actor among the first few waiting, behind another or while home's thread
runs another node's, so lending it keeps both cores busy. outside home's gate this is a guess.

### `AlphNode_lend__ptr`

```mettle
export fn AlphNode_lend__ptr(n: AlphNode*, home: AlphNode*) -> bool
```

Call it as `n->lend(home)`, or `n.lend(home)` on a value.

runs on n's thread, outside both gates, up to ALPH_GATHER messages of a free actor waiting on
home, then gives it back. false when none. while lent, queued is 2 and home does not run it.

the most turns in a row run from next_up before the loop's other work gets its turn

```mettle
export const ALPH_DIRECT_RUN: Word = 64;
```

### `AlphNode_run__ptr`

```mettle
export fn AlphNode_run__ptr(n: AlphNode*)
```

Call it as `n->run()`, or `n.run()` on a value.

runs actors until stop. a handler that returns non-zero ends its actor with that return as the
reason. a crash ends it with ALPH_CRASHED and the node goes on (linux, built with -s).

### `AlphNode_turn__ptr`

```mettle
export fn AlphNode_turn__ptr(n: AlphNode*) -> Word
```

Call it as `n->turn()`, or `n.turn()` on a value.

runs the messages that are waiting and returns how many ran, for a program with a loop of its
own. a stop ends the turn early and stays for the next run.

## alph/actor/message

typed messages: @alph_message on a struct that fits a Word writes its tag and its calls.

### `alph_message`

```mettle
@generate export fn alph_message(t: TypeInfo) -> Generated
```

for struct T: T__tag, T__word(v) the word it travels in, T__is(m), T__of(m) the value a message
holds, and v.send(a, to), v.ask(a, to) and v.reply(a, m) from actor a.

## alph/cores/cores

many nodes, one per core: a thread each on linux, a hart each on a chip with several.

### `AlphCore`

```mettle
export struct AlphCore {
  before: int64[ALPH_APART];
  node: AlphNode;
  thread: int64;
  self: int32;  // the thread running this core, 0 when none
  cpu: int32;   // the cpu its thread keeps to during a run, -1 for none (pin)
  watched: Word;  // what cores.limit's watcher last found it at, and what it last told of
  told: Word;
  after: int64[ALPH_APART];
}
```

one core: its node and the thread or hart that runs it.

### `AlphCores`

```mettle
export struct AlphCores {
  cores: AlphCore*;
  count: Word;
  first: Word;  // the first core's place: the cores are first, first + 1, ...
  far: fn(AlphCores*, AlphNode*, AlphPid, AlphMsg*) -> Word;
  world: rawptr;
  // tried first for mail between the cores, only on the thread that runs the sending node
  // (src/cores/lanes). ALPH_GATHER is 0 on a board, so the compiler drops the lanes there.
  cross: fn(AlphCores*, AlphNode*, AlphPid, AlphMsg*) -> Word;
  ways: rawptr;
  guests: rawptr;  // a lane to each core for one thread that runs none, 0 for none (guest)
  // set by limit: a handler's time in ns, the actor told of one past it, and 1 while run watches
  limit_ns: Word;
  limit_to: AlphPid;
  watching: int32;
}
```

the cores of one machine, a node on each.

### `AlphCores_join__ptr`

```mettle
export fn AlphCores_join__ptr(
  c: AlphCores*,
  first: Word,
  far: fn(AlphCores*, AlphNode*, AlphPid, AlphMsg*) -> Word,
  world: rawptr
)
```

Call it as `c->join(first, far, world)`, or `c.join(first, far, world)` on a value.

makes the cores some of the places of a wider world: theirs start at first,
and far takes the mail for the rest. call it before the first spawn.

### `AlphCores_init__ptr`

```mettle
export fn AlphCores_init__ptr(
  c: AlphCores*,
  cores: AlphCore*,
  count: Word,
  actors: AlphActor*,
  slots: Word,
  mail: AlphMsg*,
  room: Word
)
```

Call it as `c->init(cores, count, actors, slots, mail, room)`, or `c.init(cores, count, actors, slots, mail, room)` on a value.

actors holds count * slots actors, mail holds count * slots * room messages.

### `AlphCores_rooms__ptr`

```mettle
export fn AlphCores_rooms__ptr(c: AlphCores*, rooms: AlphRoom*, count: Word)
```

Call it as `c->rooms(rooms, count)`, or `c.rooms(rooms, count)` on a value.

gives each core count entries for senders that wait for room there (AlphActor_room). rooms holds
count times the number of cores. call it before run.

### `AlphCores_spawn_on__ptr`

```mettle
export fn AlphCores_spawn_on__ptr(
  c: AlphCores*,
  core: Word,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `c->spawn_on(core, handle, state)`, or `c.spawn_on(core, handle, state)` on a value.

spawns on a chosen core, counted from 0. returns the pid, or 0 when that core is full.

### `AlphCores_spawn__ptr`

```mettle
export fn AlphCores_spawn__ptr(
  c: AlphCores*,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `c->spawn(handle, state)`, or `c.spawn(handle, state)` on a value.

spawns on the core with the fewest actors. returns the pid, or 0 when every core is full.

### `AlphCores_spawn_free__ptr`

```mettle
export fn AlphCores_spawn_free__ptr(
  c: AlphCores*,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `c->spawn_free(handle, state)`, or `c.spawn_free(handle, state)` on a value.

spawns an actor on the core with the fewest, and any idle core may run it while it waits, one
core at a time. it must not keep thread state (a gpu, a poll). returns its pid, or 0 when full.

### `AlphCores_spawn_free_on__ptr`

```mettle
export fn AlphCores_spawn_free_on__ptr(
  c: AlphCores*,
  core: Word,
  handle: fn(AlphActor*, AlphMsg*) -> Word,
  state: rawptr
) -> AlphPid
```

Call it as `c->spawn_free_on(core, handle, state)`, or `c.spawn_free_on(core, handle, state)` on a value.

as spawn_free, on a chosen core.

### `AlphCores_alive__ptr`

```mettle
export fn AlphCores_alive__ptr(c: AlphCores*, pid: AlphPid) -> bool
```

Call it as `c->alive(pid)`, or `c.alive(pid)` on a value.

whether a pid names a live actor on one of these cores.

### `AlphCores_end__ptr`

```mettle
export fn AlphCores_end__ptr(c: AlphCores*, pid: AlphPid, why: Word) -> Word
```

Call it as `c->end(pid, why)`, or `c.end(pid, why)` on a value.

ends actor pid at its next turn with reason why, as AlphNode_end does, on whichever core it is.

### `AlphCores_urgent__ptr`

```mettle
export fn AlphCores_urgent__ptr(c: AlphCores*, pid: AlphPid, on: bool) -> Word
```

Call it as `c->urgent(pid, on)`, or `c.urgent(pid, on)` on a value.

calls AlphNode_urgent on the core that holds pid.

### `AlphCores_send__ptr`

```mettle
export fn AlphCores_send__ptr(c: AlphCores*, to: AlphPid, tag: Word, arg: Word) -> Word
```

Call it as `c->send(to, tag, arg)`, or `c.send(to, tag, arg)` on a value.

sends from outside an actor.

### `AlphActor_cores__ptr`

```mettle
export fn AlphActor_cores__ptr(a: AlphActor*) -> AlphCores*
```

Call it as `a->cores()`, or `a.cores()` on a value.

the cores an actor runs among.

### `AlphCores_run__ptr`

```mettle
export fn AlphCores_run__ptr(c: AlphCores*)
```

Call it as `c->run()`, or `c.run()` on a value.

runs every core until stop: the first on this thread, the rest on their own. on linux a core
keeps its thread between runs, so thread state (a gpu a handler opened) lasts.

### `AlphCores_pin__ptr`

```mettle
export fn AlphCores_pin__ptr(c: AlphCores*) -> bool
```

Call it as `c->pin()`, or `c.pin()` on a value.

keeps each core's thread on a cpu of its own in every run after this, of those the caller may use
now, a physical core each first. false, with none kept, when they are too few. linux only.

### `AlphCores_limit__ptr`

```mettle
export fn AlphCores_limit__ptr(c: AlphCores*, ms: Word, to: AlphPid)
```

Call it as `c->limit(ms, to)`, or `c.limit(ms, to)` on a value.

tells the actor to, with ALPH_OVERDUE and the pid, of a handler that has run for ms or up to half
as long again. its next send ends its turn with ALPH_STUCK. linux only. call it before run.

### `AlphCores_look__ptr`

```mettle
export fn AlphCores_look__ptr(c: AlphCores*, microseconds: Word)
```

Call it as `c->look(microseconds)`, or `c.look(microseconds)` on a value.

the most microseconds an idle core looks for mail before it sleeps, 32 at first. 0 uses the least
cpu, and a message then waits for its core to wake. linux only. call it before run.

### `AlphCores_stop__ptr`

```mettle
export fn AlphCores_stop__ptr(c: AlphCores*)
```

Call it as `c->stop()`, or `c.stop()` on a value.

stops every core, so run returns. any actor or thread may call it.

## alph/cores/lanes

lanes between cores on linux: a ring for each pair, written by the sender, read by the receiver.

### `AlphLetter`

```mettle
export struct AlphLetter {
  lap: int32;
  unused: int32;
  to: AlphPid;
  msg: AlphMsg;
  after: int64[2];  // a letter fills one 64-byte line
}
```

a message in a lane, with the pid it is for. lap is 1 or 2 by turns each time the ring comes
round, so the receiver learns a letter is new from the letter alone.

### `AlphLane`

```mettle
export struct AlphLane {
  before: int64[8];
  mail: AlphLetter*;
  room: int32;
  tail: int32;
  head_seen: int32;
  lap: int32;
  between: int64[8];
  box: AlphLetter*;
  box_room: int32;
  head: int32;
  lap_taken: int32;
  start: int32;  // in a core's lane to itself: the lane its next gather takes first
  turn: AlphLaneTurn;  // in a core's lane to itself: the turn of letters its node runs
  after: int64[2];
}
```

the sender's words and the receiver's lie 64 bytes apart, and from the next lane's, wherever
the array starts. a core's lane to itself carries none: its tail says the core sleeps.

### `AlphCores_lanes__ptr`

```mettle
export fn AlphCores_lanes__ptr(c: AlphCores*, lanes: AlphLane*, mail: AlphLetter*, room: Word)
```

Call it as `c->lanes(lanes, mail, room)`, or `c.lanes(lanes, mail, room)` on a value.

turns on lock-free lanes before run: lanes holds count * count lanes, mail count * count * room
letters, a lane holds room minus 1. mail for a gone actor drops, for a full mailbox waits.

### `AlphCores_guest__ptr`

```mettle
export fn AlphCores_guest__ptr(c: AlphCores*, lanes: AlphLane*, mail: AlphLetter*, room: Word)
```

Call it as `c->guest(lanes, mail, room)`, or `c.guest(lanes, mail, room)` on a value.

gives one thread that runs no core a lane to each core. lanes holds one lane a core and mail
count * room letters. call it after lanes and before run.

### `AlphCores_guest_send__ptr`

```mettle
export fn AlphCores_guest_send__ptr(c: AlphCores*, to: AlphPid, m: AlphMsg*) -> Word
```

Call it as `c->guest_send(to, m)`, or `c.guest_send(to, m)` on a value.

from the guest's thread: sends m to an actor on one of the cores through the guest's lane, with
no gate. ALPH_FULL when the lane is full, ALPH_GONE for a place none of the cores has.

### `AlphCores_guest_args__ptr`

```mettle
export fn AlphCores_guest_args__ptr(
  c: AlphCores*,
  to: AlphPid,
  m: AlphMsg*,
  args: int64*,
  count: Word
) -> Word provides AlphGated
```

Call it as `c->guest_args(to, m, args, count)`, or `c.guest_args(to, m, args, count)` on a value.

from the guest's thread: sends count messages, each m with the next of args as its arg. returns
how many the lane took, in order from the first.

## alph/cores/spread

a range of indices spread over the cores, each runner taking chunks from a part of its own.

### `AlphPart`

```mettle
export struct AlphPart {
  span: int64;
  after: int64[ALPH_APART];
}
```

the chunks from next to end - 1 as next << 32 | end, on a line of its own.

### `AlphSpread`

```mettle
export struct AlphSpread {
  before: int64[ALPH_APART];
  left: int32;  // runners not yet done
  apart: int64[ALPH_APART];
  count: Word;
  chunk: Word;
  chunks: Word;
  parts: Word;
  work: fn(rawptr, Word, Word, Word) -> void;
  ctx: rawptr;
  to: AlphPid;
  tag: Word;
  part: AlphPart[32];
}
```

one spread. runners past the parts own none and take one chunk at a time from the fullest.

### `AlphCores_spread__ptr`

```mettle
export fn AlphCores_spread__ptr(
  c: AlphCores*,
  s: AlphSpread*,
  count: Word,
  chunk: Word,
  work: fn(rawptr, Word, Word, Word) -> void,
  ctx: rawptr,
  to: AlphPid,
  tag: Word
) -> Word
```

Call it as `c->spread(s, count, chunk, work, ctx, to, tag)`, or `c.spread(s, count, chunk, work, ctx, to, tag)` on a value.

spreads indices 0 to count - 1 over the cores in chunks: work(ctx, from, to, runner) does from
to to - 1. to, unless 0, hears tag with count when all are done. returns the runners started.

## alph/time/time

timers: a message sent later, kept in the caller's array. each call scans every slot.

### `AlphTimer`

```mettle
export struct AlphTimer {
  at: Word;  // in the port's ticks
  to: AlphPid;
  tag: Word;
  arg: Word;
  ref: Word;  // 0 while the slot is free
}
```

one timer: the message it will send and when.

### `AlphTime`

```mettle
export struct AlphTime {
  gate: AlphGate;
  alarm: AlphAlarm;
  node: AlphNode*;
  slots: AlphTimer*;
  room: Word;
  kept: Word;  // slots after leaves free, for after_kept
  refs: Word;
}
```

the timers of one node.

### `AlphTime_init__ptr`

```mettle
export fn AlphTime_init__ptr(t: AlphTime*, node: AlphNode*, timers: AlphTimer*, room: Word)
```

Call it as `t->init(node, timers, room)`, or `t.init(node, timers, room)` on a value.

timers holds room timers. messages go out through node.

### `AlphTime_after__ptr`

```mettle
export fn AlphTime_after__ptr(t: AlphTime*, ms: Word, to: AlphPid, tag: Word, arg: Word) -> Word
```

Call it as `t->after(ms, to, tag, arg)`, or `t.after(ms, to, tag, arg)` on a value.

sends tag and arg to an actor ms milliseconds after the call, up to a tick late, from pid 0 with
the ref this returns (above 0). returns ALPH_FULL when every timer but the kept ones is in use.

### `AlphTime_after_kept__ptr`

```mettle
export fn AlphTime_after_kept__ptr(
  t: AlphTime*,
  ms: Word,
  to: AlphPid,
  tag: Word,
  arg: Word
) -> Word
```

Call it as `t->after_kept(ms, to, tag, arg)`, or `t.after_kept(ms, to, tag, arg)` on a value.

as after, and may take the kept timers.

### `AlphTime_keep__ptr`

```mettle
export fn AlphTime_keep__ptr(t: AlphTime*, count: Word)
```

Call it as `t->keep(count)`, or `t.keep(count)` on a value.

holds count timers back from after, for after_kept.

### `AlphTime_cancel__ptr`

```mettle
export fn AlphTime_cancel__ptr(t: AlphTime*, ref: Word) -> Word provides AlphGated
```

Call it as `t->cancel(ref)`, or `t.cancel(ref)` on a value.

takes a timer back. ALPH_GONE when its message was already sent.

### `AlphTime_stop__ptr`

```mettle
export fn AlphTime_stop__ptr(t: AlphTime*)
```

Call it as `t->stop()`, or `t.stop()` on a value.

no timer's message is sent after this returns. waiting timers are dropped.

## alph/time/wheel

a timer wheel for thousands of timers: as AlphTime, with sets and cancels in constant time.

### `AlphWheelTimer`

```mettle
export struct AlphWheelTimer {
  at: Word;  // in the port's ticks
  to: AlphPid;
  tag: Word;
  arg: Word;
  ref: Word;  // 0 while the slot is free
  // slot indexes. a spoke's list is a ring, so its first's prev is its last.
  next: Word;
  prev: Word;
}
```

one timer on the wheel: the message it will send, when, and its neighbours in its spoke.

### `AlphWheel`

```mettle
export struct AlphWheel {
  gate: AlphGate;
  alarm: AlphAlarm;
  node: AlphNode*;
  slots: AlphWheelTimer*;
  room: Word;
  spokes: Word*;
  mask: Word;
  free: Word;
  waiting: Word;
  done: Word;
  armed: Word;
  next: Word;
  serial: Word;
  serials: Word;  // serial stays below this, so a ref never overflows
}
```

the timers and the spokes they wait in.

### `AlphWheel_init__ptr`

```mettle
export fn AlphWheel_init__ptr(
  w: AlphWheel*,
  node: AlphNode*,
  timers: AlphWheelTimer*,
  room: Word,
  spokes: Word*,
  spoke_count: Word
)
```

Call it as `w->init(node, timers, room, spokes, spoke_count)`, or `w.init(node, timers, room, spokes, spoke_count)` on a value.

timers holds room timers, and spokes holds spoke_count list heads (at least 1, rounded down to a
power of two). make a turn longer than most delays, or the alarm rings once a turn for nothing.

### `AlphWheel_after__ptr`

```mettle
export fn AlphWheel_after__ptr(
  w: AlphWheel*,
  ms: Word,
  to: AlphPid,
  tag: Word,
  arg: Word
) -> Word provides AlphGated
```

Call it as `w->after(ms, to, tag, arg)`, or `w.after(ms, to, tag, arg)` on a value.

sends tag and arg to an actor ms milliseconds after the call, up to a tick late, from pid 0 with
the ref this returns (above 0). returns ALPH_FULL when every timer is in use.

### `AlphWheel_cancel__ptr`

```mettle
export fn AlphWheel_cancel__ptr(w: AlphWheel*, ref: Word) -> Word provides AlphGated
```

Call it as `w->cancel(ref)`, or `w.cancel(ref)` on a value.

takes a timer back. ALPH_GONE when its message was already sent.

### `AlphWheel_stop__ptr`

```mettle
export fn AlphWheel_stop__ptr(w: AlphWheel*)
```

Call it as `w->stop()`, or `w.stop()` on a value.

no timer's message is sent after this returns. waiting timers are dropped.

## alph/place/place

places: a job goes where it will finish first.

the ways a job can be run, and where its data can be.

```mettle
export const ALPH_CPU: Word = 0;
export const ALPH_GPU: Word = 1;
export const ALPH_FAR: Word = 2;       // on another machine
export const ALPH_NOWHERE: Word = -1;  // a job's home when it has no data yet
export const ALPH_RUN: Word = -1;    // to a place: run the job in arg
export const ALPH_DONE: Word = -2;   // from a place: the job in arg is done
```

the most bytes a job on another machine gives back.

```mettle
export const ALPH_BACK_BYTES: Word = 1016;
```

### `AlphJob`

```mettle
export struct AlphJob {
  kind: Word;
  size: Word;    // in the program's own unit
  data: rawptr;
  in: Word;
  out: Word;
  // bytes sent with its in, up to ALPH_PARCEL_BYTES, and how many: 0 for none.
  bytes: uint8*;
  count: Word;
  // where bytes the job gives back go, 0 for none. how many fit (at most
  // ALPH_BACK_BYTES from another machine), how many came.
  back: uint8*;
  back_room: Word;
  back_count: Word;
  stay: Word;    // not 0: it must be done on this machine
  // ALPH_CPU, ALPH_GPU or ALPH_NOWHERE. alph sets it to where the job ran.
  home: Word;
  // ALPH_OK, ALPH_GONE when no place can run it, ALPH_FULL to ask again.
  status: Word;
  way: Word;
  ns: Word;      // bringing its data included
  asker: AlphPid;
  ref: Word;
  owed: Word;
  at: Word;      // which of the kind's times this run is
  // set by fit when it made the job longer for its place: where it cannot run it comes back
  // ALPH_GONE to be cut.
  grown: Word;
  was_home: Word;  // its home when its place was picked
  moved: Word;   // ns spent bringing its data
  far_ref: Word;
  far_to: AlphPid;
  far_seen: Word;
  far_resent: Word;  // done at most once and sent a second time
  far_asked: Word;
  began: Word;
  to: AlphPlace*;
  next: AlphJob*;
}
```

a job: the program sets kind to home, alph the rest.

### `AlphKind`

```mettle
export struct AlphKind {
  cpu: fn(AlphJob*) -> Word;
  gpu: fn(AlphJob*) -> Word;
  bring: fn(AlphJob*) -> Word;
  fit: fn(AlphJob*, Word, rawptr) -> void;
  fit_ctx: rawptr;
  once: Word;
  // the actor on another machine that does this kind, 0 when none.
  far: AlphPid;
  off: Word[3];
  warm: Word[3];   // its first run is over: that one pays for starting up
  gpu_from: Word;  // with a rule: the least size that goes to the gpu, 0 for none
  // times are kept by way, by whether the data was at home or had to cross, and by size.
  est: Word[192];   // ns a job takes on average, 0 when not known
  low: Word[192];   // ns it takes when nothing gets in its way
  last: Word[192];  // the time before, 0 when there was none
  since: Word[192]; // ns of work done other ways since this one was timed
  done: Word[32];   // ns of work timed at each size, any way: a place's own times mark it
}
```

a kind of job: how it is run each way, and how long that has taken.

### `AlphTimes`

```mettle
export struct AlphTimes {
  est: Word[32];
  low: Word[32];
  last: Word[32];
  since: Word[32];  // the kind's done when this place was last timed
  warm: Word;
}
```

a far place's own times for one kind of work, by size.

### `AlphPlace`

```mettle
export struct AlphPlace {
  places: AlphPlaces*;
  pid: AlphPid;
  way: Word;
  waiting: Word;
  backlog: Word;      // ns they are expected to take
  ran: Word;
  unsent: AlphJob*;   // done, but the asker's mailbox was full
  nudged: Word;
  open: AlphJob*;     // sent to another machine and not yet answered
  // jobs done at most once that wait for room at their worker or its hello, oldest first.
  parked: AlphJob*;
  parked_last: AlphJob*;
  far_refs: Word;
  // a far place: by kind, the actor on its machine that does it, 0 for none.
  workers: AlphPid[16];
  looking: Word;
  limit: Word;        // 0 for any number
  wide: Word;         // 0 when not known
  answers: Word;
  answered: Word;
  // the last jobs given up on: ref, when, and kind times 192 plus the index of the kind's time.
  gave_ref: Word[4];
  gave_began: Word[4];
  gave_at: Word[4];
  gave_next: Word;
  // by kind, for jobs done at most once: 0 say hello first, 1 hello sent, 2 answered.
  once_known: Word[16];
  once_ref: Word[16];
  once_hello: Word[16];
  once_at: Word[16];
  once_run: Word[16];
  // a far place, by kind: ns from one answer to the next while it has work, 0 when not known.
  pace: Word[16];
  busy: Word;         // it still had work when its last answer came
  paced: Word;
  // a far place's own times, one for each of its first own_kinds kinds, 0 for none.
  own: AlphTimes*;
  own_kinds: Word;
  // a far place: a job with this many bytes or more does not fit its machine,
  // and the most bytes it can give back. 0 when none was refused.
  too_big: Word;
  back_most: Word;
  // a far place: the jobs it may have out (0 for any number), answers since that grew, when a
  // refusal for room last cut it, and until when it takes none after that refusal.
  room: Word;
  grow: Word;
  cut: Word;
  rest: Word;
  rest_ns: Word;  // the next rest, doubled with each refusal and cleared by an answer
  refused: Word;  // a far place: a bit for each kind its machine refused as ALPH_GONE
}
```

a place: an actor that runs jobs one way, and the work waiting at it.

### `AlphPlaces`

```mettle
export struct AlphPlaces {
  gate: AlphGate;
  places: AlphPlace*;
  room: Word;
  count: Word;
  kinds: AlphKind*;
  kind_count: Word;
  time: AlphTime*;
  link: AlphLink*;
  late: Word;
  crashed: Word;  // jobs whose way crashed: each is answered ALPH_CRASHED
  patience: Word;  // ns before which no far job is given up on (patience)
}
```

the places of one machine and the kinds of job they run.

### `AlphPlaces_init__ptr`

```mettle
export fn AlphPlaces_init__ptr(
  p: AlphPlaces*,
  places: AlphPlace*,
  room: Word,
  kinds: AlphKind*,
  count: Word
)
```

Call it as `p->init(places, room, kinds, count)`, or `p.init(places, room, kinds, count)` on a value.

places holds room places, kinds holds count kinds.

### `AlphPlaces_kind__ptr`

```mettle
export fn AlphPlaces_kind__ptr(
  p: AlphPlaces*,
  kind: Word,
  cpu: fn(AlphJob*) -> Word,
  gpu: fn(AlphJob*) -> Word
)
```

Call it as `p->kind(kind, cpu, gpu)`, or `p.kind(kind, cpu, gpu)` on a value.

says how a kind is run each way, 0 for a way it lacks. a run returns non-zero
when it cannot run here (no gpu), and that way is then not tried again.

### `AlphPlaces_rule__ptr`

```mettle
export fn AlphPlaces_rule__ptr(p: AlphPlaces*, kind: Word, gpu_from: Word)
```

Call it as `p->rule(kind, gpu_from)`, or `p.rule(kind, gpu_from)` on a value.

runs a kind by size alone, the same way each run: from gpu_from on the gpu while its gpu way
works, smaller on the cores, none on another machine. 0 goes back to times. call it after kind.

### `AlphPlaces_once__ptr`

```mettle
export fn AlphPlaces_once__ptr(p: AlphPlaces*, kind: Word)
```

Call it as `p->once(kind)`, or `p.once(kind)` on a value.

a job of this kind is never done twice: far, it goes as ALPH_WORK_ONCE, and ALPH_LOST comes back
if its worker is lost (it may have been done). it carries one word, no bytes. call it after kind.

### `AlphPlaces_bring__ptr`

```mettle
export fn AlphPlaces_bring__ptr(p: AlphPlaces*, kind: Word, bring: fn(AlphJob*) -> Word)
```

Call it as `p->bring(kind, bring)`, or `p.bring(kind, bring)` on a value.

sets how a kind's data on the gpu is brought to the host: bring returns
non-zero when it could not, and is then not tried again. call it after kind.

### `AlphPlaces_fit__ptr`

```mettle
export fn AlphPlaces_fit__ptr(
  p: AlphPlaces*,
  kind: Word,
  fit: fn(AlphJob*, Word, rawptr) -> void,
  ctx: rawptr
)
```

Call it as `p->fit(kind, fit, ctx)`, or `p.fit(kind, fit, ctx)` on a value.

calls fit(job, way, ctx) on the asking thread when a place is picked, to change the job and set
its grown. call it after kind.

### `AlphPlaces_far_at__ptr`

```mettle
export fn AlphPlaces_far_at__ptr(
  p: AlphPlaces*,
  place: AlphPid,
  kind: Word,
  worker: AlphPid
) -> Word provides AlphGated
```

Call it as `p->far_at(place, kind, worker)`, or `p.far_at(place, kind, worker)` on a value.

sets the actor that does a kind (below 16) for far place `place`, 0 to remove it. call after
kind. have the place watch it so ALPH_ENDED ends its work. ALPH_GONE: bad place or kind.

### `AlphPlaces_far_worker__ptr`

```mettle
export fn AlphPlaces_far_worker__ptr(
  p: AlphPlaces*,
  place: AlphPid,
  kind: Word
) -> Word provides AlphGated
```

Call it as `p->far_worker(place, kind)`, or `p.far_worker(place, kind)` on a value.

the worker of a kind on the far place, 0 for none, ALPH_GONE when its machine refused the kind.

### `AlphPlaces_patience__ptr`

```mettle
export fn AlphPlaces_patience__ptr(p: AlphPlaces*, ms: Word)
```

Call it as `p->patience(ms)`, or `p.patience(ms)` on a value.

the least ms a job on another machine is waited for before it is given up on and placed again:
1,000 at first. a slow line or board wants more.

### `AlphPlaces_limit__ptr`

```mettle
export fn AlphPlaces_limit__ptr(
  p: AlphPlaces*,
  place: AlphPid,
  jobs: Word
) -> Word provides AlphGated
```

Call it as `p->limit(place, jobs)`, or `p.limit(place, jobs)` on a value.

gives a place at most `jobs` jobs at once, 0 for any number. for a small machine such as a board
that does jobs one after another, with no bytes. returns ALPH_GONE when there is no such place.

### `AlphPlaces_wide__ptr`

```mettle
export fn AlphPlaces_wide__ptr(
  p: AlphPlaces*,
  place: AlphPid,
  jobs: Word
) -> Word provides AlphGated
```

Call it as `p->wide(place, jobs)`, or `p.wide(place, jobs)` on a value.

sets how many jobs a place does at once: 1 for a core or a gpu (the start value), for another
machine its cores, 0 when not known. returns ALPH_GONE when there is no such place.

### `AlphPlaces_own__ptr`

```mettle
export fn AlphPlaces_own__ptr(
  p: AlphPlaces*,
  place: AlphPid,
  times: AlphTimes*,
  kinds: Word
) -> Word provides AlphGated
```

Call it as `p->own(place, times, kinds)`, or `p.own(place, times, kinds)` on a value.

gives a far place times of its own: one entry of `times` for each of the
first `kinds` kinds. returns ALPH_GONE when there is no such far place.

### `AlphPlaces_look__ptr`

```mettle
export fn AlphPlaces_look__ptr(p: AlphPlaces*, a: AlphActor*, place: AlphPid) -> Word
```

Call it as `p->look(a, place)`, or `p.look(a, place)` on a value.

has a far place look for jobs out too long. use it when timers may have run out.

### `AlphPlaces_far__ptr`

```mettle
export fn AlphPlaces_far__ptr(p: AlphPlaces*, kind: Word, worker: AlphPid)
```

Call it as `p->far(kind, worker)`, or `p.far(kind, worker)` on a value.

far_at for a program with one far place: its first.

### `AlphPlaces_clock__ptr`

```mettle
export fn AlphPlaces_clock__ptr(p: AlphPlaces*, time: AlphTime*)
```

Call it as `p->clock(time)`, or `p.clock(time)` on a value.

gives the places a clock: a far job not answered in eight times its usual time (1 s at least) is
placed again. without one, a far job whose request or answer was lost waits for ever.

### `AlphPlaces_net__ptr`

```mettle
export fn AlphPlaces_net__ptr(p: AlphPlaces*, link: AlphLink*)
```

Call it as `p->net(link)`, or `p.net(link)` on a value.

gives the places the link so a far job can carry bytes. give the link its parcels first. the
worker gets ALPH_WORK_BYTES with a parcel and gives it back to its link when read.

### `AlphPlaces_add__ptr`

```mettle
export fn AlphPlaces_add__ptr(p: AlphPlaces*, way: Word) -> AlphPlace* provides AlphGated
```

Call it as `p->add(way)`, or `p.add(way)` on a value.

a place that runs jobs one way. spawn alph_place_run with it as the state,
then put the pid in it. returns 0 when there is no room.

### `AlphPlaces_on_core__ptr`

```mettle
export fn AlphPlaces_on_core__ptr(
  p: AlphPlaces*,
  cores: AlphCores*,
  core: Word,
  way: Word
) -> AlphPid provides AlphGated
```

Call it as `p->on_core(cores, core, way)`, or `p.on_core(cores, core, way)` on a value.

a place on one core. a gpu's place needs a core to itself, as a gpu belongs to the thread that
opened it. returns its pid, 0 when the core or the places are full. set places up one at a time.

### `AlphPlaces_ask__ptr`

```mettle
export fn AlphPlaces_ask__ptr(p: AlphPlaces*, a: AlphActor*, job: AlphJob*) -> Word
```

Call it as `p->ask(a, job)`, or `p.ask(a, job)` on a value.

sends a job where it should finish first. set kind, size and home first. the job is alph's until
its ALPH_DONE answer. ALPH_FULL: that place's mailbox is full. ALPH_GONE: no place runs the kind.

### `AlphPlaces_offer__ptr`

```mettle
export fn AlphPlaces_offer__ptr(p: AlphPlaces*, a: AlphActor*, job: AlphJob*) -> Word
```

Call it as `p->offer(a, job)`, or `p.offer(a, job)` on a value.

like ask, but a job that would only wait at every place is not sent:
ALPH_FULL. offer it again when an answer to another job is back.

### `alph_place_run`

```mettle
export fn alph_place_run(a: AlphActor*, m: AlphMsg*) -> Word provides AlphGated
```

the handler of every place.

## alph/place/words

the messages between a machine that hands out work and a worker on another machine.

to a worker on another machine: arg is the job's in.

```mettle
export const ALPH_WORK: Word = -13;
```

its answer: arg is the job's out, with the same ref.

```mettle
export const ALPH_WORKED: Word = -14;
```

as ALPH_WORK for a job with bytes: arg is a parcel.

```mettle
export const ALPH_WORK_BYTES: Word = -17;
```

as ALPH_WORKED for bytes given back: arg is a parcel, its first 8 bytes the out.

```mettle
export const ALPH_WORKED_BYTES: Word = -20;
```

a worker's answer when it cannot take the job: arg is ALPH_FULL when it may take it later,
ALPH_GONE when it never will.

```mettle
export const ALPH_REFUSED: Word = -18;
```

as ALPH_WORK, for a job that must not be done twice (see alph/place/once).

```mettle
export const ALPH_WORK_ONCE: Word = -21;
```

sent before the first ALPH_WORK_ONCE: a run of refs starts at ref.

```mettle
export const ALPH_HELLO: Word = -22;
```

as ALPH_WORK_BYTES, for bytes beyond a parcel: arg is a long buffer, 0 if they did not fit.

```mettle
export const ALPH_WORK_LONG: Word = -23;
```

as ALPH_WORKED_BYTES, the same way.

```mettle
export const ALPH_WORKED_LONG: Word = -24;
```

the worker name for a shared kind is this plus the kind.

```mettle
export const ALPH_SHARED: Word = 1073741824;
```

as ALPH_WORK_ONCE with bytes, carried as in ALPH_WORK_BYTES and ALPH_WORK_LONG.

```mettle
export const ALPH_WORK_ONCE_BYTES: Word = -28;
export const ALPH_WORK_ONCE_LONG: Word = -29;
```

## alph/place/once

what a worker remembers so that a job sent as ALPH_WORK_ONCE is never done twice.

first sight: do it, then call done or undo.

```mettle
export const ALPH_ONCE_RUN: Word = 0;
```

done before: answer again with what it gave.

```mettle
export const ALPH_ONCE_DONE: Word = 1;
```

being done: say nothing.

```mettle
export const ALPH_ONCE_BUSY: Word = 2;
```

a copy from below the floor: say nothing.

```mettle
export const ALPH_ONCE_OLD: Word = 3;
```

not of this asker's run: refuse with ALPH_LOST.

```mettle
export const ALPH_ONCE_STRANGER: Word = 4;
```

begun and ended with no result, maybe done in part: refuse with what *out says.

```mettle
export const ALPH_ONCE_SPOILT: Word = 5;
```

### `AlphOnceRow`

```mettle
export struct AlphOnceRow {
  asker: AlphPid;  // 0 while the row is free
  floor: Word;
  last: Word;
  ref: Word[4];
  out: Word[4];
  busy: Word[4];  // 1 while it runs, 2 once it ended with no result
}
```

one asker: the floor of its run and its last four jobs.

### `AlphOnce`

```mettle
export struct AlphOnce {
  rows: AlphOnceRow*;
  room: Word;
  clock: Word;
}
```

what one worker remembers. a ref is a run in the high bits and a number in the
low twelve. the way must deliver no message twice.

### `AlphOnce_forget__ptr`

```mettle
export fn AlphOnce_forget__ptr(o: AlphOnce*)
```

Call it as `o->forget()`, or `o.forget()` on a value.

no asker is known after this.

### `AlphOnce_init__ptr`

```mettle
export fn AlphOnce_init__ptr(o: AlphOnce*, rows: AlphOnceRow*, room: Word)
```

Call it as `o->init(rows, room)`, or `o.init(rows, room)` on a value.

rows holds room askers at once.

### `AlphOnce_hello__ptr`

```mettle
export fn AlphOnce_hello__ptr(o: AlphOnce*, from: AlphPid, h: Word) -> bool
```

Call it as `o->hello(from, h)`, or `o.hello(from, h)` on a value.

a fresh run of refs starts at h and that asker's jobs are forgotten. with every row taken it
takes the row of the idle asker heard from longest ago. false when none is idle: say hello again.

### `AlphOnce_seen__ptr`

```mettle
export fn AlphOnce_seen__ptr(o: AlphOnce*, from: AlphPid, ref: Word, out: Word*) -> Word
```

Call it as `o->seen(from, ref, out)`, or `o.seen(from, ref, out)` on a value.

what to do with a job: one of the ALPH_ONCE values. for ALPH_ONCE_DONE *out is
what the job gave when it was done.

### `AlphOnce_begin__ptr`

```mettle
export fn AlphOnce_begin__ptr(o: AlphOnce*, from: AlphPid, ref: Word)
```

Call it as `o->begin(from, ref)`, or `o.begin(from, ref)` on a value.

call only after seen said ALPH_ONCE_RUN. the fifth job for an asker moves the floor up.

### `AlphOnce_done__ptr`

```mettle
export fn AlphOnce_done__ptr(o: AlphOnce*, from: AlphPid, ref: Word, out: Word)
```

Call it as `o->done(from, ref, out)`, or `o.done(from, ref, out)` on a value.

records what the job gave.

### `AlphOnce_spoil__ptr`

```mettle
export fn AlphOnce_spoil__ptr(o: AlphOnce*, from: AlphPid, ref: Word, why: Word)
```

Call it as `o->spoil(from, ref, why)`, or `o.spoil(from, ref, why)` on a value.

records a job that ended with no result for reason why, such as ALPH_CRASHED or ALPH_LOST: a
copy sent again is refused with it.

### `AlphOnce_undo__ptr`

```mettle
export fn AlphOnce_undo__ptr(o: AlphOnce*, from: AlphPid, ref: Word)
```

Call it as `o->undo(from, ref)`, or `o.undo(from, ref)` on a value.

forgets a job that had no room, so a copy sent again may run.

## alph/life/life

lives: what happens when an actor ends, with the non-zero return of its handler as the reason.

to a watcher: from is the actor, arg the reason, ref the watch.

```mettle
export const ALPH_ENDED: Word = -7;
```

the reason an actor ends with when an actor tied to it ended with any reason but ALPH_END.

```mettle
export const ALPH_TIED: Word = -35;
```

### `AlphWatch`

```mettle
export struct AlphWatch {
  ref: Word;      // 0 while the slot is free
  watcher: AlphPid;
  target: AlphPid;
  owed: Word;     // the target ended and the watcher's mailbox was full
  reason: Word;
  far: Word;      // made for a watcher on another machine, with its ref
  tie: Word;      // 1: half of a tie, so the target's end ends the watcher
}
```

one watch: who is told when which actor ends.

### `AlphKeep`

```mettle
export struct AlphKeep {
  pid: AlphPid;   // 0 while the slot is free
  reset: fn(rawptr) -> void;
  left: Word;
  restarts: Word;
}
```

one kept actor: how its state is set up again, and its restarts left.

### `AlphLife`

```mettle
export struct AlphLife {
  gate: AlphGate;
  cores: AlphCores*;
  watches: AlphWatch*;
  watch_room: Word;
  keeps: AlphKeep*;
  keep_room: Word;
  refs: Word;
  owed: Word;  // watches whose watcher is still to be told
  // by a hash of pid, the watches and keeps that name it: an actor named by none ends at once
  marks: int32[64];
}
```

the watches and the kept actors of one set of cores.

### `AlphLife_settle__ptr`

```mettle
export fn AlphLife_settle__ptr(l: AlphLife*)
```

Call it as `l->settle()`, or `l.settle()` on a value.

tells every watcher owed word because its mailbox was full. alph calls it whenever something ends
or is watched. nothing calls it when a mailbox empties, so a program that fills them calls it.

### `AlphLife_init__ptr`

```mettle
export fn AlphLife_init__ptr(
  l: AlphLife*,
  cores: AlphCores*,
  watches: AlphWatch*,
  watch_room: Word,
  keeps: AlphKeep*,
  keep_room: Word
)
```

Call it as `l->init(cores, watches, watch_room, keeps, keep_room)`, or `l.init(cores, watches, watch_room, keeps, keep_room)` on a value.

watches holds watch_room watches, keeps holds keep_room keeps. call it after the cores are set up
and before they run.

### `AlphLife_watch__ptr`

```mettle
export fn AlphLife_watch__ptr(
  l: AlphLife*,
  watcher: AlphPid,
  target: AlphPid
) -> Word provides AlphGated
```

Call it as `l->watch(watcher, target)`, or `l.watch(watcher, target)` on a value.

sends watcher ALPH_ENDED when target ends, also when its machine is lost. returns the watch's ref
(above 0), ALPH_GONE when target is already gone, ALPH_FULL when every watch is in use.

### `AlphLife_watch_as__ptr`

```mettle
export fn AlphLife_watch_as__ptr(
  l: AlphLife*,
  watcher: AlphPid,
  target: AlphPid,
  ref: Word
) -> Word provides AlphGated
```

Call it as `l->watch_as(watcher, target, ref)`, or `l.watch_as(watcher, target, ref)` on a value.

a watch for a watcher on another machine, under the ref that machine chose: its door asks for it.
returns ALPH_OK, ALPH_GONE when the target is already gone, ALPH_FULL when every watch is in use.

### `AlphLife_ended_far__ptr`

```mettle
export fn AlphLife_ended_far__ptr(
  l: AlphLife*,
  target: AlphPid,
  ref: Word,
  reason: Word
) provides AlphGated
```

Call it as `l->ended_far(target, ref, reason)`, or `l.ended_far(target, ref, reason)` on a value.

an actor watched on another machine ended there: its door says so.

### `AlphLife_unwatch__ptr`

```mettle
export fn AlphLife_unwatch__ptr(l: AlphLife*, ref: Word) -> Word provides AlphGated
```

Call it as `l->unwatch(ref)`, or `l.unwatch(ref)` on a value.

stops watching. returns ALPH_GONE when the watch is over or its message is on the way.

### `AlphLife_holds__ptr`

```mettle
export fn AlphLife_holds__ptr(l: AlphLife*, ref: Word) -> bool provides AlphGated
```

Call it as `l->holds(ref)`, or `l.holds(ref)` on a value.

whether the watch ref, made here, still waits for its target.

### `AlphLife_tie__ptr`

```mettle
export fn AlphLife_tie__ptr(l: AlphLife*, a: AlphPid, b: AlphPid) -> Word provides AlphGated
```

Call it as `l->tie(a, b)`, or `l.tie(a, b)` on a value.

ties a and b, two actors on these cores: when one ends with any reason but ALPH_END, the other
ends with ALPH_TIED. ALPH_GONE: one is not alive here. ALPH_FULL: two watches are not free.

### `AlphLife_tie_near__ptr`

```mettle
export fn AlphLife_tie_near__ptr(l: AlphLife*, a: AlphPid, b: AlphPid) -> Word provides AlphGated
```

Call it as `l->tie_near(a, b)`, or `l.tie_near(a, b)` on a value.

the half of a tie that ends a, alive here, when b on another machine ends. returns its ref for
b's door, ALPH_OK when a is tied to b already, ALPH_GONE when a is not alive here, or ALPH_FULL.

### `AlphLife_untie_near__ptr`

```mettle
export fn AlphLife_untie_near__ptr(l: AlphLife*, a: AlphPid, b: AlphPid) provides AlphGated
```

Call it as `l->untie_near(a, b)`, or `l.untie_near(a, b)` on a value.

drops a half from AlphLife_tie_near whose ask could not go, unless b's end is on its way.

### `AlphLife_tie_far__ptr`

```mettle
export fn AlphLife_tie_far__ptr(
  l: AlphLife*,
  near: AlphPid,
  far: AlphPid,
  door: AlphPid,
  ref: Word
) -> Word provides AlphGated
```

Call it as `l->tie_far(near, far, door, ref)`, or `l.tie_far(near, far, door, ref)` on a value.

the half of a tie that ends near, alive here, when far on another machine ends, with a watch of
near for door under ref. returns the half's ref, made now or before, or ALPH_GONE or ALPH_FULL.

### `AlphLife_untie__ptr`

```mettle
export fn AlphLife_untie__ptr(l: AlphLife*, a: AlphPid, b: AlphPid) -> Word provides AlphGated
```

Call it as `l->untie(a, b)`, or `l.untie(a, b)` on a value.

unties a and b. ALPH_GONE when they are not tied, or one has ended and the other is being told.

### `AlphLife_keep__ptr`

```mettle
export fn AlphLife_keep__ptr(
  l: AlphLife*,
  pid: AlphPid,
  reset: fn(rawptr) -> void,
  times: Word
) -> Word provides AlphGated
```

Call it as `l->keep(pid, reset, times)`, or `l.keep(pid, reset, times)` on a value.

keeps pid: on a failure reset runs on its state and it goes on with its pid and mail, at most
times times. an end with ALPH_STOPPED is not kept. ALPH_FULL: no keep free. ALPH_GONE: not alive.

### `AlphLife_lost__ptr`

```mettle
export fn AlphLife_lost__ptr(l: AlphLife*, first: Word, count: Word) provides AlphGated
```

Call it as `l->lost(first, count)`, or `l.lost(first, count)` on a value.

a machine was lost: every actor watched on its places ends with ALPH_LOST, and the watches kept
here for its watchers are over. first and count are its places, as a link's ALPH_DOWN gives them.

## alph/sup/sup

supervisors: children started in order, started again by a strategy, stopped in reverse order.

strategies: start again only the child that ended, every child, or it and those after it.

```mettle
export const ALPH_ONE_FOR_ONE: Word = 0;
export const ALPH_ONE_FOR_ALL: Word = 1;
export const ALPH_REST_FOR_ONE: Word = 2;
```

a child is started again whatever its end, only after a failure (any reason but ALPH_END), or
never.

```mettle
export const ALPH_PERMANENT: Word = 0;
export const ALPH_TRANSIENT: Word = 1;
export const ALPH_TEMPORARY: Word = 2;
```

to a child that starts, with its place in the list in arg. a supervisor that gets it starts its
own children, so a supervisor can be another's child.

```mettle
export const ALPH_BEGIN: Word = -31;
```

to a child or a supervisor: end now. a child returns ALPH_END for it, and a supervisor stops its
children in the reverse order first.

```mettle
export const ALPH_QUIT: Word = -32;
```

the reason a supervisor ends with when its children ended more often than it may start them.

```mettle
export const ALPH_GAVE_UP: Word = -33;
```

### `AlphChild`

```mettle
export struct AlphChild {
  handle: fn(AlphActor*, AlphMsg*) -> Word;
  state: rawptr;
  fresh: fn(rawptr) -> void;  // sets state up before each start, or 0
  core: Word;     // the core it starts on, -1 for the one with fewest actors
  restart: Word;  // ALPH_PERMANENT, ALPH_TRANSIENT or ALPH_TEMPORARY
  pid: AlphPid;   // 0 while it is not running
  watch: Word;
  over: Word;     // 1 once it ended for good
  starts: Word;
}
```

one child: what it runs, where, and when it is started again.

### `AlphSup`

```mettle
export struct AlphSup {
  cores: AlphCores*;
  life: AlphLife*;
  time: AlphTime*;  // ends a child that has not ended stop_ms after ALPH_QUIT, or 0 to wait
  children: AlphChild*;
  count: Word;
  strategy: Word;
  most: Word;       // at most 16
  period_ms: Word;
  stop_ms: Word;    // ms a child gets after ALPH_QUIT, except a supervisor, which is waited for
  self: AlphPid;
  phase: Word;
  low: Word;        // the first child stopping and starting again
  at: Word;         // the child being stopped, -1 for none
  turn: Word;       // which stop a late timer is for
  reason: Word;     // what the supervisor ends with once its children are stopped
  stamps: Word[16]; // when the last starts again were, in ms
  stamped: Word;
  restarts: Word;
}
```

a supervisor's state. most and period_ms bound the starts again: more than most within
period_ms ends it with ALPH_GAVE_UP, after its children are stopped.

### `AlphSup_init__ptr`

```mettle
export fn AlphSup_init__ptr(
  s: AlphSup*,
  cores: AlphCores*,
  life: AlphLife*,
  time: AlphTime*,
  children: AlphChild*,
  count: Word,
  strategy: Word
)
```

Call it as `s->init(cores, life, time, children, count, strategy)`, or `s.init(cores, life, time, children, count, strategy)` on a value.

children holds count children with handle, state, fresh, core and restart set. life watches
them: it needs a free watch for each. time may be 0.

### `AlphSup_limit__ptr`

```mettle
export fn AlphSup_limit__ptr(s: AlphSup*, most: Word, period_ms: Word)
```

Call it as `s->limit(most, period_ms)`, or `s.limit(most, period_ms)` on a value.

at most most starts again within period_ms, most from 0 to 16. the default is 3 in 5 seconds.

### `AlphSup_start__ptr`

```mettle
export fn AlphSup_start__ptr(s: AlphSup*, core: Word) -> AlphPid
```

Call it as `s->start(core)`, or `s.start(core)` on a value.

spawns the supervisor on a core and starts its children. returns its pid, or 0 when the core is
full.

### `alph_sup_run`

```mettle
export fn alph_sup_run(a: AlphActor*, m: AlphMsg*) -> Word
```

the supervisor's handler: spawn it with an AlphSup as state, or start it with AlphSup_start.

## alph/heap/heap

memory for each actor, in pages that go back to a pool when the actor ends or fails.

### `AlphHeap`

```mettle
export struct AlphHeap {
  pool: AlphHeaps*;
  first: Word;  // its pages, linked in the pool's table, NONE for none
  last: Word;
  at: Word;     // bytes of the last page in use
  pages: Word;
  most: Word;   // pages it may hold, 0 for no limit
  free: uint8*[24];
}
```

one actor's pages and free blocks.

### `AlphHeaps`

```mettle
export struct AlphHeaps {
  gate: AlphGate;
  heaps: AlphHeap*;
  room: Word;
  used: Word;
  page: Word;     // bytes, a power of two
  links: Word*;   // for each page, the next in its list
  base: uint8*;
  pages: Word;
  spare: Word;    // the first free page, NONE for none
  left: Word;     // free pages
}
```

a pool of pages and the heaps of the actors of the nodes added to it.

### `AlphHeaps_init__ptr`

```mettle
export fn AlphHeaps_init__ptr(
  h: AlphHeaps*,
  heaps: AlphHeap*,
  room: Word,
  memory: uint8*,
  bytes: Word,
  page: Word
)
```

Call it as `h->init(heaps, room, memory, bytes, page)`, or `h.init(heaps, room, memory, bytes, page)` on a value.

memory gives the pages, page bytes each (raised to a power of two, 64 to 128 MB), and heaps
gives room heaps, one for each actor slot of the nodes added.

### `AlphHeaps_add__ptr`

```mettle
export fn AlphHeaps_add__ptr(h: AlphHeaps*, n: AlphNode*) -> bool
```

Call it as `h->add(n)`, or `h.add(n)` on a value.

gives each actor slot of n a heap of its own. false when too few heaps are left or n has both its
clear hooks taken. call it before n runs.

### `AlphHeaps_alloc__ptr`

```mettle
export fn AlphHeaps_alloc__ptr(h: AlphHeaps*, a: AlphActor*, size: Word) -> rawptr
```

Call it as `h->alloc(a, size)`, or `h.alloc(a, size)` on a value.

size bytes for actor a, 16-byte aligned and not zeroed, from its own handler. 0 when size is
more than a page less 16 bytes, its limit is reached or no page is left.

### `AlphHeaps_free__ptr`

```mettle
export fn AlphHeaps_free__ptr(h: AlphHeaps*, a: AlphActor*, p: rawptr)
```

Call it as `h->free(a, p)`, or `h.free(a, p)` on a value.

gives back a block alloc gave actor a, once, from its own handler. its bytes are kept for its
next block of the same size.

### `AlphHeaps_limit__ptr`

```mettle
export fn AlphHeaps_limit__ptr(h: AlphHeaps*, a: AlphActor*, bytes: Word)
```

Call it as `h->limit(a, bytes)`, or `h.limit(a, bytes)` on a value.

the most bytes of pages actor a may hold until it ends, rounded up to pages, or 0 for no limit.
from its own handler.

### `AlphHeaps_held__ptr`

```mettle
export fn AlphHeaps_held__ptr(h: AlphHeaps*, a: AlphActor*) -> Word
```

Call it as `h->held(a)`, or `h.held(a)` on a value.

the bytes of pages actor a holds.

## alph/record/record

the last messages a node ran, read after a failure. needs a port with ALPH_ON_RUN.

### `AlphSeen`

```mettle
export struct AlphSeen {
  to: AlphPid;
  tag: Word;
  from: AlphPid;
  arg: Word;
  ref: Word;
  at: Word;  // by the record's clock, 0 without one
}
```

one message that was run.

### `AlphRecordHead`

```mettle
export struct AlphRecordHead {
  mark: Word;
  room: Word;  // entries held, a power of two
  count: Word;
  place: Word;
  per_ms: Word;  // clock steps in a millisecond, 0 with no clock
  stamp: Word;
  now: Word;  // time at the stamp, in nanoseconds
  spare: Word;
}
```

what a record's memory begins with.

### `AlphRecord`

```mettle
export struct AlphRecord {
  head: AlphRecordHead*;
  seen: AlphSeen*;
  mask: Word;
  clock: fn() -> Word;
}
```

one node's record.

### `AlphRecord_init__ptr`

```mettle
export fn AlphRecord_init__ptr(r: AlphRecord*, memory: uint8*, bytes: Word) -> Word
```

Call it as `r->init(memory, bytes)`, or `r.init(memory, bytes)` on a value.

sets up an empty record in memory of that many bytes. returns the messages it
holds (a power of two, 48 bytes each after the first 64), 0 when none fits.

### `AlphRecord_open__ptr`

```mettle
export fn AlphRecord_open__ptr(r: AlphRecord*, memory: uint8*, bytes: Word) -> Word
```

Call it as `r->open(memory, bytes)`, or `r.open(memory, bytes)` on a value.

reads a record left in memory by an earlier run. returns its messages, or -1
when the memory is not a record.

### `AlphRecord_timed__ptr`

```mettle
export fn AlphRecord_timed__ptr(r: AlphRecord*, clock: fn() -> Word, per_ms: Word)
```

Call it as `r->timed(clock, per_ms)`, or `r.timed(clock, per_ms)` on a value.

stamps every entry with clock(), called once a message. per_ms is its steps in a millisecond.

### `AlphRecord_at__ptr`

```mettle
export fn AlphRecord_at__ptr(r: AlphRecord*, stamp: Word, now: Word)
```

Call it as `r->at(stamp, now)`, or `r.at(stamp, now)` on a value.

says what time it was, in nanoseconds, when the clock read stamp. call it again
when the time is known better.

### `AlphRecord_when__ptr`

```mettle
export fn AlphRecord_when__ptr(r: AlphRecord*, s: AlphSeen*) -> Word
```

Call it as `r->when(s)`, or `r.when(s)` on a value.

when an entry ran, in nanoseconds of the time given with at. needs a clock.

### `AlphRecord_bytes__ptr`

```mettle
export fn AlphRecord_bytes__ptr(r: AlphRecord*) -> Word
```

Call it as `r->bytes()`, or `r.bytes()` on a value.

bytes of memory the record uses, which is where the next record starts.

### `AlphRecord_on__ptr`

```mettle
export fn AlphRecord_on__ptr(r: AlphRecord*, n: AlphNode*)
```

Call it as `r->on(n)`, or `r.on(n)` on a value.

starts recording what a node runs. call it before the node runs. a node has one record.

### `AlphRecord_held__ptr`

```mettle
export fn AlphRecord_held__ptr(r: AlphRecord*) -> Word
```

Call it as `r->held()`, or `r.held()` on a value.

messages the record holds.

### `AlphRecord_count__ptr`

```mettle
export fn AlphRecord_count__ptr(r: AlphRecord*) -> Word
```

Call it as `r->count()`, or `r.count()` on a value.

messages recorded since setup, forgotten ones too.

### `AlphRecord_back__ptr`

```mettle
export fn AlphRecord_back__ptr(r: AlphRecord*, back: Word) -> AlphSeen*
```

Call it as `r->back(back)`, or `r.back(back)` on a value.

the message run back messages before the last (0 is the last). back must be below held.

### `alph_records_init`

```mettle
export fn alph_records_init(r: AlphRecord*, count: Word, memory: uint8*, bytes: Word) -> Word
```

sets up count records one after another in memory, each with the same room.
returns the room, 0 when the memory is too small.

### `alph_records_open`

```mettle
export fn alph_records_open(r: AlphRecord*, most: Word, memory: uint8*, bytes: Word) -> Word
```

reads the records one after another, up to most. returns how many there are.

## alph/record/file

a record in a file that outlives the program (in /dev/shm until a restart), timed in cycles.

### `alph_record_file`

```mettle
export fn alph_record_file(path: cstring, bytes: Word, length: Word*) -> uint8*
```

opens a file as memory, making it when missing. bytes above 0 sets its length, 0 keeps it. puts
the length in *length. returns 0 when the file cannot be opened.

### `alph_record_stamp`

```mettle
export fn alph_record_stamp() -> Word
```

the cpu's cycle count.

### `alph_record_per_ms`

```mettle
export fn alph_record_per_ms() -> Word
```

clock steps in a millisecond, measured over a two millisecond sleep.

## alph/record/show

prints what records hold.

### `alph_record_show`

```mettle
export fn alph_record_show(r: AlphRecord*, records: Word, most: Word)
```

prints the last most messages of up to 64 records, oldest first: microseconds before the last,
actor as place:slot.turn, tag, arg, ref and sender. records with clocks merge in running order.

## alph/name/name

names: a number a program chooses for a pid it wants found, kept in the caller's array.

### `AlphName`

```mettle
export struct AlphName {
  name: Word;
  pid: AlphPid;  // 0 while the slot is free
}
```

one name and the pid behind it.

### `AlphNames`

```mettle
export struct AlphNames {
  gate: AlphGate;
  slots: AlphName*;
  room: Word;
}
```

the names of one machine.

### `AlphNames_init__ptr`

```mettle
export fn AlphNames_init__ptr(n: AlphNames*, slots: AlphName*, room: Word)
```

Call it as `n->init(slots, room)`, or `n.init(slots, room)` on a value.

slots holds room names.

### `AlphNames_set__ptr`

```mettle
export fn AlphNames_set__ptr(n: AlphNames*, name: Word, pid: AlphPid) -> Word provides AlphGated
```

Call it as `n->set(name, pid)`, or `n.set(name, pid)` on a value.

gives a pid a name, or moves the name to another pid. returns ALPH_FULL when
every name is in use.

### `AlphNames_get__ptr`

```mettle
export fn AlphNames_get__ptr(n: AlphNames*, name: Word) -> AlphPid provides AlphGated
```

Call it as `n->get(name)`, or `n.get(name)` on a value.

the pid with this name, or 0.

### `AlphNames_forget__ptr`

```mettle
export fn AlphNames_forget__ptr(n: AlphNames*, name: Word) provides AlphGated
```

Call it as `n->forget(name)`, or `n.forget(name)` on a value.

takes a name away. it is not taken away when its actor ends: sends to it are
then refused as for any gone actor.

## alph/group/group

groups: sets of pids under numbers a program picks, in the caller's array, sent to with one call.

### `AlphMember`

```mettle
export struct AlphMember {
  group: Word;
  pid: AlphPid;  // 0 while the slot is free
}
```

one pid in one group.

### `AlphGroups`

```mettle
export struct AlphGroups {
  gate: AlphGate;
  slots: AlphMember*;
  room: Word;
}
```

the groups of one machine.

### `AlphGroups_init__ptr`

```mettle
export fn AlphGroups_init__ptr(g: AlphGroups*, slots: AlphMember*, room: Word)
```

Call it as `g->init(slots, room)`, or `g.init(slots, room)` on a value.

slots holds room members, counted over all groups.

### `AlphGroups_join__ptr`

```mettle
export fn AlphGroups_join__ptr(
  g: AlphGroups*,
  group: Word,
  pid: AlphPid
) -> Word provides AlphGated
```

Call it as `g->join(group, pid)`, or `g.join(group, pid)` on a value.

puts pid in group, once however often it joins. ALPH_FULL when every slot is in use, ALPH_GONE
for pid 0.

### `AlphGroups_leave__ptr`

```mettle
export fn AlphGroups_leave__ptr(g: AlphGroups*, group: Word, pid: AlphPid) provides AlphGated
```

Call it as `g->leave(group, pid)`, or `g.leave(group, pid)` on a value.

takes pid out of group.

### `AlphGroups_leave_all__ptr`

```mettle
export fn AlphGroups_leave_all__ptr(g: AlphGroups*, pid: AlphPid) provides AlphGated
```

Call it as `g->leave_all(pid)`, or `g.leave_all(pid)` on a value.

takes pid out of every group.

### `AlphGroups_members__ptr`

```mettle
export fn AlphGroups_members__ptr(
  g: AlphGroups*,
  group: Word,
  pids: AlphPid*,
  room: Word
) -> Word provides AlphGated
```

Call it as `g->members(group, pids, room)`, or `g.members(group, pids, room)` on a value.

how many pids are in group, the first room of them copied to pids. an actor that ended stays
until a send finds it gone.

### `AlphGroups_send__ptr`

```mettle
export fn AlphGroups_send__ptr(
  g: AlphGroups*,
  a: AlphActor*,
  group: Word,
  tag: Word,
  arg: Word
) -> Word provides AlphGated
```

Call it as `g->send(a, group, tag, arg)`, or `g.send(a, group, tag, arg)` on a value.

sends from a to each member of group and returns how many took it. a member found gone leaves
the group, and one that joins or leaves during the send may miss it.

## alph/table/table

a table of words to words in the caller's groups: any thread reads it without a lock.

### `AlphTablePair`

```mettle
export struct AlphTablePair {
  key: Word;
  value: Word;
}
```

a key and its value, in one slot.

### `AlphTableGroup`

```mettle
export struct AlphTableGroup {
  seq: int32;  // odd while a writer changes the group
  unused: int32;
  ctrl: uint64;
  pairs: AlphTablePair[8];
}
```

a group of eight slots: ctrl holds a byte for each, the first slot's in its lowest byte.

### `AlphTable`

```mettle
export struct AlphTable {
  groups: AlphTableGroup*;
  mask: Word;    // the count of groups, a power of two, less 1
  moves: int32;  // odd while a writer moves a key nearer its start, and 2 more after each move
  unused: int32;
  apart: Word[8];  // puts the gate writers take on another cache line than what readers read
  gate: AlphGate;
  used: Word;    // slots that hold a key or are GONE
  most: Word;
  live: Word;
}
```

a table over the caller's groups.

### `AlphTable_init__ptr`

```mettle
export fn AlphTable_init__ptr(t: AlphTable*, groups: AlphTableGroup*, count: Word)
```

Call it as `t->init(groups, count)`, or `t.init(groups, count)` on a value.

groups holds count groups of 8 slots, count at least 1. 7 slots in 8 may hold keys. a count that
is not a power of two is cut to one.

### `AlphTable_get__ptr`

```mettle
export fn AlphTable_get__ptr(t: AlphTable*, key: Word, value: Word*) -> bool
```

Call it as `t->get(key, value)`, or `t.get(key, value)` on a value.

reads the value under key into value, or returns false when key is not there. a value a writer
changes meanwhile is read whole, before the change or after it.

### `AlphTable_put__ptr`

```mettle
export fn AlphTable_put__ptr(t: AlphTable*, key: Word, value: Word) -> Word provides AlphGated
```

Call it as `t->put(key, value)`, or `t.put(key, value)` on a value.

puts value under key, in place of the value there. ALPH_FULL when keys fill 7 slots in 8, or 27
in 32 when the slots of keys taken fill the rest.

### `AlphTable_take__ptr`

```mettle
export fn AlphTable_take__ptr(t: AlphTable*, key: Word) -> bool provides AlphGated
```

Call it as `t->take(key)`, or `t.take(key)` on a value.

takes key and its value out. false when key was not there.

### `AlphTable_count__ptr`

```mettle
export fn AlphTable_count__ptr(t: AlphTable*) -> Word
```

Call it as `t->count()`, or `t.count()` on a value.

how many keys the table holds.

## alph/door/door

the door: a machine's first actor, at a pid every machine can compute.

### `AlphDoor`

```mettle
export struct AlphDoor {
  cores: AlphCores*;
  link: AlphLink*;
  names: AlphNames*;
  life: AlphLife*;
  pid: AlphPid;
  tell: AlphPid;  // the actor told of machines coming and going, 0 for none
  // answers the link refused because too much waited for the asker's machine, sent on ALPH_ROOM
  owed_to: AlphPid[8];
  owed: AlphMsg[8];
  owed_count: Word;
}
```

a machine's door and the layers it answers from.

### `AlphDoor_init__ptr`

```mettle
export fn AlphDoor_init__ptr(
  d: AlphDoor*,
  cores: AlphCores*,
  link: AlphLink*,
  names: AlphNames*,
  life: AlphLife*
) -> AlphPid
```

Call it as `d->init(cores, link, names, life)`, or `d.init(cores, link, names, life)` on a value.

must be the first actor spawned on cores, after link, names and life are set up and before link
starts. returns its pid, or 0 when it was not first.

### `AlphDoor_tell__ptr`

```mettle
export fn AlphDoor_tell__ptr(d: AlphDoor*, pid: AlphPid)
```

Call it as `d->tell(pid)`, or `d.tell(pid)` on a value.

pid is sent ALPH_UP and ALPH_DOWN as machines come and go.

### `AlphDoor_find__ptr`

```mettle
export fn AlphDoor_find__ptr(d: AlphDoor*, a: AlphActor*, place: Word, name: Word) -> Word
```

Call it as `d->find(a, place, name)`, or `d.find(a, place, name)` on a value.

asks the machine holding place for the pid behind name. ALPH_HERE answers under the returned
ref, arg 0 for no such name. returns ALPH_GONE when the place is unreachable.

### `AlphDoor_tie__ptr`

```mettle
export fn AlphDoor_tie__ptr(d: AlphDoor*, a: AlphPid, b: AlphPid) -> Word
```

Call it as `d->tie(a, b)`, or `d.tie(a, b)` on a value.

ties a, an actor here, to b on any machine, as AlphLife_tie does. a tie across machines also ends
either actor with ALPH_TIED when the other's machine is lost or cannot keep the tie.

### `AlphDoor_watch__ptr`

```mettle
export fn AlphDoor_watch__ptr(d: AlphDoor*, watcher: AlphPid, target: AlphPid) -> Word
```

Call it as `d->watch(watcher, target)`, or `d.watch(watcher, target)` on a value.

sends watcher ALPH_ENDED when target ends, on any machine. returns the ref, ALPH_FULL when no
watch or way is free, ALPH_GONE when unreachable. actors of a lost machine end with ALPH_LOST.

## alph/door/words

what is said to a door and what it says back, apart from the door so a small board can answer.

to a door: arg is a name. from a door: arg is the pid with that name, or 0, sent as from that
actor.

```mettle
export const ALPH_WHERE: Word = -10;
export const ALPH_HERE: Word = -11;
```

### `alph_door_of`

```mettle
export fn alph_door_of(first: Word) -> AlphPid
```

the pid of the door on the machine whose places start at first.

## alph/link/link

links: other machines as places. each message is sent until it arrives, once and in order.

to the watcher: arg is the first place of a machine that is reachable.

```mettle
export const ALPH_UP: Word = -4;
```

to the watcher: arg is the first place of a machine that is lost.

```mettle
export const ALPH_DOWN: Word = -5;
```

to the actor set by on_room: arg is the first place of a machine that has room again for what
it refused because too much waited for its word, or -1 when parcels are free again.

```mettle
export const ALPH_ROOM: Word = -30;
```

the most bytes one message can carry.

```mettle
export const ALPH_PARCEL_BYTES: Word = 1024;
```

the most a datagram holds before it is sealed.

```mettle
export const ALPH_DATAGRAM: int64 = 1104;
export const ALPH_BIG: Word = -25;  // more bytes than a long buffer holds
```

### `AlphParcel`

```mettle
export struct AlphParcel {
  count: Word;
  used: Word;
  bytes: uint8[1024];
  word: Word;   // a word that came with the bytes (send_with), 0 for none
}
```

bytes that travel with a message.

### `AlphLong`

```mettle
export struct AlphLong {
  count: Word;
  room: Word;
  used: Word;
  bytes: uint8*;
  to: AlphPid;
  from: AlphPid;
  tag: Word;
  ref: Word;
  at: Word;
  next: AlphLong*;
  // a word that goes with the bytes: set it before send_long.
  word: Word;
}
```

the bytes of a long message, and while it is on its way out, the message.

### `AlphParked`

```mettle
export struct AlphParked {
  to: AlphPid;
  core: Word;
  bytes: Word;
  m: AlphMsg;
}
```

a message taken for an actor whose mailbox was full. bytes: 1 when arg is a parcel, 2 a long.

### `AlphPeer`

```mettle
export struct AlphPeer {
  first: Word;
  count: Word;
  // places reached through it, such as a board on its serial line.
  more_first: Word;
  more_count: Word;
  ip: uint32;
  port: int64;
  out: AlphWire;  // a socket aimed at it alone: fd -1 for none
  roams: Word;  // 1 once a sealed link learned it moved: sent to from the port
  life: uint32;  // which run of that machine this is, 0 before it is heard
  alive: Word;
  told: Word;
  told_life: uint32;
  seen: Word;
  heard_at: Word;  // when its latest datagram came, in ns
  gate: AlphGate;     // the rest is shared by senders and the link's thread
  sent: uint32;
  acked: uint32;
  // on a sealed link: the count of the last datagram taken from it, and when the latest run of it
  // ever heard began, so nothing recorded can be replayed.
  heard: Word;
  newest: Word;
  recent: uint64;  // bit n: datagram heard - n was taken, so one out of order is taken once
  got: uint32;
  owed: Word;
  owed_at: Word;  // when the oldest message owed an ack came, in ns
  waiting_since: Word;  // in ns
  // the last message put on the wire: later ones are held back for a moment.
  wired: uint32;
  // the message last said to be missing: said once, then left to the sender's clock.
  missed: uint32;
  // when, in ns, to send again what found a mailbox full, 0 for not waiting.
  hurry: Word;
  hurry_wait: Word;
  // the message refused as its actor has no room, and since when. shedding: the actor, plus 1, that
  // refused that long with mail parked here, its mail from here dropped until it takes one.
  stuck: uint32;
  stuck_at: Word;
  shedding: Word;
  refused: Word;  // a send found too much waiting: on_room's actor is told when there is room
  again_ns: Word;
  // the round trip, smoothed, and its spread, in ns: 0 until one is timed. rto is what again_ns
  // starts at. the message timed is numbered timed, 0 for none, and went out at timed_at.
  rtt: Word;
  rtt_var: Word;
  rto: Word;
  timed: uint32;
  timed_at: Word;
  // messages that may be on the wire past the last acked (RFC 5681). high is the last ever put on
  // the wire, recover the last out at the latest loss.
  cwnd: Word;
  ssthresh: Word;
  grown: Word;
  high: uint32;
  recover: uint32;
  // which of the 63 messages after acked + 1 the peer said it holds, a bit each (RFC 2018).
  sacked: uint64;
  // the last message the peer said it has room for. to it: the room last said, and the last
  // message taken from it then.
  edge: uint32;
  room_said: uint32;
  got_said: uint32;
  // the messages it has not yet said it has, with the bytes of those that carry any (a piece's
  // bytes, or the long buffer to give back for the mail that ends a long message).
  window: AlphPacket[1024];
  held: AlphParcel*[1024];
  part: uint8*[1024];
  ends: AlphLong*[1024];
  // what the window's BARE mail leaves out, and the last of them: run changes once that one is
  // acked.
  run: AlphPacket;
  run_last: uint32;
  longs: AlphLong*;
  longs_last: AlphLong*;
  filling: AlphLong*;
  // one is arriving that cannot be taken: its bytes are dropped.
  skipping: Word;
  // messages from it that came before the next one to take, with their bytes, kept so only what is
  // missing is sent again. kind 0 for none. taking: the bytes of the one being taken.
  early: AlphPacket[1024];
  early_bytes: AlphParcel*[1024];
  early_count: Word;
  taking: AlphParcel*;
  // what a send to it builds its datagrams in, inside its gate: one in plain, several in batch.
  plain: int64[138];
  batch: uint8[BATCH_BYTES];
}
```

another machine: its places, its address, and how far messages to and from it have got.

### `AlphStage`

```mettle
export struct AlphStage {
  tail: int32;
  head: int32;
  took: int32;
  waiting: int32;    // not 0 while the node owes a drain: its gate reads it
  waiting_at: Word;  // when the first of them came, in ns
  link: AlphLink*;
  place: Word;       // where the last mail went, and its peer
  peer: AlphPeer*;
  to: AlphPid*;      // STAGE of each, in the link
  m: AlphMsg*;
  noticed: Word;     // when the link's thread left a few of them for more to join, in ns, or 0
  // the node's far hook, which alph_link_node_far stands in for while the link is open
  far: fn(AlphNode*, AlphPid, AlphMsg*) -> Word;
}
```

mail a node's own thread sent to other machines, kept until the node next looks for mail. the
node writes at tail, a drain takes from head while it holds took. both run 0 to 2 * STAGE.

### `AlphLink`

```mettle
export struct AlphLink {
  wire: AlphWire;
  cores: AlphCores*;
  peers: AlphPeer*;
  room: Word;
  count: Word;
  life: uint32;   // this run: the low half of born, never 0
  born: Word;     // when this run began, in milliseconds
  watcher: AlphPid;
  roomer: AlphPid;
  thread: int64;
  stopping: int32;
  port: int64;    // the port the wire is open on, 0 when it is not
  resent: Word;
  stalled: Word;  // times mail ready to go waited for a peer to say it has room
  garbled: Word;  // datagrams heard with bytes that read as no record of a link's
  // for tests: one in so many messages is not sent the first time.
  lose: Word;
  lost: Word;
  deaf: Word;     // for tests: hears nothing while this is set
  // a sealed link: seal makes a datagram for the machine whose first place is given, open reverses
  // it and says who sent it and which datagram, or -1 for one the seal kept. set by src/seal.
  seal: fn(rawptr, Word, uint8*, uint8*, int64) -> int64;
  open: fn(rawptr, uint8*, uint8*, int64, uint32*, Word*, Word*) -> int64;
  sealer: rawptr;
  // whether the seal holds a key for the machine whose first place is given,
  // 0 for any. a beacon from a machine with none is not heard.
  known: fn(rawptr, Word) -> bool;
  // where the datagram being opened came from.
  // tags whose mail carries bytes: plain mail from a peer with one of them is refused
  carries: Word[16];
  carried: Word;
  from_ip: uint32;
  from_port: int64;
  // beacons: this machine's address said on a shared port once a second, and others' heard there.
  // find is told of a new machine until it returns true. with no find the link adds it.
  beacon: AlphWire;
  beacon_port: int64;
  beacon_ip: uint32;
  beacon_at: Word;
  find: fn(rawptr, Word, Word, uint32, int64) -> bool;
  finder: rawptr;
  told_of: Word[32];
  told_count: Word;
  refused: Word;
  // messages left to be sent again because their actor had no room, messages that waited here for
  // room, and messages dropped after half a second with no room and none here.
  full: Word;
  waited: Word;
  shed: Word;
  shedding: Word;  // 1 while a peer sheds an actor's mail
  // what waits here for room, oldest first, and when it is next tried.
  parked: AlphParked[1024];
  parked_count: Word;
  parked_mask: uint64;  // a bit for each actor with mail parked, by its pid's low six bits
  parked_try: Word;
  parked_since: Word;  // when the oldest parked message came, in ns
  parked_wait: Word;
  // mail for a place that is neither on these cores nor a peer's goes to beyond
  // if it is set (a board on a serial line).
  beyond: fn(AlphLink*, AlphPid, AlphMsg*) -> Word;
  beyond_ctx: rawptr;
  parcels: AlphParcel*;
  parcel_room: Word;
  parcel_free: Word;
  parcel_next: Word;
  parcel_gate: AlphGate;
  starved: Word;  // a send found no parcel free: on_room's actor is told when one is
  longs: AlphLong*;
  long_room: Word;
  skipped: Word;
  // short mail each core's thread sends waits here, to go several to a datagram.
  stages: AlphStage[16];
  staged_to: AlphPid[8192];
  staged_m: AlphMsg[8192];
  shared: Word;
  // messages kept here that came early, and how many were taken from there in all.
  early: Word;
  kept: Word;
  beat_at: Word;  // in ms
  chase_at: Word;
  // with start_on: the node that runs the link, what wakes it and when it last looked while busy.
  // turning is 1 while it runs a pass.
  on: AlphNode*;
  rouser: int64;
  peeked: Word;
  turning: int32;
  // with gathers, the kernel may join a sender's datagrams and a read takes them into joined.
  gathers: bool;
  joined: int64[8192];
}
```

this machine's link to the others. a peer quiet for half a second is down:
sends to it return ALPH_GONE and the watcher is told.

### `AlphLink_release__ptr`

```mettle
export fn AlphLink_release__ptr(l: AlphLink*, parcel: AlphParcel*)
```

Call it as `l->release(parcel)`, or `l.release(parcel)` on a value.

gives a parcel back to the pool. the actor it was sent to calls this on its own machine's link
when it has read it. a machine whose actors keep every parcel takes no more bytes.

### `AlphLink_free__ptr`

```mettle
export fn AlphLink_free__ptr(l: AlphLink*, buffer: AlphLong*)
```

Call it as `l->free(buffer)`, or `l.free(buffer)` on a value.

gives a long buffer back to the pool. the actor a long message was sent to calls it when it has
read the bytes, and so does a program that took a buffer (long) and did not send it.

### `AlphLink_flush__ptr`

```mettle
export fn AlphLink_flush__ptr(l: AlphLink*) provides AlphGated
```

Call it as `l->flush()`, or `l.flush()` on a value.

sends what is held back for every peer. a node calls it when it next looks for mail, the link's
thread within a few ms. a handler that runs long calls it to get its sends out before it returns.

### `AlphLink_moved__ptr`

```mettle
export fn AlphLink_moved__ptr(l: AlphLink*, place: Word, ip: uint32, port: int64)
```

Call it as `l->moved(place, ip, port)`, or `l.moved(place, ip, port)` on a value.

a machine whose beat or handshake opened under its key sent it from ip and port: what it sends
next goes there, on a sealed link from the port. call it only on the link's own thread.

### `AlphLink_beacon__ptr`

```mettle
export fn AlphLink_beacon__ptr(l: AlphLink*, port: int64, ip: uint32) -> Word
```

Call it as `l->beacon(port, ip)`, or `l.beacon(port, ip)` on a value.

announces this machine once a second to ip (255.255.255.255 for the lan, 127.255.255.255 for this
machine) on port, and learns others' there. call it before start. ALPH_GONE if the port is taken.

### `AlphLink_carries__ptr`

```mettle
export fn AlphLink_carries__ptr(l: AlphLink*, tag: Word) -> Word
```

Call it as `l->carries(tag)`, or `l.carries(tag)` on a value.

mail with tag carries bytes, its arg a parcel or long buffer: plain mail with it from a peer is
refused. ALPH_FULL past 16 tags.

### `AlphLink_init__ptr`

```mettle
export fn AlphLink_init__ptr(
  l: AlphLink*,
  cores: AlphCores*,
  first: Word,
  peers: AlphPeer*,
  room: Word
)
```

Call it as `l->init(cores, first, peers, room)`, or `l.init(cores, first, peers, room)` on a value.

makes the cores one machine among several. its places start at first. peers
holds room peers. call it before the first spawn.

### `AlphLink_peer__ptr`

```mettle
export fn AlphLink_peer__ptr(
  l: AlphLink*,
  first: Word,
  count: Word,
  ip: uint32,
  port: int64
) -> Word
```

Call it as `l->peer(first, count, ip, port)`, or `l.peer(first, count, ip, port)` on a value.

another machine: where its places start, how many it has, and where it
listens. returns ALPH_FULL when there is no room.

### `AlphLink_parcels__ptr`

```mettle
export fn AlphLink_parcels__ptr(l: AlphLink*, parcels: AlphParcel*, room: Word)
```

Call it as `l->parcels(parcels, room)`, or `l.parcels(parcels, room)` on a value.

gives the link its parcels: room of them. without any, no message can carry
bytes. call it before start.

### `AlphLink_send_bytes__ptr`

```mettle
export fn AlphLink_send_bytes__ptr(
  l: AlphLink*,
  from: AlphPid,
  to: AlphPid,
  tag: Word,
  ref: Word,
  bytes: uint8*,
  count: Word
) -> Word
```

Call it as `l->send_bytes(from, to, tag, ref, bytes, count)`, or `l.send_bytes(from, to, tag, ref, bytes, count)` on a value.

sends a message with up to ALPH_PARCEL_BYTES bytes as a parcel in arg, to give back with release.
ALPH_FULL: no parcel free or too much waits. ALPH_GONE: unreachable actor or too many bytes.

### `AlphLink_longs__ptr`

```mettle
export fn AlphLink_longs__ptr(
  l: AlphLink*,
  longs: AlphLong*,
  room: Word,
  memory: uint8*,
  each: Word
)
```

Call it as `l->longs(longs, room, memory, each)`, or `l.longs(longs, room, memory, each)` on a value.

gives the link its long buffers: room of them, each of `each` bytes, in `memory`, which must hold
room times each. without any, nothing over ALPH_PARCEL_BYTES is carried. call it before start.

### `AlphLink_long__ptr`

```mettle
export fn AlphLink_long__ptr(l: AlphLink*) -> AlphLong*
```

Call it as `l->long()`, or `l.long()` on a value.

a long buffer to fill for send_long, or 0 when too few are free (half are kept for arrivals). put
the bytes in ->bytes, up to ->room, and how many in ->count. free it if it is not sent.

### `AlphLink_send_long__ptr`

```mettle
export fn AlphLink_send_long__ptr(
  l: AlphLink*,
  from: AlphPid,
  to: AlphPid,
  tag: Word,
  ref: Word,
  buffer: AlphLong*
) -> Word provides AlphGated
```

Call it as `l->send_long(from, to, tag, ref, buffer)`, or `l.send_long(from, to, tag, ref, buffer)` on a value.

sends a long buffer to a far actor, which gets its own in arg (0 if none fits). the link owns it
after ALPH_OK, and a later short message may pass it. ALPH_GONE: unreachable, or count past room.

### `AlphLink_send_much__ptr`

```mettle
export fn AlphLink_send_much__ptr(
  l: AlphLink*,
  from: AlphPid,
  to: AlphPid,
  tag: Word,
  ref: Word,
  bytes: uint8*,
  count: Word
) -> Word
```

Call it as `l->send_much(from, to, tag, ref, bytes, count)`, or `l.send_much(from, to, tag, ref, bytes, count)` on a value.

sends a message with any number of bytes: in a parcel when they fit, else copied into a long
buffer. returns as send_bytes does, and ALPH_BIG when no long buffer here holds them.

### `AlphLink_send_with__ptr`

```mettle
export fn AlphLink_send_with__ptr(
  l: AlphLink*,
  from: AlphPid,
  to: AlphPid,
  tag: Word,
  ref: Word,
  word: Word,
  bytes: uint8*,
  count: Word
) -> Word
```

Call it as `l->send_with(from, to, tag, ref, word, bytes, count)`, or `l.send_with(from, to, tag, ref, word, bytes, count)` on a value.

as send_much, with a word the actor reads from the parcel's or the long buffer's ->word.

### `AlphLink_through__ptr`

```mettle
export fn AlphLink_through__ptr(l: AlphLink*, peer: Word, first: Word, count: Word) -> Word
```

Call it as `l->through(peer, first, count)`, or `l.through(peer, first, count)` on a value.

says that places first, first + 1, ... are reached through the peer whose places start at peer (a
board on its serial line). returns ALPH_GONE when there is no such peer.

### `AlphLink_watch__ptr`

```mettle
export fn AlphLink_watch__ptr(l: AlphLink*, pid: AlphPid)
```

Call it as `l->watch(pid)`, or `l.watch(pid)` on a value.

the actor told on ALPH_UP and ALPH_DOWN. set it before start.

### `AlphLink_on_room__ptr`

```mettle
export fn AlphLink_on_room__ptr(l: AlphLink*, pid: AlphPid)
```

Call it as `l->on_room(pid)`, or `l.on_room(pid)` on a value.

the actor told ALPH_ROOM. set it before start.

### `AlphLink_start__ptr`

```mettle
export fn AlphLink_start__ptr(l: AlphLink*, port: int64) -> Word
```

Call it as `l->start(port)`, or `l.start(port)` on a value.

listens on a port and starts telling the peers this machine is alive. add the peers first.
returns ALPH_GONE when the port cannot be had, or the link ran on a core and is not closed.

### `AlphLink_start_on__ptr`

```mettle
export fn AlphLink_start_on__ptr(l: AlphLink*, port: int64, core: Word) -> Word
```

Call it as `l->start_on(port, core)`, or `l.start_on(port, core)` on a value.

as start, but core runs the link between its actors, with no thread of its own. call it before
the cores run. ALPH_GONE: the port is taken, the link runs, or the core has a poll of its own.

### `AlphLink_first_of__ptr`

```mettle
export fn AlphLink_first_of__ptr(l: AlphLink*, place: Word) -> Word
```

Call it as `l->first_of(place)`, or `l.first_of(place)` on a value.

the first place of the machine a place is on, this machine included, or -1
when no machine has it.

### `AlphLink_count_of__ptr`

```mettle
export fn AlphLink_count_of__ptr(l: AlphLink*, first: Word) -> Word
```

Call it as `l->count_of(first)`, or `l.count_of(first)` on a value.

how many places the machine starting at first has, 0 when there is none.

### `AlphLink_down__ptr`

```mettle
export fn AlphLink_down__ptr(l: AlphLink*, place: Word) -> bool
```

Call it as `l->down(place)`, or `l.down(place)` on a value.

whether place is on a known machine that is down now.

### `AlphLink_reaches__ptr`

```mettle
export fn AlphLink_reaches__ptr(l: AlphLink*, place: Word) -> bool
```

Call it as `l->reaches(place)`, or `l.reaches(place)` on a value.

whether a place on another machine is reachable.

### `AlphLink_stop__ptr`

```mettle
export fn AlphLink_stop__ptr(l: AlphLink*)
```

Call it as `l->stop()`, or `l.stop()` on a value.

goes quiet: peers see this machine down half a second later. the port stays
open, as an actor may be mid-send. start uses it again, close gives it up.

### `AlphLink_close__ptr`

```mettle
export fn AlphLink_close__ptr(l: AlphLink*)
```

Call it as `l->close()`, or `l.close()` on a value.

gives the port up. call it only after stop, with the cores stopped too.

## alph/seal/seal

a link that only holders of one key can read or speak on: xchacha20-poly1305 on each datagram.

### `AlphSeal`

```mettle
export struct AlphSeal {
  key: CrKey32;
  salt: uint8[4];
  link: AlphLink*;
  lock: int32;
  count: int64;
}
```

a sealed link's key (32 bytes, the same on every machine) and its count of datagrams sent. any
holder can speak as any machine. sizes, timing and who talks to whom are visible.

### `AlphSeal_init__ptr`

```mettle
export fn AlphSeal_init__ptr(s: AlphSeal*, link: AlphLink*, key: uint8*) -> Word
```

Call it as `s->init(link, key)`, or `s.init(link, key)` on a value.

seals a link with a 32 byte key. call it once, between the link's init and start. returns
ALPH_GONE when the link is sealed already or the system gave no random bytes.

### `AlphSeal_make__ptr`

```mettle
export fn AlphSeal_make__ptr(
  s: AlphSeal*,
  to: Word,
  out: uint8*,
  plain: uint8*,
  count: int64
) -> int64
```

Call it as `s->make(to, out, plain, count)`, or `s.make(to, out, plain, count)` on a value.

a datagram sealed as this machine would seal it for the machine whose places start at to, for
tests.

## alph/seal/pairs

seals with a key per machine: each pair agrees its keys in a noise kk handshake on first send.

### `AlphPair`

```mettle
export struct AlphPair {
  first: Word;
  public: CrX25519Public;
  ss: CrX25519Shared;
  ready: Word;
  send: CrKey32;
  recv: CrKey32;
  // a responder's keys, used once a datagram under them shows the initiator holds them too.
  next: Word;
  next_send: CrKey32;
  next_recv: CrKey32;
  // what recv was before the last handshake, tried until a datagram opens under recv.
  last: Word;
  last_recv: CrKey32;
  had: Word;  // recv holds keys agreed before
  spoilt: Word;  // when a hello from it last failed to open
  asking: Word;
  asked: Word;
  ck: uint8[32];
  h: uint8[32];
  e_sk: CrX25519Secret;
  e_pk: CrX25519Public;
  stamp: Word;
  // when a datagram from it last opened, and how many have not since.
  heard: Word;
  missed: Word;
  // aes-gcm under send, recv and last_recv: a seal takes it where both cpus have aes. gen counts
  // its set ups. gcm: the other machine said its cpu opens aes-gcm.
  gcm: Word;
  gen: int32;
  send_aes: CrAesGcm;
  recv_aes: CrAesGcm;
  last_aes: CrAesGcm;
}
```

one other machine, known by its first place and its public key.

### `AlphSealPairs`

```mettle
export struct AlphSealPairs {
  link: AlphLink*;
  s_sk: CrX25519Secret;
  s_pk: CrX25519Public;
  pairs: AlphPair*;
  room: Word;
  count: Word;
  salt: uint8[4];
  lock: int32;
  sealed: int64;
  refused: Word;
  opens: int64;  // AES_OPENS when this cpu has aes, else 0
}
```

a link sealed with a key per machine: this machine's keys and a pair for each peer.

### `AlphSealPairs_init__ptr`

```mettle
export fn AlphSealPairs_init__ptr(
  p: AlphSealPairs*,
  link: AlphLink*,
  secret: uint8*,
  pairs: AlphPair*,
  room: Word
) -> Word
```

Call it as `p->init(link, secret, pairs, room)`, or `p.init(link, secret, pairs, room)` on a value.

seals a link with this machine's 32 byte secret key. pairs has room for that many machines, each
given with add. call it between the link's init and start. ALPH_GONE if sealed or the key fails.

### `AlphSealPairs_add__ptr`

```mettle
export fn AlphSealPairs_add__ptr(p: AlphSealPairs*, first: Word, public: uint8*) -> Word
```

Call it as `p->add(first, public)`, or `p.add(first, public)` on a value.

the machine whose places start at first holds the secret key of this 32 byte
public key. ALPH_FULL when there is no room, ALPH_GONE for a bad key.

### `AlphSealPairs_public__ptr`

```mettle
export fn AlphSealPairs_public__ptr(p: AlphSealPairs*, out: uint8*)
```

Call it as `p->public(out)`, or `p.public(out)` on a value.

this machine's public key, 32 bytes, for the others' add.

### `alph_seal_public`

```mettle
export fn alph_seal_public(secret: uint8*, out: uint8*) -> Word
```

a public key for a secret key, both 32 bytes. ALPH_GONE when it fails.

## alph/poll/poll

a socket or other descriptor sends a message when it is ready (epoll on linux).

ready bits: ALPH_READ (or the other side closed), ALPH_WRITE, ALPH_ERROR (the
descriptor failed). ALPH_READ_WRITE asks for both: ALPH_READ | ALPH_WRITE is an int64.

```mettle
export const ALPH_READ: Word = 1;
export const ALPH_WRITE: Word = 2;
export const ALPH_READ_WRITE: Word = 3;
export const ALPH_ERROR: Word = 4;
```

### `AlphEar`

```mettle
export struct AlphEar {
  fd: int64;  // -1 while the slot is free
  to: AlphPid;
  tag: Word;
  owed: Word;  // what was ready when its actor had no room for the word
  // goes up each time the slot is given to a descriptor or taken back
  turn: uint32;
  // the next ear with word owed, -1 for the last, -2 when this one is not among them
  after: int32;
}
```

one descriptor someone asked about. its ear is the one with its own number if
that is free (constant time), else any free ear, found by search.

### `AlphPoll`

```mettle
export struct AlphPoll {
  gate: AlphGate;
  node: AlphNode*;
  ears: AlphEar*;
  room: Word;
  epoll: int64;
  thread: int64;
  stopping: int32;
  born: Word;  // ears set up so far: the ones from here on were never used
  strays: Word;  // ears that hold a descriptor other than their own number
  // the first and last ear with word owed, -1 for none
  owing: int32;
  owing_last: int32;
  own: Word;
  rouser: int64;
  got: int64;  // events the node's sleep or look ended with, not yet told
  look: int32;  // a busy node's gather asks for a look outside the gate
  events: AlphEpollEvent[256];
}
```

the descriptors one node is waiting on.

### `AlphPoll_init__ptr`

```mettle
export fn AlphPoll_init__ptr(
  p: AlphPoll*,
  node: AlphNode*,
  ears: AlphEar*,
  room: Word
) -> Word provides AlphGated
```

Call it as `p->init(node, ears, room)`, or `p.init(node, ears, room)` on a value.

ears holds room ears, one for each descriptor asked about at a time. a thread that sleeps in the
kernel sends the messages through node. returns ALPH_GONE when the kernel gave no epoll.

### `AlphPoll_init_wide__ptr`

```mettle
export fn AlphPoll_init_wide__ptr(
  p: AlphPoll*,
  node: AlphNode*,
  ears: AlphEar*,
  room: Word
) -> Word
```

Call it as `p->init_wide(node, ears, room)`, or `p.init_wide(node, ears, room)` on a value.

as init, for a great many descriptors: an ear is set up when first reached, so
the array costs memory only as far as the descriptors go.

### `AlphPoll_init_own__ptr`

```mettle
export fn AlphPoll_init_own__ptr(
  p: AlphPoll*,
  node: AlphNode*,
  ears: AlphEar*,
  room: Word
) -> Word
```

Call it as `p->init_own(node, ears, room)`, or `p.init_own(node, ears, room)` on a value.

as init_wide, but the node sleeps on the descriptors itself: only its actors are told, want and
forget are for its handlers. call before run, stop after. ALPH_GONE beside a ring or own poll.

### `AlphPoll_want__ptr`

```mettle
export fn AlphPoll_want__ptr(p: AlphPoll*, fd: int64, what: Word, to: AlphPid, tag: Word) -> Word
```

Call it as `p->want(fd, what, to, tag)`, or `p.want(fd, what, to, tag)` on a value.

asks for one message when fd is ready for reading, writing or both (what): fd in arg, the ready
bits in ref. ALPH_FULL: no ear is free. ALPH_GONE: the kernel refuses fd. fd is then to's.

### `AlphPoll_hear__ptr`

```mettle
export fn AlphPoll_hear__ptr(p: AlphPoll*, fd: int64, what: Word, to: AlphPid, tag: Word) -> Word
```

Call it as `p->hear(fd, what, to, tag)`, or `p.hear(fd, what, to, tag)` on a value.

as want, but a message every time fd becomes ready (edge triggered). the actor must take all
there is: read until a read comes up short, write until a write takes less than it was given.

### `AlphPoll_forget__ptr`

```mettle
export fn AlphPoll_forget__ptr(p: AlphPoll*, fd: int64) provides AlphGated
```

Call it as `p->forget(fd)`, or `p.forget(fd)` on a value.

stops asking about a descriptor. do this before closing it.

### `AlphPoll_close__ptr`

```mettle
export fn AlphPoll_close__ptr(p: AlphPoll*, fd: int64) provides AlphGated
```

Call it as `p->close(fd)`, or `p.close(fd)` on a value.

forgets fd and closes it with one system call, as the close ends epoll's watch. a copy made by
dup or fork stays watched until it closes too, and nothing is told of it.

### `AlphPoll_stop__ptr`

```mettle
export fn AlphPoll_stop__ptr(p: AlphPoll*) provides AlphGated
```

Call it as `p->stop()`, or `p.stop()` on a value.

no message is sent after this returns, and asking after it is refused.

## alph/ring/ring

sockets through the node's own io_uring, with one system call a turn of the run loop.

### `AlphRingFd`

```mettle
export struct AlphRingFd {
  to: AlphPid;
  tag: Word;
  turn: Word;       // goes up each time the descriptor is closed
  starved: Word;    // 1 while its reads wait for a buffer to come back
  asked: Word;      // 1 while an accept or a read stays asked for
  out_first: Word;  // the note the kernel sends now, or -1, with the rest waiting behind it
  out_last: Word;
}
```

a descriptor's place in the ring, found by its number.

### `AlphRingNote`

```mettle
export struct AlphRingNote {
  fd: Word;
  turn: Word;
  next: Word;
  bytes: uint8*;
  count: Word;
  to: AlphPid;
  tag: Word;
}
```

a send or a write, in flight or waiting behind the one before it on its descriptor.

### `AlphRingHeld`

```mettle
export struct AlphRingHeld {
  to: AlphPid;
  what: Word;
  msg: AlphMsg;
}
```

a message that found its actor's mailbox full, sent again at the next turn.

### `AlphRing`

```mettle
export struct AlphRing {
  node: AlphNode*;
  fd: int64;
  enabled: Word;
  fds: AlphRingFd*;
  room: Word;
  held: AlphRingHeld*;
  held_room: Word;
  held_first: Word;
  held_count: Word;
  sq_tail: int32*;
  sq_head: int32*;
  sq_mask: uint32;
  sq_entries: uint32;
  sqes: AlphSqe*;
  queued: uint32;  // the SQ tail the program has written up to
  cq_head: int32*;
  cq_tail: int32*;
  cq_mask: uint32;
  cqes: AlphCqe*;
  bufs: uint8*;
  buf_size: Word;
  buf_count: Word;
  lent: Word;  // buffers that messages hold until give
  buf_ring: AlphRingBuf*;
  buf_tail: uint32;
  buf_mask: uint32;
  starved: Word;  // descriptors whose reads wait for a buffer
  armed: Word;    // requests that stay asked for, so a busy turn looks for their completions
  rouser: int64;
  rouse_word: int64;
  notes: AlphRingNote*;
  note_free: Word;   // the first free note, or -1
  notes_left: Word;  // free notes
  dropped: Word;     // notes a close took off their descriptor, told at the next turn
  slot_bytes: uint8*;
  slot_size: Word;
}
```

one node's ring. once the node runs, only its own actors that it does not lend (spawned without
spawn_free) may call the functions below.

### `AlphRing_init__ptr`

```mettle
export fn AlphRing_init__ptr(
  r: AlphRing*,
  node: AlphNode*,
  entries: Word,
  fds: AlphRingFd*,
  room: Word,
  held: AlphRingHeld*,
  held_room: Word,
  bufs: uint8*,
  count: Word,
  size: Word
) -> Word
```

Call it as `r->init(node, entries, fds, room, held, held_room, bufs, count, size)`, or `r.init(node, entries, fds, room, held, held_room, bufs, count, size)` on a value.

node's ring: entries requests, room descriptors, held_room held messages, count buffers of size
bytes (a power of 2 to 32768). call before run. ALPH_GONE without io_uring or beside a poll.

### `AlphRing_accept__ptr`

```mettle
export fn AlphRing_accept__ptr(r: AlphRing*, listener: int64, to: AlphPid, tag: Word) -> Word
```

Call it as `r->accept(listener, to, tag)`, or `r.accept(listener, to, tag)` on a value.

to hears tag per connection: arg its descriptor, with TCP_NODELAY, or a failure that ends the
accepts. ref listener. asked again, to and tag change. ALPH_GONE: listener past room, to away

### `AlphRing_recv__ptr`

```mettle
export fn AlphRing_recv__ptr(r: AlphRing*, fd: int64, to: AlphPid, tag: Word) -> Word
```

Call it as `r->recv(fd, to, tag)`, or `r.recv(fd, to, tag)` on a value.

to hears tag with fd in arg and in ref a handle for bytes and give, 0 at the peer's close or a
failure below 0. asked again, what comes after goes to the new to. ALPH_GONE as for accept.

### `AlphRing_bytes__ptr`

```mettle
export fn AlphRing_bytes__ptr(r: AlphRing*, handle: Word) -> uint8*
```

Call it as `r->bytes(handle)`, or `r.bytes(handle)` on a value.

the bytes a recv handle names: (handle & 4294967295) of them, valid until give.

### `AlphRing_give__ptr`

```mettle
export fn AlphRing_give__ptr(r: AlphRing*, handle: Word)
```

Call it as `r->give(handle)`, or `r.give(handle)` on a value.

gives a recv handle's buffer back, and asks again for reads that waited for one.

### `AlphRing_send__ptr`

```mettle
export fn AlphRing_send__ptr(
  r: AlphRing*,
  fd: int64,
  bytes: uint8*,
  count: Word,
  to: AlphPid,
  tag: Word
) -> Word
```

Call it as `r->send(fd, bytes, count, to, tag)`, or `r.send(fd, bytes, count, to, tag)` on a value.

sends count bytes, kept as they are until to (unless 0) hears tag with fd in arg and the count
or a failure in ref. ALPH_FULL when no note is free, ALPH_GONE as for accept.

### `AlphRing_outs__ptr`

```mettle
export fn AlphRing_outs__ptr(
  r: AlphRing*,
  notes: AlphRingNote*,
  count: Word,
  bytes: uint8*,
  size: Word
)
```

Call it as `r->outs(notes, count, bytes, size)`, or `r.outs(notes, count, bytes, size)` on a value.

gives count notes, one for each send or write in flight or waiting, and for write a slot of size
bytes for each note in bytes, which may be 0 when only send is used.

### `AlphRing_write__ptr`

```mettle
export fn AlphRing_write__ptr(r: AlphRing*, fd: int64, bytes: uint8*, count: Word) -> Word
```

Call it as `r->write(fd, bytes, count)`, or `r.write(fd, bytes, count)` on a value.

sends a copy of count bytes, so bytes are free again at once. a failure is not told: the reads
of fd see it. ALPH_FULL when no note is free or count is past a slot's size.

### `AlphRing_close__ptr`

```mettle
export fn AlphRing_close__ptr(r: AlphRing*, fd: int64)
```

Call it as `r->close(fd)`, or `r.close(fd)` on a value.

stops fd's requests, the send in flight included, and closes it. sends still waiting are dropped
and their senders hear ECANCELED (-125).

### `AlphRing_submit__ptr`

```mettle
export fn AlphRing_submit__ptr(r: AlphRing*)
```

Call it as `r->submit()`, or `r.submit()` on a value.

sends what was queued now, where it would wait for the end of the node's turn.

### `AlphRing_stop__ptr`

```mettle
export fn AlphRing_stop__ptr(r: AlphRing*)
```

Call it as `r->stop()`, or `r.stop()` on a value.

closes the ring and the descriptors that close asked for in a turn the node never sent out, once
the node stops, whose stop cancelled every request. sends still queued are dropped.

## alph/file/file

file io for actors: helper threads make the calls that can block, and each answer is a message.

### `AlphFileAsk`

```mettle
export struct AlphFileAsk {
  op: Word;
  fd: int64;
  path: cstring;
  other: cstring;
  bytes: uint8*;
  count: Word;
  at: Word;
  to: AlphPid;
  tag: Word;
  ref: Word;
  next: Word;
  held: int32;  // a hold's turn: 1 when it leads its helper's asks, 2 when its rename is done
  unused: int32;
}
```

one call on its way to a helper, and the answer it is to bring.

### `AlphFileHelper`

```mettle
export struct AlphFileHelper {
  files: AlphFiles*;
  thread: int64;
  first: Word;  // its asks, oldest first, -1 for none
  last: Word;
  posted: int32;
}
```

a helper does the asks on its files in the order they were made: an ask on a descriptor
goes to helper fd % helpers, one on a path to the helper its name hashes to.

### `AlphFiles`

```mettle
export struct AlphFiles {
  cores: AlphCores*;
  asks: AlphFileAsk*;
  room: Word;
  free: Word;
  refs: Word;
  lock: int32;
  stopping: int32;
  // asks queued or running by descriptor, fd & 63: a read is done on the asking core only at 0
  busy: int32[64];
  helpers: Word;
  helper: AlphFileHelper[16];
}
```

files for actors: calls handed to helper threads, each answered by a message.

### `AlphFiles_init__ptr`

```mettle
export fn AlphFiles_init__ptr(
  f: AlphFiles*,
  cores: AlphCores*,
  asks: AlphFileAsk*,
  room: Word,
  helpers: Word
)
```

Call it as `f->init(cores, asks, room, helpers)`, or `f.init(cores, asks, room, helpers)` on a value.

asks has room for that many calls in flight. helpers is at most 16.

### `AlphFiles_stop__ptr`

```mettle
export fn AlphFiles_stop__ptr(f: AlphFiles*)
```

Call it as `f->stop()`, or `f.stop()` on a value.

no answer comes after this returns.

### `AlphFiles_open__ptr`

```mettle
export fn AlphFiles_open__ptr(
  f: AlphFiles*,
  a: AlphActor*,
  path: cstring,
  flags: Word,
  mode: Word,
  tag: Word
) -> Word
```

Call it as `f->open(a, path, flags, mode, tag)`, or `f.open(a, path, flags, mode, tag)` on a value.

each call returns the ref its answer will carry, or ALPH_FULL when every ask is in use. asks on
one descriptor or path are done in the order they were made. path, other and bytes stay put.

### `AlphFiles_close__ptr`

```mettle
export fn AlphFiles_close__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, tag: Word) -> Word
```

Call it as `f->close(a, fd, tag)`, or `f.close(a, fd, tag)` on a value.

closes fd once the calls on it before this one are done.

### `AlphFiles_read__ptr`

```mettle
export fn AlphFiles_read__ptr(
  f: AlphFiles*,
  a: AlphActor*,
  fd: int64,
  bytes: uint8*,
  count: Word,
  at: Word,
  tag: Word
) -> Word
```

Call it as `f->read(a, fd, bytes, count, at, tag)`, or `f.read(a, fd, bytes, count, at, tag)` on a value.

a read the page cache can serve whole, with no other ask on fd queued, is done on the asking
core and answered at once.

### `AlphFiles_write__ptr`

```mettle
export fn AlphFiles_write__ptr(
  f: AlphFiles*,
  a: AlphActor*,
  fd: int64,
  bytes: uint8*,
  count: Word,
  at: Word,
  tag: Word
) -> Word
```

Call it as `f->write(a, fd, bytes, count, at, tag)`, or `f.write(a, fd, bytes, count, at, tag)` on a value.

answers how many bytes were written at `at`.

### `AlphFiles_sync__ptr`

```mettle
export fn AlphFiles_sync__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, tag: Word) -> Word
```

Call it as `f->sync(a, fd, tag)`, or `f.sync(a, fd, tag)` on a value.

answers 0 once the file's bytes are on the disk.

### `AlphFiles_size__ptr`

```mettle
export fn AlphFiles_size__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, tag: Word) -> Word
```

Call it as `f->size(a, fd, tag)`, or `f.size(a, fd, tag)` on a value.

answers the file's length in bytes.

### `AlphFiles_rename__ptr`

```mettle
export fn AlphFiles_rename__ptr(
  f: AlphFiles*,
  a: AlphActor*,
  from: cstring,
  to: cstring,
  tag: Word
) -> Word
```

Call it as `f->rename(a, from, to, tag)`, or `f.rename(a, from, to, tag)` on a value.

replaces `to` if it is there, after the asks on either name made before it and before those after
it. it takes two asks when the names go to two helpers.

### `AlphFiles_remove__ptr`

```mettle
export fn AlphFiles_remove__ptr(f: AlphFiles*, a: AlphActor*, path: cstring, tag: Word) -> Word
```

Call it as `f->remove(a, path, tag)`, or `f.remove(a, path, tag)` on a value.

removes the file at path.

## port/net (host port)

tcp over ipv4 without waiting: every call returns at once.

nothing yet: ask to be told when the socket is ready

```mettle
export const ALPH_LATER: int64 = -1;
```

the connection failed or is not there

```mettle
export const ALPH_BROKEN: int64 = -2;
```

this program has no descriptors or memory left: accept again once one is closed

```mettle
export const ALPH_NO_ROOM: int64 = -3;
```

### `alph_tcp_listen`

```mettle
export fn alph_tcp_listen(port: int64) -> int64
```

a socket that takes connections on a port. returns it, or ALPH_BROKEN
when the port cannot be had.

### `alph_tcp_listen_on`

```mettle
export fn alph_tcp_listen_on(ip: uint32, port: int64, waiting: int64) -> int64
```

the same on one address (a.b.c.d as one number, 0 for all), with room for `waiting`
unaccepted connections. port 0 takes any free port, which alph_tcp_port names.

### `alph_tcp_listen_shared`

```mettle
export fn alph_tcp_listen_shared(ip: uint32, port: int64, waiting: int64) -> int64
```

alph_tcp_listen_on for a port other shared listeners hold too, as one on each core: the kernel
gives each new connection to one of them.

### `alph_tcp_port`

```mettle
export fn alph_tcp_port(fd: int64) -> int64
```

the port a socket is on, or ALPH_BROKEN.

### `alph_tcp_accept`

```mettle
export fn alph_tcp_accept(listener: int64) -> int64
```

returns the next waiting connection, ALPH_LATER when none is, ALPH_NO_ROOM, or ALPH_BROKEN.
a connection reset before it was taken is passed over.

### `alph_tcp_connect`

```mettle
export fn alph_tcp_connect(ip: uint32, port: int64) -> int64
```

starts a connection to ip (a.b.c.d as one number), made once the socket is ready for
writing and alph_tcp_failed is false. returns ALPH_BROKEN when it could not start.

### `alph_tcp_failed`

```mettle
export fn alph_tcp_failed(fd: int64) -> bool
```

whether a socket's connection has failed.

### `alph_read`

```mettle
export fn alph_read(fd: int64, bytes: uint8*, room: int64) -> int64
```

reads what is there, up to room bytes. returns how many, 0 when the other
side has closed, ALPH_LATER when nothing is there yet, or ALPH_BROKEN.

### `alph_write`

```mettle
export fn alph_write(fd: int64, bytes: uint8*, count: int64) -> int64
```

writes as much as fits. returns how many bytes were taken, which may be
fewer than count, ALPH_LATER when none can be taken yet, or ALPH_BROKEN.

### `alph_quiet_pipes`

```mettle
export fn alph_quiet_pipes()
```

ignores SIGPIPE: a write to a pipe whose reader has gone then fails with ALPH_BROKEN, where it
would end the process. programs started by port/proc get the signal back.

### `alph_close`

```mettle
export fn alph_close(fd: int64)
```

closes a descriptor.

## port/proc (host port)

other programs: start one with its words, environment, folder and pipes, and hear when it ends.

```mettle
export const ALPH_RUNNING: int64 = -1;  // the program has not ended yet
export const ALPH_NO_PROGRAM: int64 = -2;  // the program could not be started
```

a result of ALPH_KILLED + n: signal n ended the program

```mettle
export const ALPH_KILLED: int64 = 256;
```

```mettle
export const ALPH_PROC_SAME: int64 = -1;  // the program shares this one's descriptor
export const ALPH_PROC_PIPE: int64 = -2;  // a pipe, whose other end is in ends after the start
export const ALPH_PROC_NULL: int64 = -3;  // /dev/null
```

### `AlphProc`

```mettle
export struct AlphProc {
  argv: cstring*;  // ends in 0. a first word without a slash is looked for along PATH
  envp: cstring*;  // ends in 0, or 0 for what alph_proc_env was given
  dir: cstring;    // where it starts, or 0 for here
  io: int64[3];    // its 0, 1 and 2: a descriptor or ALPH_PROC_SAME, ALPH_PROC_PIPE, ALPH_PROC_NULL
  group: bool;     // a process group of its own, which alph_proc_kill stops whole
  pid: int64;
  ended: int64;
  ends: int64[3];  // nonblocking: write the first, read the others
}
```

a program to start. after alph_proc_run, ends holds this program's end of each pipe (-1 for
the rest), and ended a descriptor ready for reading once the program has ended.

### `alph_proc_env`

```mettle
export fn alph_proc_env(envp: cstring*)
```

the environment programs are started with: what main was given, as
argv + argc + 1. without it they get only a PATH.

### `AlphProc_init__ptr`

```mettle
export fn AlphProc_init__ptr(p: AlphProc*, argv: cstring*)
```

Call it as `p->init(argv)`, or `p.init(argv)` on a value.

a program with this one's descriptors, environment and folder.

### `alph_proc_run`

```mettle
export fn alph_proc_run(p: AlphProc*) -> int64
```

starts p. returns 0, or ALPH_NO_PROGRAM when a pipe, the process or the program could not be
had, which also covers a program not found and a folder that is not there.

### `alph_proc_kill`

```mettle
export fn alph_proc_kill(p: AlphProc*, signal: int64) -> int64
```

sends a signal to the program, or to its whole group when it has one. returns 0 or -errno.

### `alph_proc_close`

```mettle
export fn alph_proc_close(p: AlphProc*)
```

closes the descriptors alph_proc_run gave, ended and the pipe ends.

### `alph_proc_start`

```mettle
export fn alph_proc_start(command: cstring) -> int64
```

starts a command with /bin/sh -c and returns a descriptor that is ready for reading once the
program has ended, or ALPH_NO_PROGRAM. the caller closes it after reading the result.

### `alph_proc_result`

```mettle
export fn alph_proc_result(fd: int64) -> int64
```

the exit status (0 to 255), or ALPH_KILLED plus the signal. ALPH_RUNNING while it
runs. call it once per program: after it the system forgets the program.

### `alph_proc_wait`

```mettle
export fn alph_proc_wait(fd: int64) -> int64
```

waits for the program to end and returns its result as alph_proc_result does. use it in a
thread that only runs the program, never in a handler that others wait behind.

## port/signal (host port)

a signal as a descriptor, so that with src/poll a signal is a message.

the signals a program is most often told to end or reload with.

```mettle
export const ALPH_SIGHUP: Word = 1;
export const ALPH_SIGINT: Word = 2;
export const ALPH_SIGTERM: Word = 15;
```

### `alph_signal_fd`

```mettle
export fn alph_signal_fd(mask: int64) -> int64
```

mask has bit n for signal n. threads started after it, and alph's own at any time, leave
these signals to the descriptor. returns the descriptor or -errno.

### `alph_signal_next`

```mettle
export fn alph_signal_next(fd: int64) -> Word
```

0 when no signal is waiting.

## port/wire (host port)

datagrams between machines: udp over ipv4.

### `AlphWire`

```mettle
export struct AlphWire {
  fd: int64;
  parts: int64;  // 1 when the kernel cuts one send into datagrams (UDP GSO)
  aimed: int64;  // 1 when every send goes to the one address it was aimed at
}
```

a udp socket.

### `AlphWire_gather__ptr`

```mettle
export fn AlphWire_gather__ptr(w: AlphWire*) -> bool
```

Call it as `w->gather()`, or `w.gather()` on a value.

asks the kernel to join datagrams of one sender, so that a read may bring several, back to back.
false on a kernel without UDP GRO.

### `alph_ip4`

```mettle
export fn alph_ip4(a: int64, b: int64, c: int64, d: int64) -> uint32
```

the address a.b.c.d as one number.

### `AlphWire_open__ptr`

```mettle
export fn AlphWire_open__ptr(w: AlphWire*, port: int64, wait_ms: int64) -> bool
```

Call it as `w->open(port, wait_ms)`, or `w.open(port, wait_ms)` on a value.

listens on a port. recv gives up after wait_ms with nothing. false when the port cannot be had.

### `AlphWire_open_to__ptr`

```mettle
export fn AlphWire_open_to__ptr(w: AlphWire*, ip: uint32, port: int64) -> bool
```

Call it as `w->open_to(ip, port)`, or `w.open_to(ip, port)` on a value.

opens a socket on a port the kernel picks, for sending to ip and port alone, so the kernel looks
up no route for each datagram. false when it cannot.

### `AlphWire_aim__ptr`

```mettle
export fn AlphWire_aim__ptr(w: AlphWire*, ip: uint32, port: int64) -> bool
```

Call it as `w->aim(ip, port)`, or `w.aim(ip, port)` on a value.

aims a socket from open_to at ip and port instead. false, aimed as before, when it cannot.

### `AlphWire_open_shared__ptr`

```mettle
export fn AlphWire_open_shared__ptr(w: AlphWire*, port: int64) -> bool
```

Call it as `w->open_shared(port)`, or `w.open_shared(port)` on a value.

a socket that sends and hears broadcasts on a port other sockets on this
machine may listen on too.

### `AlphWire_send__ptr`

```mettle
export fn AlphWire_send__ptr(
  w: AlphWire*,
  ip: uint32,
  port: int64,
  bytes: uint8*,
  count: int64
) -> bool
```

Call it as `w->send(ip, port, bytes, count)`, or `w.send(ip, port, bytes, count)` on a value.

any thread may send. an aimed wire sends where it is aimed. false when the datagram could not go
out.

### `AlphWire_send_parts__ptr`

```mettle
export fn AlphWire_send_parts__ptr(
  w: AlphWire*,
  ip: uint32,
  port: int64,
  bytes: uint8*,
  count: int64,
  part: int64
) -> bool
```

Call it as `w->send_parts(ip, port, bytes, count, part)`, or `w.send_parts(ip, port, bytes, count, part)` on a value.

sends count bytes to ip and port as datagrams of part bytes each, the last as long or shorter,
in one system call (UDP GSO). false when not sent, as on a kernel without GSO.

### `AlphWire_recv__ptr`

```mettle
export fn AlphWire_recv__ptr(
  w: AlphWire*,
  bytes: uint8*,
  room: int64,
  ip: uint32*,
  port: int64*
) -> int64
```

Call it as `w->recv(bytes, room, ip, port)`, or `w.recv(bytes, room, ip, port)` on a value.

the next datagram and who sent it. returns its length, or 0 when none came in time.

### `AlphWire_recv_now__ptr`

```mettle
export fn AlphWire_recv_now__ptr(
  w: AlphWire*,
  bytes: uint8*,
  room: int64,
  ip: uint32*,
  port: int64*
) -> int64
```

Call it as `w->recv_now(bytes, room, ip, port)`, or `w.recv_now(bytes, room, ip, port)` on a value.

the next datagram if one is here already. returns its length, or 0 for none.

### `AlphWire_wait__ptr`

```mettle
export fn AlphWire_wait__ptr(w: AlphWire*, ns: int64)
```

Call it as `w->wait(ns)`, or `w.wait(ns)` on a value.

waits until a datagram is here or `ns` nanoseconds pass.

### `AlphWire_close__ptr`

```mettle
export fn AlphWire_close__ptr(w: AlphWire*)
```

Call it as `w->close()`, or `w.close()` on a value.

closes the socket.

## port/line (host port)

a line of bytes to one other machine over a two-way descriptor, such as a serial port.

### `alph_line_open`

```mettle
export fn alph_line_open(fd: int64)
```

adds a line on fd, which must block when read. at most four: a fifth takes the fourth's
place, and alph_line_which names it until the next opens.

### `alph_line_which`

```mettle
export fn alph_line_which() -> Word
```

which line was opened last: 0 for the first.

### `alph_line_use`

```mettle
export fn alph_line_use(line: Word)
```

takes a line for one whole message. give it back with alph_line_unlock.

### `alph_line_lock`

```mettle
export fn alph_line_lock()
```

takes the line opened last: for a program with one line.

### `alph_line_unlock`

```mettle
export fn alph_line_unlock()
```

hands the line this thread holds to the next sender.

### `alph_line_start`

```mettle
export fn alph_line_start(take: fn(rawptr, int32) -> void, ctx: rawptr)
```

starts reading the line and hands each arriving byte to take. called again,
it only changes where they go.

### `alph_line_put`

```mettle
export fn alph_line_put(byte: uint8)
```

buffers a byte: it goes out at the next flush, or when 128 are waiting.

### `alph_line_flush`

```mettle
export fn alph_line_flush()
```

sends what was put without waiting: a line whose other end is gone or full drops the rest.

## port/serial (host port)

a serial device set raw at 8 data bits, no parity and 1 stop bit, for alph_line_open.

### `alph_serial_open`

```mettle
export fn alph_serial_open(path: cstring, baud: int64) -> int64
```

opens a serial device at `baud` bits a second. returns the descriptor, or a
negative number when it cannot be opened or set.

## alph/tether/tether

a tether: a node tied to one other machine by a line of bytes, such as a board's serial port.

### `AlphKept`

```mettle
export struct AlphKept {
  to: AlphPid;
  m: AlphMsg;
}
```

a message kept on a sure line until the other side acks it.

### `AlphTether`

```mettle
export struct AlphTether {
  node: AlphNode*;
  first: Word;
  count: Word;
  have: Word;
  escaped: Word;
  dropped: Word;
  // mail off the line for places other than this node's is passed on
  relay: Word;
  line: Word;     // which of the port's lines this is: 0 on a board
  // the last message off the line found its actor's mailbox full
  full: Word;
  sure: AlphSure*;  // what makes the line sure, 0 when it is not
  frame: uint8[48];
}
```

one end of a line: the node it serves and the message being taken off the line. a message goes
over once, so a lost byte loses it, unless both ends make the line sure (AlphTether_sure).

### `AlphSure`

```mettle
export struct AlphSure {
  t: AlphTether*;
  kept: AlphKept*;
  room: Word;
  held: Word;
  // of those, how many are on the line since they were last asked for again
  posted: Word;
  acked: Word;    // the other side has every message up to this number
  got: Word;      // every message from it up to this number was taken
  life: Word;     // this run, 0 until a sound header is heard
  their: Word;    // the other side's run, 0 while it has none
  owe: Word;
  stale: Word;
  again: Word;
  quiet: Word;
  ask: Word;
  // one came early, and the other side was asked to send again
  gap: Word;
  helper: AlphPid;
  next: Word;     // 128 and its number while a message's header has come
  gate: AlphGate;
  frames: Word;
  resent: Word;
  lose: Word;     // for tests: about one frame in so many is not sent
  damage: Word;   // for tests: about one frame in so many has a byte changed
}
```

what a sure line keeps. a tether that is not sure has none of it.

### `AlphTether_send__ptr`

```mettle
export fn AlphTether_send__ptr(t: AlphTether*, to: AlphPid, m: AlphMsg*) -> Word
```

Call it as `t->send(to, m)`, or `t.send(to, m)` on a value.

puts a message on the line, whoever it is for.

### `AlphTether_open__ptr`

```mettle
export fn AlphTether_open__ptr(t: AlphTether*, node: AlphNode*, first: Word, count: Word)
```

Call it as `t->open(node, first, count)`, or `t.open(node, first, count)` on a value.

starts the line for a node that is already placed. the other machine's places
are first, first + 1, ... whether mail is passed on (relay) is kept.

### `AlphTether_init__ptr`

```mettle
export fn AlphTether_init__ptr(
  t: AlphTether*,
  node: AlphNode*,
  place: Word,
  first: Word,
  count: Word
)
```

Call it as `t->init(node, place, first, count)`, or `t.init(node, place, first, count)` on a value.

ties a node, place `place`, to the machine at the other end of the port's
line, whose places are first, first + 1, ... call it before the first spawn.

### `AlphTether_keep__ptr`

```mettle
export fn AlphTether_keep__ptr(
  t: AlphTether*,
  to: AlphPid,
  m: AlphMsg*
) -> Word provides AlphGated
```

Call it as `t->keep(to, m)`, or `t.keep(to, m)` on a value.

sends on a sure line: the message is kept and sent again until the other side has it. returns
ALPH_FULL when room messages are kept already. on a line that is not sure it is send.

### `AlphTether_tick__ptr`

```mettle
export fn AlphTether_tick__ptr(t: AlphTether*) provides AlphGated
```

Call it as `t->tick()`, or `t.tick()` on a value.

one side of a sure line calls it about every round trip (20 to 100 ms on a serial line). a kept
message not acked for a tick is sent again, and a quiet tick asks for a resend.

### `AlphTether_sure__ptr`

```mettle
export fn AlphTether_sure__ptr(t: AlphTether*, s: AlphSure*, kept: AlphKept*, room: Word) -> Word
```

Call it as `t->sure(s, kept, room)`, or `t.sure(s, kept, room)` on a value.

makes the line sure: messages arrive once, in order. both ends call it after init or relay, one
calls tick. s is all 0, kept holds room messages (a power of 2 to 64). ALPH_FULL: no actor left.

## alph/tether/relay

a relay passes mail between the link and a board on a serial line, both ways.

### `AlphTether_relay__ptr`

```mettle
export fn AlphTether_relay__ptr(t: AlphTether*, link: AlphLink*, first: Word, count: Word)
```

Call it as `t->relay(link, first, count)`, or `t.relay(link, first, count)` on a value.

puts the board on the line opened last (alph_line_open) behind the link. its places are first,
first + 1 and so on. call between the link's init and start. linux only, at most four relays.

## port/board (mcu port)

what a board needs before alph runs on it. each other board has its own in its port folder.

### `alph_board_start`

```mettle
export fn alph_board_start()
```

does what this board needs before anything else. call it first in main.

### `alph_board_fresh`

```mettle
export fn alph_board_fresh() -> Word
```

a number this board has not given before, for work done at most once (alph/board/asks).
the first call waits for qemu's 134 ms clock to step, so no number repeats across restarts.
