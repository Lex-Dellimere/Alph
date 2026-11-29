# alph reference

This page lists the structs, constants and functions of the newer layers, with the comment from the source above each. It is built by `tools/apidoc.sh --new` from the source files, so do not edit it by hand. [docs/start.md](start.md) shows how to use the layers. A function named `Type_name__ptr` is a method: the line under its signature shows how to call it.

## alph/machine/machine

a machine: the layers put together with sizes that suit most programs (16
cores, 32 actors a core, 8 other machines).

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
  // the place that sends work to the first other machine, and to each in the
  // order they were added.
  far_place: Word;
  far_places: Word[8];
  peer_count: Word;
  found: AlphFound[8];
  found_count: Word;
  steward: Word;
  told: Word;        // the program's actor told of machines up and down
  served: Word;
  shared: Word[8];
  // by other machine and kind: the ref of the question to its door.
  asked: Word[64];
  serving: AlphServing[8];
  taken: AlphTaken[32];
  done: AlphOnce[8];
  // the line to the first board on this machine's own lines, and to the second,
  // third and fourth.
  tether: AlphTether;
  more: AlphTether[3];
  lines: Word;
  boards: AlphOnLine[4];
  board_count: Word;
  round_at: Word;
  // the word to ask them could not be sent: send it with the next message.
  round_owed: Word;
  // refs for questions to boards: small, to fit the 32 bits a line carries.
  board_refs: Word;
  core: AlphCore[16];
  actors: AlphActor[512];
  mail: AlphMsg[8192];
  peers: AlphPeer[8];
  parcels: AlphParcel[128];
  name_slots: AlphName[32];
  watches: AlphWatch[64];
  keeps: AlphKeep[32];
  timers: AlphTimer[32];
  seats: AlphPlace[26];
  gives: Word[8];
  records: AlphRecord[16];  // by core: the last messages it ran (record)
  recorded: Word;
  longs: AlphLong[16];
  // the batch of the last work (work): its counts are the program's to read.
  worked: AlphBatch;
  work_actor: Word;
  work_kind: Word;
  work_total: Word;
  work_fill: fn(AlphBatch*, AlphJob*, Word) -> void;
  work_took: fn(AlphBatch*, AlphJob*, Word) -> void;
  work_ctx: rawptr;
  // pieces: how many go in one job, the piece the jobs of this batch start
  // from, how many there are in all, the least time one piece took when
  // tried alone here and on another machine (the way there and back
  // included) in ns, pieces not done, and the program's function for each
  // answer with its own.
  run: Word;
  run_first: Word;
  run_total: Word;
  run_least: Word;
  run_least_far: Word;
  run_undone: Word;
  run_took: fn(Word, Word, rawptr) -> void;
  run_ctx: rawptr;
  // pieces with bytes: every piece's bytes one after another, 0 for none, and
  // how many a piece has.
  run_bytes: uint8*;
  run_each: Word;
  rows_actor: Word;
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
  far_run: Word[8];
  far_big: Word[8];
  far_stop: Word[8];
  rows_again: Word;
  rows_again_from: Word[130];
  rows_again_len: Word[130];
  rows_by: Word[3];       // pieces done by ALPH_CPU, ALPH_GPU, ALPH_FAR
  // by kind: the program's memory for the gpu's answers (piece_gpu), and how
  // many fit there.
  gpu_outs: Word*[8];
  gpu_room: Word[8];
  gpu_used: Word[2];
  gpu_run: Word;
  // what each job of several pieces gives back: 512 bytes a slot.
  outs: uint8[73728];
  timekeeper: Word;
  // what is added to this machine's own clock to give that time, in ns.
  time_off: Word;
  // the way there and back of the asking it came from, in ns: -1 before any.
  time_trip: Word;
  // the ref of the asking that is out, 0 for none, and when it went, by this
  // machine's own clock.
  time_asked: Word;
  time_sent: Word;
  time_rounds: Word;
  time_skew: Word;        // for tests: added to this machine's own clock
  slots: AlphBatchSlot[128];
  slots_used: Word;
  // each other machine's and board's own times, eight kinds each.
  far_times: AlphTimes[96];
  kinds: AlphKind[8];
}
```

### `AlphMachine_init__ptr`

```mettle
export fn AlphMachine_init__ptr(m: AlphMachine*, cores: Word, first: Word, gpu: bool)
```

Call it as `m->init(cores, first, gpu)`, or `m.init(cores, first, gpu)` on a value.

sets the machine up with `cores` cores (1 to 16), its places starting at
`first`. with gpu, the last core is the gpu's place and takes no other work.
call it before anything else.

### `AlphMachine_peer__ptr`

```mettle
export fn AlphMachine_peer__ptr(m: AlphMachine*, first: Word, count: Word, ip: uint32,
                                port: int64) -> Word
```

Call it as `m->peer(first, count, ip, port)`, or `m.peer(first, count, ip, port)` on a value.

another machine: where its places start, how many it has, and where it
listens. it gets a place of its own here, which work for it goes through.
returns ALPH_FULL after eight.

### `AlphMachine_board__ptr`

```mettle
export fn AlphMachine_board__ptr(m: AlphMachine*, first: Word, count: Word) -> Word
```

Call it as `m->board(first, count)`, or `m.board(first, count)` on a value.

a board on one of this machine's serial lines (src/board): where its places
start and how many it has. this machine passes its mail on. give the port the
line's descriptor first (alph_line_open): the board is on the line opened
last. call it before start and run, once for each board, up to four. returns
ALPH_FULL when there is no room.

### `AlphMachine_line__ptr`

```mettle
export fn AlphMachine_line__ptr(m: AlphMachine*, n: Word) -> AlphTether*
```

Call it as `m->line(n)`, or `m.line(n)` on a value.

the line to the n-th board added with board, counted from 0; 0 when n is not
0 to 3.

### `AlphMachine_beyond__ptr`

```mettle
export fn AlphMachine_beyond__ptr(m: AlphMachine*, peer: Word, first: Word, count: Word) -> Word
```

Call it as `m->beyond(peer, first, count)`, or `m.beyond(peer, first, count)` on a value.

a board on another machine's serial line: peer is where that machine's places
start, and must be a peer already. returns ALPH_GONE when it is not,
ALPH_FULL when there is no room for the board.

### `AlphMachine_kind__ptr`

```mettle
export fn AlphMachine_kind__ptr(m: AlphMachine*, kind: Word, cpu: fn(AlphJob*) -> Word,
                                gpu: fn(AlphJob*) -> Word)
```

Call it as `m->kind(kind, cpu, gpu)`, or `m.kind(kind, cpu, gpu)` on a value.

says how a kind of job (0 to 7) is done on a core and on the gpu, 0 for a way
it does not have.

### `AlphMachine_share__ptr`

```mettle
export fn AlphMachine_share__ptr(m: AlphMachine*, kind: Word) -> Word
```

Call it as `m->share(kind)`, or `m.share(kind)` on a value.

shares a kind with the other machines: this machine does it for them and its
own jobs of the kind may go to them. call it after kind, on every machine
that takes part. a machine with no way of its own (kind given 0 and 0) only
sends it, as for work only a board can do. a job from a board on this
machine's line is placed as its own. only jobs with no home leave a machine.
returns ALPH_FULL when the first core has no room for one more actor,
ALPH_GONE for a kind not 0 to 7.

### `AlphMachine_longs__ptr`

```mettle
export fn AlphMachine_longs__ptr(m: AlphMachine*, memory: uint8*, each: Word, count: Word)
```

Call it as `m->longs(memory, each, count)`, or `m.longs(memory, each, count)` on a value.

gives the machine long buffers so a job for another machine can carry more
bytes than a parcel holds and give more back: `count` of them (up to 16),
each of `each` bytes, in `memory`, which must hold count times each. a job's
bytes, or what it gives back and eight bytes more, must fit one. half are
kept for what arrives. call it on every machine, before start.

### `AlphMachine_gives__ptr`

```mettle
export fn AlphMachine_gives__ptr(m: AlphMachine*, kind: Word, bytes: Word)
```

Call it as `m->gives(kind, bytes)`, or `m.gives(kind, bytes)` on a value.

says that a job of this kind (0 to 7) gives back up to `bytes` bytes. needed
only for more than ALPH_BACK_BYTES: a job taken for another machine then gets
a long buffer (see longs). call it on every machine.

### `AlphMachine_batch__ptr`

```mettle
export fn AlphMachine_batch__ptr(m: AlphMachine*, b: AlphBatch*)
```

Call it as `m->batch(b)`, or `m.batch(b)` on a value.

ties a batch to this machine in place of the batch's own init, with room for
two pieces out for each core at work, each board's hold, and sixteen answers
on their way. call it after the last peer and board. the machine has room for
128 pieces out over all its batches: one that finds less left takes what
there is, or keeps its own sixteen.

### `AlphMachine_once__ptr`

```mettle
export fn AlphMachine_once__ptr(m: AlphMachine*, kind: Word)
```

Call it as `m->once(kind)`, or `m.once(kind)` on a value.

says that a job of this kind (0 to 7) is never done twice, whatever is lost
on the way: see AlphPlaces_once. call it after kind, on every machine. a
piece whose worker was lost comes back with the status ALPH_LOST.

### `AlphMachine_tell__ptr`

```mettle
export fn AlphMachine_tell__ptr(m: AlphMachine*, pid: Word)
```

Call it as `m->tell(pid)`, or `m.tell(pid)` on a value.

the program's actor that is told ALPH_UP and ALPH_DOWN as other machines come
and go.

### `AlphMachine_find__ptr`

```mettle
export fn AlphMachine_find__ptr(m: AlphMachine*, port: int64, ip: uint32) -> Word
```

Call it as `m->find(port, ip)`, or `m.find(port, ip)` on a value.

finds the other machines on a lan, or on this machine, without peer: each
says where it is once a second to ip on port (see AlphLink_beacon). call it
before start. ALPH_GONE when the port cannot be had.

### `AlphMachine_start__ptr`

```mettle
export fn AlphMachine_start__ptr(m: AlphMachine*, port: int64) -> Word
```

Call it as `m->start(port)`, or `m.start(port)` on a value.

listens on a port and joins the other machines. returns ALPH_GONE when
the port cannot be had. a machine with no peers need not call it.

### `AlphMachine_record__ptr`

```mettle
export fn AlphMachine_record__ptr(m: AlphMachine*, memory: uint8*, bytes: Word) -> Word
```

Call it as `m->record(memory, bytes)`, or `m.record(memory, bytes)` on a value.

keeps a record of the last messages every core ran, with their times
(src/record), in the program's memory, or a file's (alph_record_file) to have
it when the program is gone. call it after init and before run. returns how
many messages are kept for each core, 0 when the memory is too small.

### `AlphMachine_now__ptr`

```mettle
export fn AlphMachine_now__ptr(m: AlphMachine*) -> Word
```

Call it as `m->now()`, or `m.now()` on a value.

the time the machines agree on, in nanoseconds. every machine follows the one
with the lowest places among those it reaches, so all read about the same
time at the same moment, within the way to that machine and back. it can step
by that much when a better asking comes in. a machine with no peers reads its
own clock.

### `AlphMachine_board_now__ptr`

```mettle
export fn AlphMachine_board_now__ptr(m: AlphMachine*, first: Word, ticks: Word) -> Word
```

Call it as `m->board_now(first, ticks)`, or `m.board_now(first, ticks)` on a value.

the machines' time (now) at which a board's clock read `ticks`: a stamp the
board took with its alph_now. the board must have set its clock (AlphBoard's
clock) and be on this machine's own line, with its first place `first`. good
to a millisecond or two (a board tick is 1,024 microseconds). returns -1
while the board's clock has not been heard.

### `AlphMachine_apart__ptr`

```mettle
export fn AlphMachine_apart__ptr(m: AlphMachine*) -> Word
```

Call it as `m->apart()`, or `m.apart()` on a value.

how far now may be from the time of the machine this one follows, in
nanoseconds: half the way there and back of the asking it was set from. 0 on
the machine the others follow, -1 before it has heard from it.

### `AlphMachine_work__ptr`

```mettle
export fn AlphMachine_work__ptr(m: AlphMachine*, kind: Word, total: Word,
                                fill: fn(AlphBatch*, AlphJob*, Word) -> void,
                                took: fn(AlphBatch*, AlphJob*, Word) -> void, ctx: rawptr) -> Word
```

Call it as `m->work(kind, total, fill, took, ctx)`, or `m.work(kind, total, fill, took, ctx)` on a value.

does `total` pieces of a kind of work and returns when every one is answered.
fill and took are a batch's (see AlphBatch_begin), and so is ctx. fill may be
0 when a piece needs only its number. call it from the main thread, after
kind, the peers and start, not from an actor. returns how many pieces were
not done. m->worked is the batch, for its counts by way.

### `AlphMachine_piece__ptr`

```mettle
export fn AlphMachine_piece__ptr(m: AlphMachine*, kind: Word, run: fn(Word) -> Word)
```

Call it as `m->piece(kind, run)`, or `m.piece(kind, run)` on a value.

sets how one piece of a kind (0 to 7) is done: a function from a number to a
number with nothing else in or out, so it can run on any core of any machine.
it takes the place of kind for such work. a board shares the same function
with AlphBoard_share. call it on every machine, then share.

### `AlphMachine_piece_of__ptr`

```mettle
export fn AlphMachine_piece_of__ptr(m: AlphMachine*, kind: Word,
                                    run: fn(Word, uint8*, Word) -> Word)
```

Call it as `m->piece_of(kind, run)`, or `m.piece_of(kind, run)` on a value.

as piece, for work where every piece has bytes of its own (a record, a
packet, a row): the function is given the piece's number, its bytes and how
many they are, and must read nothing else. call it on every machine, then
share.

### `AlphMachine_piece_gpu__ptr`

```mettle
export fn AlphMachine_piece_gpu__ptr(m: AlphMachine*, kind: Word,
                                     run: fn(Word, uint8*, Word, Word, Word*) -> Word, outs: Word*,
                                     room: Word)
```

Call it as `m->piece_gpu(kind, run, outs, room)`, or `m.piece_gpu(kind, run, outs, room)` on a value.

sets how pieces of a kind set up with piece or piece_of run on the gpu, many
at once: run(first, bytes, each, count, outs) does pieces first to first +
count - 1 and puts each answer in outs. bytes is the first piece's and each
how many a piece has, both 0 for a kind with no bytes. it returns non-zero
when there is no gpu, after which the gpu is not tried again. it runs on the
gpu's own core. outs is the program's memory for the answers, with room for
`room`: two jobs share it, so a job is at most half. call it after piece or
piece_of.

### `AlphMachine_pieces__ptr`

```mettle
export fn AlphMachine_pieces__ptr(m: AlphMachine*, kind: Word, total: Word,
                                  took: fn(Word, Word, rawptr) -> void, ctx: rawptr) -> Word
```

Call it as `m->pieces(kind, total, took, ctx)`, or `m.pieces(kind, total, took, ctx)` on a value.

does pieces 0 to total - 1 of a kind set up with piece and returns when all
are answered. took is called with each piece's number, what it gave, and ctx.
pieces of little work go several to a job (up to 64) after the first few,
which are done alone to time one. a gpu set up with piece_gpu gets much
bigger jobs, and so does another machine when both have long buffers (two
jobs at a time). call it as work is called. returns how many pieces were not
done. m->rows_by then says how many pieces each way did (ALPH_CPU, ALPH_GPU,
ALPH_FAR).

### `AlphMachine_pieces_of__ptr`

```mettle
export fn AlphMachine_pieces_of__ptr(m: AlphMachine*, kind: Word, total: Word, bytes: uint8*,
                                     each: Word, took: fn(Word, Word, rawptr) -> void,
                                     ctx: rawptr) -> Word
```

Call it as `m->pieces_of(kind, total, bytes, each, took, ctx)`, or `m.pieces_of(kind, total, bytes, each, took, ctx)` on a value.

as pieces, for a kind set up with piece_of. bytes holds every piece's bytes
one after another, `each` for a piece, and must stay as it is until this
returns. pieces of more bytes than fit one message (ALPH_PARCEL_BYTES) go one
to a job and need long buffers (longs) to leave this machine.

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

ends the timers and leaves the other machines. call it after run has
returned.

## alph/batch/batch

a batch: one kind of work in many pieces handed to the places. an actor owns
a batch, begins it and passes it every message it gets.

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
  // of those, pieces no place could run, and at most once pieces whose worker
  // was lost (done or not, no one can say)
  gone: Word;
  lost: Word;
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
export fn AlphBatch_begin__ptr(b: AlphBatch*, a: AlphActor*, kind: Word, total: Word,
                               fill: fn(AlphBatch*, AlphJob*, Word) -> void,
                               took: fn(AlphBatch*, AlphJob*, Word) -> void, ctx: rawptr) -> Word
```

Call it as `b->begin(a, kind, total, fill, took, ctx)`, or `b.begin(a, kind, total, fill, took, ctx)` on a value.

starts handing out `total` pieces of a kind from the actor that gets the
answers. fill (may be 0) sets up each job from the job and the piece's number
(a job starts with size 1, in the piece's number, no home). took gets each
finished job: status ALPH_OK, ALPH_GONE (no place could run it) or ALPH_LOST
(at most once kind, worker lost). returns ALPH_FULL while pieces of the batch
before are still out.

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

whether every piece of a begun batch has been answered; a batch of no pieces
is over at once.

## alph/board/board

a board: a node, the line to the machine at the other end, and an actor for
each kind of work, set up in one call (12 actors, 8 messages a mailbox, 8
kinds).

### `AlphBoard`

```mettle
export struct AlphBoard {
  node: AlphNode;
  tether: AlphTether;
  served: Word;
// goes up each time a machine asks this board's door anything: a sharing
// machine asks twice a second, so when it has not gone up for a second or two
// the machine is gone or the line is cut, and the board stops safely.
  heard: Word;
  workers: Word[8];   // by kind: the actor that does it, 0 for none
  // by kind: the actor down the line that does it, 0 while not known
  helpers: Word[8];
  door: Word;
// the board's own clock, 0 for none: its door says what it reads, so the
// machine at the other end can turn the board's stamps into shared time
// (AlphMachine_board_now).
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

sets the board up as place `place`, tied by the port's line to a machine
whose places are first, first + 1, ... call it before anything else. the
program's own actors are spawned on b->node.

### `AlphBoard_share__ptr`

```mettle
export fn AlphBoard_share__ptr(b: AlphBoard*, kind: Word, run: fn(Word) -> Word) -> Word
```

Call it as `b->share(kind, run)`, or `b.share(kind, run)` on a value.

does a kind of work (0 to 7) for other machines: run is given a job's in and
returns its out. one job runs at a time and a machine takes the board for
lost after two silent seconds. returns ALPH_OK, ALPH_FULL (no actor left) or
ALPH_GONE (kind outside 0 to 7, or shared already).

### `AlphBoard_ask__ptr`

```mettle
export fn AlphBoard_ask__ptr(b: AlphBoard*, a: AlphActor*, kind: Word, in: Word) -> Word
```

Call it as `b->ask(a, kind, in)`, or `b.ask(a, kind, in)` on a value.

asks the machine at the other end to do a job of a kind it shares. the answer
comes to `a` as ALPH_WORKED with the job's out in arg and the ref this
returns, or ALPH_REFUSED. returns ALPH_FULL while the kind's worker is not
known (ask again shortly), or ALPH_GONE for a kind outside 0 to 7. the line
sends nothing again: ask once more when no answer comes.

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

a kind of work a board does at most once, such as moving an arm, apart from
alph/board/board so a board with no such kind pays nothing.

### `AlphBoardOnce`

```mettle
export struct AlphBoardOnce {
  board: AlphBoard*;
  run: fn(Word) -> Word;
  memory: AlphOnce;
}
```

one such kind. a job sent again is answered from memory (alph/place/once);
one from an asker the board does not know is refused as lost.

### `AlphBoard_share_once__ptr`

```mettle
export fn AlphBoard_share_once__ptr(b: AlphBoard*, kind: Word, run: fn(Word) -> Word,
                                    once: AlphBoardOnce*) -> Word
```

Call it as `b->share_once(kind, run, once)`, or `b.share_once(kind, run, once)` on a value.

as AlphBoard_share, with each job done at most once: `once` is its memory.
the machines must ask for the kind the same way (AlphMachine_once). returns
ALPH_OK, ALPH_FULL when no actor is left, or ALPH_GONE for a kind outside 0
to 7 or one shared already.

## alph/board/irq

interrupts as messages: each interrupt from a source sends its actor one
message, the source in arg and the count so far in ref.

### `AlphIrq`

```mettle
export struct AlphIrq {
  source: Word;
  to: Word;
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
export fn alph_irq(source: Word, to: Word, tag: Word, quiet: fn(Word) -> void) -> Word
```

from then on each interrupt from `source` sends `to` a message with this tag.
quiet, if not 0, runs in the interrupt first to stop a device that keeps
asking, and does nothing else. a full mailbox loses the message but the count
goes up, so ref shows a miss. returns ALPH_OK, or ALPH_FULL when every source
is taken.

## alph/actor/actor

alph's core: actors, messages and the loop that runs them.

what a send returns: sent, the mailbox is full, or there is no such actor.

```mettle
export const ALPH_OK: Word = 0;
export const ALPH_FULL: Word = -1;
export const ALPH_GONE: Word = -2;
```

a handler returns ALPH_END when its actor is finished. ALPH_CRASHED is the
reason when its handler crashes. ALPH_LOST is the reason when an actor's
machine was lost, and a job's status when no one can say whether it was done.

```mettle
export const ALPH_END: Word = 1;
export const ALPH_CRASHED: Word = -9;
export const ALPH_LOST: Word = -8;
```

### `AlphMsg`

```mettle
export struct AlphMsg {
  tag: Word;
  from: Word;
  arg: Word;
  ref: Word;
}
```

a message: four words.

### `AlphActor`

```mettle
export struct AlphActor {
  next: AlphActor*;
  node: AlphNode*;
  pid: Word;     // this slot's pid; the next one's once the actor is gone
  alive: Word;
  queued: Word;
  handle: fn(AlphActor*, AlphMsg*) -> Word;
  state: rawptr;
  mail: AlphMsg*;
  head: Word;
  count: Word;
}
```

an actor: a state, a handler and a mailbox.

### `AlphNode`

```mettle
export struct AlphNode {
  gate: AlphGate;
  actors: AlphActor*;
  slots: Word;
  room: Word;
  free: AlphActor*;       // the slot free the longest: the next one used
  free_last: AlphActor*;
  first: AlphActor*;
  last: AlphActor*;
  live: Word;
  stopped: Word;
  refs: Word;
  place: Word;
  far: fn(AlphNode*, Word, AlphMsg*) -> Word;
  world: rawptr;
  ended: fn(AlphNode*, AlphActor*, Word) -> Word;
  life: rawptr;
  guard: AlphGuard;
  running: AlphActor*;
  // not 0 and not at 0: mail for other machines waits for this node to send it
  // (src/link).
  held: int32*;
  seen: fn(AlphNode*, AlphActor*, AlphMsg*) -> void;
  seer: rawptr;
}
```

a node: the actors of one place.

### `AlphNode_init__ptr`

```mettle
export fn AlphNode_init__ptr(n: AlphNode*, actors: AlphActor*, slots: Word, mail: AlphMsg*,
                             room: Word)
```

Call it as `n->init(actors, slots, mail, room)`, or `n.init(actors, slots, mail, room)` on a value.

mail holds slots * room messages.

### `AlphNode_join__ptr`

```mettle
export fn AlphNode_join__ptr(n: AlphNode*, place: Word, far: fn(AlphNode*, Word, AlphMsg*) -> Word,
                             world: rawptr)
```

Call it as `n->join(place, far, world)`, or `n.join(place, far, world)` on a value.

makes the node one place of many: far takes the mail for the others.
call it before the first spawn.

### `AlphNode_on_end__ptr`

```mettle
export fn AlphNode_on_end__ptr(n: AlphNode*, ended: fn(AlphNode*, AlphActor*, Word) -> Word,
                               life: rawptr)
```

Call it as `n->on_end(ended, life)`, or `n.on_end(ended, life)` on a value.

has ended called whenever a handler returns non-zero, with the actor and what
the handler returned, before the actor is gone. if ended returns non-zero the
actor is not ended: it keeps its pid and mail.

### `AlphNode_on_run__ptr`

```mettle
export fn AlphNode_on_run__ptr(n: AlphNode*, seen: fn(AlphNode*, AlphActor*, AlphMsg*) -> void,
                               seer: rawptr)
```

Call it as `n->on_run(seen, seer)`, or `n.on_run(seen, seer)` on a value.

has seen called with each message right before its handler runs, on the
node's own thread. seen must not send. only in a port whose ALPH_ON_RUN is
not 0; a board's port leaves it out to stay small.

### `AlphNode_bury__ptr`

```mettle
export fn AlphNode_bury__ptr(n: AlphNode*, a: AlphActor*)
```

Call it as `n->bury(a)`, or `n.bury(a)` on a value.

for ended to call, on an actor it will let end: mail for it is refused and it
counts as gone, so whoever is told next that it ended cannot still reach it.

### `AlphNode_alive__ptr`

```mettle
export fn AlphNode_alive__ptr(n: AlphNode*, pid: Word) -> bool
```

Call it as `n->alive(pid)`, or `n.alive(pid)` on a value.

whether a pid names an actor here that is alive.

### `AlphNode_spawn__ptr`

```mettle
export fn AlphNode_spawn__ptr(n: AlphNode*, handle: fn(AlphActor*, AlphMsg*) -> Word,
                              state: rawptr) -> Word
```

Call it as `n->spawn(handle, state)`, or `n.spawn(handle, state)` on a value.

returns the new actor's pid, or 0 when every slot is taken.

### `AlphNode_spawn_free__ptr`

```mettle
export fn AlphNode_spawn_free__ptr(n: AlphNode*, handle: fn(AlphActor*, AlphMsg*) -> Word,
                                   state: rawptr) -> Word
```

Call it as `n->spawn_free(handle, state)`, or `n.spawn_free(handle, state)` on a value.

spawns an actor that an idle core of the same cores may run while it waits
here (see AlphCores spawn_free). its pid and mail stay on this node. returns
the pid, or 0 when every slot is taken.

### `AlphNode_put__ptr`

```mettle
export fn AlphNode_put__ptr(n: AlphNode*, to: Word, m: AlphMsg*) -> Word
```

Call it as `n->put(to, m)`, or `n.put(to, m)` on a value.

delivers a whole message. ALPH_FULL and ALPH_GONE are refusals.

### `AlphNode_deliver__ptr`

```mettle
export fn AlphNode_deliver__ptr(n: AlphNode*, to: Word, m: AlphMsg*) -> Word
```

Call it as `n->deliver(to, m)`, or `n.deliver(to, m)` on a value.

put for an actor here, by code already inside the node's gate. returns
ALPH_OK, ALPH_FULL or ALPH_GONE.

### `AlphNode_send__ptr`

```mettle
export fn AlphNode_send__ptr(n: AlphNode*, to: Word, tag: Word, arg: Word) -> Word
```

Call it as `n->send(to, tag, arg)`, or `n.send(to, tag, arg)` on a value.

sends from outside an actor: another thread, an interrupt, main.

### `AlphActor_send__ptr`

```mettle
export fn AlphActor_send__ptr(a: AlphActor*, to: Word, tag: Word, arg: Word) -> Word
```

Call it as `a->send(to, tag, arg)`, or `a.send(to, tag, arg)` on a value.

sends a message from this actor. returns ALPH_OK, ALPH_FULL when the
mailbox it is for is full, ALPH_GONE when there is no such actor.

### `AlphActor_ask__ptr`

```mettle
export fn AlphActor_ask__ptr(a: AlphActor*, to: Word, tag: Word, arg: Word) -> Word
```

Call it as `a->ask(to, tag, arg)`, or `a.ask(to, tag, arg)` on a value.

sends a request. returns its ref (above 0), which the reply carries, or
ALPH_FULL or ALPH_GONE.

### `AlphActor_reply__ptr`

```mettle
export fn AlphActor_reply__ptr(a: AlphActor*, m: AlphMsg*, tag: Word, arg: Word) -> Word
```

Call it as `a->reply(m, tag, arg)`, or `a.reply(m, tag, arg)` on a value.

answers m: the same ref goes back to its sender.

### `AlphNode_stop__ptr`

```mettle
export fn AlphNode_stop__ptr(n: AlphNode*)
```

Call it as `n->stop()`, or `n.stop()` on a value.

makes run return once the handler in progress is done; before run, the next
run returns at once.

### `AlphNode_lendable__ptr`

```mettle
export fn AlphNode_lendable__ptr(home: AlphNode*) -> bool
```

Call it as `home->lendable()`, or `home.lendable()` on a value.

whether home has a free actor waiting behind another, so lending it keeps
both cores busy. outside home's gate this is a guess.

### `AlphNode_lend__ptr`

```mettle
export fn AlphNode_lend__ptr(n: AlphNode*, home: AlphNode*) -> bool
```

Call it as `n->lend(home)`, or `n.lend(home)` on a value.

runs on n's thread, outside both gates, up to ALPH_GATHER messages of a free
actor waiting on home, then gives it back. false when there was none. the
actor is home's throughout: while it is lent, queued is 2, so mail for it
waits in its mailbox and home does not run it.

### `AlphNode_run__ptr`

```mettle
export fn AlphNode_run__ptr(n: AlphNode*)
```

Call it as `n->run()`, or `n.run()` on a value.

runs actors until stop. a handler that returns non-zero ends its actor, and
what it returned is the reason. a handler that crashes ends its actor with
ALPH_CRASHED and the node goes on (on linux, in a program built with -s).

### `AlphNode_turn__ptr`

```mettle
export fn AlphNode_turn__ptr(n: AlphNode*) -> Word
```

Call it as `n->turn()`, or `n.turn()` on a value.

runs the messages that are waiting and returns how many ran, for a program
with a loop of its own. a stop ends the turn early and stays for the next
run.

## alph/cores/cores

many nodes, one per core: a thread each on linux, a hart each on a chip with
several.

### `AlphCore`

```mettle
export struct AlphCore {
  node: AlphNode;
  thread: int64;
  self: int32;  // the thread running this core, 0 when none
  idle: int32;  // 1 while it found nothing to borrow and may be asleep
}
```

one core: its node and the thread or hart that runs it.

### `AlphCores`

```mettle
export struct AlphCores {
  cores: AlphCore*;
  count: Word;
  first: Word;  // the first core's place: the cores are first, first + 1, ...
  far: fn(AlphCores*, Word, AlphMsg*) -> Word;
  world: rawptr;
  // tried first for mail between the cores, only on the thread that runs the
  // sending node (src/cores/lanes). ALPH_GATHER is 0 on a board, so it folds
  // away.
  cross: fn(AlphCores*, AlphNode*, Word, AlphMsg*) -> Word;
  ways: rawptr;
}
```

the cores of one machine, a node on each.

### `AlphCores_join__ptr`

```mettle
export fn AlphCores_join__ptr(c: AlphCores*, first: Word,
                              far: fn(AlphCores*, Word, AlphMsg*) -> Word, world: rawptr)
```

Call it as `c->join(first, far, world)`, or `c.join(first, far, world)` on a value.

makes the cores some of the places of a wider world: theirs start at first,
and far takes the mail for the rest. call it before the first spawn.

### `AlphCores_init__ptr`

```mettle
export fn AlphCores_init__ptr(c: AlphCores*, cores: AlphCore*, count: Word, actors: AlphActor*,
                              slots: Word, mail: AlphMsg*, room: Word)
```

Call it as `c->init(cores, count, actors, slots, mail, room)`, or `c.init(cores, count, actors, slots, mail, room)` on a value.

actors holds count * slots actors, mail holds count * slots * room messages.

### `AlphCores_spawn_on__ptr`

```mettle
export fn AlphCores_spawn_on__ptr(c: AlphCores*, core: Word,
                                  handle: fn(AlphActor*, AlphMsg*) -> Word, state: rawptr) -> Word
```

Call it as `c->spawn_on(core, handle, state)`, or `c.spawn_on(core, handle, state)` on a value.

spawns on a chosen core, counted from 0. returns the pid, or 0 when that core
is full.

### `AlphCores_spawn__ptr`

```mettle
export fn AlphCores_spawn__ptr(c: AlphCores*, handle: fn(AlphActor*, AlphMsg*) -> Word,
                               state: rawptr) -> Word
```

Call it as `c->spawn(handle, state)`, or `c.spawn(handle, state)` on a value.

spawns on the core with the fewest actors. returns the pid, or 0 when every
core is full.

### `AlphCores_spawn_free__ptr`

```mettle
export fn AlphCores_spawn_free__ptr(c: AlphCores*, handle: fn(AlphActor*, AlphMsg*) -> Word,
                                    state: rawptr) -> Word
```

Call it as `c->spawn_free(handle, state)`, or `c.spawn_free(handle, state)` on a value.

spawns, on the core with the fewest actors, an actor that any idle core may
run while it waits behind others: its pid and mail stay on that core, and it
runs on one core at a time. a free actor must not keep state of a thread (a
gpu, a poll of its own). returns the pid, or 0 when every core is full.

### `AlphCores_spawn_free_on__ptr`

```mettle
export fn AlphCores_spawn_free_on__ptr(c: AlphCores*, core: Word,
                                       handle: fn(AlphActor*, AlphMsg*) -> Word,
                                       state: rawptr) -> Word
```

Call it as `c->spawn_free_on(core, handle, state)`, or `c.spawn_free_on(core, handle, state)` on a value.

as spawn_free, on a chosen core.

### `AlphCores_alive__ptr`

```mettle
export fn AlphCores_alive__ptr(c: AlphCores*, pid: Word) -> bool
```

Call it as `c->alive(pid)`, or `c.alive(pid)` on a value.

whether a pid names a live actor on one of these cores.

### `AlphCores_send__ptr`

```mettle
export fn AlphCores_send__ptr(c: AlphCores*, to: Word, tag: Word, arg: Word) -> Word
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

runs every core until stop: the first on this thread, the rest on their own.
on linux a core keeps its thread between runs, so thread state (a gpu a
handler opened) lasts.

### `AlphCores_look__ptr`

```mettle
export fn AlphCores_look__ptr(c: AlphCores*, microseconds: Word)
```

Call it as `c->look(microseconds)`, or `c.look(microseconds)` on a value.

the most microseconds an idle core looks for mail before it sleeps (default
32; 0 sleeps at once: least cpu, but a message to a sleeping core waits for
its wake). linux only. call it before run.

### `AlphCores_stop__ptr`

```mettle
export fn AlphCores_stop__ptr(c: AlphCores*)
```

Call it as `c->stop()`, or `c.stop()` on a value.

stops every core, so run returns. any actor or thread may call it.

## alph/cores/lanes

lanes between cores for src/cores on linux: one ring per core pair, written
by the sender's thread and read by the receiver's.

### `AlphLetter`

```mettle
export struct AlphLetter {
  to: Word;
  msg: AlphMsg;
}
```

a message in a lane, with the pid it is for.

### `AlphLane`

```mettle
export struct AlphLane {
  tail: int32;
  head_seen: int32;
  mail: AlphLetter*;
  room: int32;
  sender: int32[11];
  head: int32;
  tail_seen: int32;
  receiver: int64[7];
}
```

the sender's half and the receiver's half sit on lines of their own. the lane
from a core to itself carries nothing; its tail is that core's idle: set
while it goes to sleep, when a sender must wake it.

### `AlphCores_lanes__ptr`

```mettle
export fn AlphCores_lanes__ptr(c: AlphCores*, lanes: AlphLane*, mail: AlphLetter*, room: Word)
```

Call it as `c->lanes(lanes, mail, room)`, or `c.lanes(lanes, mail, room)` on a value.

turns on lock-free lanes. lanes holds count * count lanes, mail count * count
* room letters, and a lane holds room - 1. a send from a core's own thread
returns ALPH_OK once queued or ALPH_FULL, never ALPH_GONE. call it before
run. a message for an actor gone by arrival is dropped; one for a full
mailbox holds up the lane behind it until the actor has room.

## alph/time/time

timers: a message sent later, kept in the caller's array; every call scans
all slots, so use src/time/wheel for thousands.

### `AlphTimer`

```mettle
export struct AlphTimer {
  at: Word;   // in the port's ticks
  to: Word;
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
export fn AlphTime_after__ptr(t: AlphTime*, ms: Word, to: Word, tag: Word, arg: Word) -> Word
```

Call it as `t->after(ms, to, tag, arg)`, or `t.after(ms, to, tag, arg)` on a value.

sends tag and arg to an actor ms milliseconds after the call, up to a tick
late. the message comes from pid 0 and carries the ref this returns (above
0); returns ALPH_FULL when every timer is in use.

### `AlphTime_cancel__ptr`

```mettle
export fn AlphTime_cancel__ptr(t: AlphTime*, ref: Word) -> Word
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

a timer wheel for programs with thousands of timers: as AlphTime, but setting
and cancelling take constant time.

### `AlphWheelTimer`

```mettle
export struct AlphWheelTimer {
  at: Word;    // in the port's ticks
  to: Word;
  tag: Word;
  arg: Word;
  ref: Word;   // 0 while the slot is free
  // slot indexes. a spoke's list is a ring, so its first's prev is its last.
  next: Word;
  prev: Word;
}
```

one timer on the wheel: the message it will send, when, and its neighbours in
its spoke.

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

a timer wheel: the timers and the spokes they wait in.

### `AlphWheel_init__ptr`

```mettle
export fn AlphWheel_init__ptr(w: AlphWheel*, node: AlphNode*, timers: AlphWheelTimer*, room: Word,
    spokes: Word*, spoke_count: Word)
```

Call it as `w->init(node, timers, room, spokes, spoke_count)`, or `w.init(node, timers, room, spokes, spoke_count)` on a value.

timers holds room timers. spokes holds spoke_count list heads (at least one,
rounded down to a power of two); pick it so a turn is longer than most
delays, or the alarm rings once a turn for a far timer and sends nothing.
messages go out through node.

### `AlphWheel_after__ptr`

```mettle
export fn AlphWheel_after__ptr(w: AlphWheel*, ms: Word, to: Word, tag: Word, arg: Word) -> Word
```

Call it as `w->after(ms, to, tag, arg)`, or `w.after(ms, to, tag, arg)` on a value.

sends tag and arg to an actor ms milliseconds after the call, up to a tick
late. the message comes from pid 0 and carries the ref this returns (above
0); returns ALPH_FULL when every timer is in use.

### `AlphWheel_cancel__ptr`

```mettle
export fn AlphWheel_cancel__ptr(w: AlphWheel*, ref: Word) -> Word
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
  // where bytes the job gives back go, 0 for none; how many fit (at most
  // ALPH_BACK_BYTES from another machine), how many came.
  back: uint8*;
  back_room: Word;
  back_count: Word;
  stay: Word;    // not 0: it must be done on this machine
  // ALPH_CPU, ALPH_GPU or ALPH_NOWHERE; alph sets it to where the job ran.
  home: Word;
  // ALPH_OK, ALPH_GONE when no place can run it, ALPH_FULL to ask again.
  status: Word;
  way: Word;
  ns: Word;      // bringing its data included
  asker: Word;
  ref: Word;
  owed: Word;
  at: Word;      // which of the kind's times this run is
  was_home: Word;  // its home when its place was picked
  moved: Word;   // ns spent bringing its data
  far_ref: Word;
  far_to: Word;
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
  far: Word;
  off: Word[3];
  warm: Word[3];   // its first run is over: that one pays for starting up
  // times are kept by way, by whether the data was at home or had to cross, and
  // by size.
  est: Word[192];   // ns a job takes on average, 0 when not known
  low: Word[192];   // ns it takes when nothing gets in its way
  last: Word[192];  // the time before, 0 when there was none
  since: Word[192]; // ns of work done other ways since this one was timed
}
```

a kind of job: how it is run each way, and how long that has taken.

### `AlphTimes`

```mettle
export struct AlphTimes {
  est: Word[32];
  low: Word[32];
  last: Word[32];
  since: Word[32];
  warm: Word;
}
```

a far place's own times for one kind of work, by size.

### `AlphPlace`

```mettle
export struct AlphPlace {
  places: AlphPlaces*;
  pid: Word;
  way: Word;
  waiting: Word;
  backlog: Word;      // ns they are expected to take
  ran: Word;
  unsent: AlphJob*;   // done, but the asker's mailbox was full
  nudged: Word;
  open: AlphJob*;     // sent to another machine and not yet answered
  far_refs: Word;
  // a far place: by kind, the actor on its machine that does it, 0 for none.
  workers: Word[16];
  looking: Word;
  limit: Word;        // 0 for any number
  wide: Word;         // 0 when not known
  answers: Word;
  answered: Word;
  // the last jobs given up on: ref, when, and kind times 192 plus the index of
  // the kind's time.
  gave_ref: Word[4];
  gave_began: Word[4];
  gave_at: Word[4];
  gave_next: Word;
  // by kind, for jobs done at most once: 0 say hello first, 1 hello sent, 2
  // answered.
  once_known: Word[16];
  once_ref: Word[16];
  once_hello: Word[16];
  once_at: Word[16];
  once_run: Word[16];
  // a far place, by kind: ns from one answer to the next while it has work, 0
  // when not known.
  pace: Word[16];
  busy: Word;         // it still had work when its last answer came
  paced: Word;
  // a far place's own times, one for each of its first own_kinds kinds, 0 for
  // none.
  own: AlphTimes*;
  own_kinds: Word;
  // a far place: a job with this many bytes or more does not fit its machine,
  // and the most bytes it can give back; 0 when none was refused.
  too_big: Word;
  back_most: Word;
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
}
```

the places of one machine and the kinds of job they run.

### `AlphPlaces_init__ptr`

```mettle
export fn AlphPlaces_init__ptr(p: AlphPlaces*, places: AlphPlace*, room: Word, kinds: AlphKind*,
                               count: Word)
```

Call it as `p->init(places, room, kinds, count)`, or `p.init(places, room, kinds, count)` on a value.

places holds room places, kinds holds count kinds.

### `AlphPlaces_kind__ptr`

```mettle
export fn AlphPlaces_kind__ptr(p: AlphPlaces*, kind: Word, cpu: fn(AlphJob*) -> Word,
                               gpu: fn(AlphJob*) -> Word)
```

Call it as `p->kind(kind, cpu, gpu)`, or `p.kind(kind, cpu, gpu)` on a value.

says how a kind is run each way, 0 for a way it lacks. a run returns non-zero
when it cannot run here (no gpu), and that way is then not tried again.

### `AlphPlaces_once__ptr`

```mettle
export fn AlphPlaces_once__ptr(p: AlphPlaces*, kind: Word)
```

Call it as `p->once(kind)`, or `p.once(kind)` on a value.

a job of this kind is never done twice. far, it goes as ALPH_WORK_ONCE; if
its worker is lost the job returns ALPH_LOST (it may have been done). carries
one word, no bytes. call it after kind.

### `AlphPlaces_bring__ptr`

```mettle
export fn AlphPlaces_bring__ptr(p: AlphPlaces*, kind: Word, bring: fn(AlphJob*) -> Word)
```

Call it as `p->bring(kind, bring)`, or `p.bring(kind, bring)` on a value.

sets how a kind's data on the gpu is brought to the host: bring returns
non-zero when it could not, and is then not tried again. call it after kind.

### `AlphPlaces_fit__ptr`

```mettle
export fn AlphPlaces_fit__ptr(p: AlphPlaces*, kind: Word, fit: fn(AlphJob*, Word, rawptr) -> void,
                              ctx: rawptr)
```

Call it as `p->fit(kind, fit, ctx)`, or `p.fit(kind, fit, ctx)` on a value.

calls fit with the job, the place's way and ctx when a place is picked, on
the asking thread. it may change what the job carries and its size. call it
after kind.

### `AlphPlaces_far_at__ptr`

```mettle
export fn AlphPlaces_far_at__ptr(p: AlphPlaces*, place: Word, kind: Word, worker: Word) -> Word
```

Call it as `p->far_at(place, kind, worker)`, or `p.far_at(place, kind, worker)` on a value.

sets the actor on another machine that does a kind for far place `place`, 0
to take it away. kind is below 16: call after kind. have the place watch the
worker so ALPH_ENDED ends its work. returns ALPH_GONE if no such place or
kind.

### `AlphPlaces_limit__ptr`

```mettle
export fn AlphPlaces_limit__ptr(p: AlphPlaces*, place: Word, jobs: Word) -> Word
```

Call it as `p->limit(place, jobs)`, or `p.limit(place, jobs)` on a value.

lets a place have no more than `jobs` jobs at once, 0 for any number. for a
small machine such as a board that does jobs one after another: it gets no
bytes. returns ALPH_GONE when there is no such place.

### `AlphPlaces_wide__ptr`

```mettle
export fn AlphPlaces_wide__ptr(p: AlphPlaces*, place: Word, jobs: Word) -> Word
```

Call it as `p->wide(place, jobs)`, or `p.wide(place, jobs)` on a value.

sets how many jobs a place does at once: 1 for a core or a gpu (the start
value), for another machine its cores, 0 when not known. returns ALPH_GONE
when there is no such place.

### `AlphPlaces_own__ptr`

```mettle
export fn AlphPlaces_own__ptr(p: AlphPlaces*, place: Word, times: AlphTimes*, kinds: Word) -> Word
```

Call it as `p->own(place, times, kinds)`, or `p.own(place, times, kinds)` on a value.

gives a far place times of its own: one entry of `times` for each of the
first `kinds` kinds. returns ALPH_GONE when there is no such far place.

### `AlphPlaces_look__ptr`

```mettle
export fn AlphPlaces_look__ptr(p: AlphPlaces*, a: AlphActor*, place: Word) -> Word
```

Call it as `p->look(a, place)`, or `p.look(a, place)` on a value.

has a far place look for jobs out too long; use it when timers may have run
out.

### `AlphPlaces_far__ptr`

```mettle
export fn AlphPlaces_far__ptr(p: AlphPlaces*, kind: Word, worker: Word)
```

Call it as `p->far(kind, worker)`, or `p.far(kind, worker)` on a value.

far_at for a program with one far place: its first.

### `AlphPlaces_clock__ptr`

```mettle
export fn AlphPlaces_clock__ptr(p: AlphPlaces*, time: AlphTime*)
```

Call it as `p->clock(time)`, or `p.clock(time)` on a value.

gives the places a clock: a far job not answered in eight times its usual
time (one second at least) is placed again. without a clock a far job whose
request or answer was lost waits for ever.

### `AlphPlaces_net__ptr`

```mettle
export fn AlphPlaces_net__ptr(p: AlphPlaces*, link: AlphLink*)
```

Call it as `p->net(link)`, or `p.net(link)` on a value.

gives the places the link so a far job can carry bytes. give the link its
parcels first. the worker gets ALPH_WORK_BYTES with a parcel and gives it
back to its link when read.

### `AlphPlaces_add__ptr`

```mettle
export fn AlphPlaces_add__ptr(p: AlphPlaces*, way: Word) -> AlphPlace*
```

Call it as `p->add(way)`, or `p.add(way)` on a value.

a new place that runs jobs one way. spawn alph_place_run with it as the
state, then put the pid in it. returns 0 when there is no room.

### `AlphPlaces_on_core__ptr`

```mettle
export fn AlphPlaces_on_core__ptr(p: AlphPlaces*, cores: AlphCores*, core: Word,
                                  way: Word) -> Word
```

Call it as `p->on_core(cores, core, way)`, or `p.on_core(cores, core, way)` on a value.

a new place on one core; a gpu's place needs a core to itself, as a gpu
belongs to the thread that opened it. returns its pid, 0 when the core or the
places are full. set places up one at a time.

### `AlphPlaces_ask__ptr`

```mettle
export fn AlphPlaces_ask__ptr(p: AlphPlaces*, a: AlphActor*, job: AlphJob*) -> Word
```

Call it as `p->ask(a, job)`, or `p.ask(a, job)` on a value.

sends a job to the place where it should finish first; set kind, size and
home first. the job is alph's until its ALPH_DONE answer. returns ALPH_FULL
when that place's mailbox is full, ALPH_GONE when no place can run the kind.

### `AlphPlaces_offer__ptr`

```mettle
export fn AlphPlaces_offer__ptr(p: AlphPlaces*, a: AlphActor*, job: AlphJob*) -> Word
```

Call it as `p->offer(a, job)`, or `p.offer(a, job)` on a value.

like ask, but a job that would only wait at every place is not sent:
ALPH_FULL. offer it again when an answer to another job is back.

### `alph_place_run`

```mettle
export fn alph_place_run(a: AlphActor*, m: AlphMsg*) -> Word
```

the handler of every place.

## alph/place/words

the messages between a machine that hands out work and a worker on another
machine.

to a worker on another machine: arg is the job's in.

```mettle
export const ALPH_WORK: Word = -13;
```

its answer: arg is the job's out, with the same ref.

```mettle
export const ALPH_WORKED: Word = -14;
```

as ALPH_WORK, for a job with bytes: arg is a parcel.

```mettle
export const ALPH_WORK_BYTES: Word = -17;
```

as ALPH_WORKED, for bytes given back: arg is a parcel, its first 8 bytes the
out.

```mettle
export const ALPH_WORKED_BYTES: Word = -20;
```

a worker's answer when it cannot take the job: arg is ALPH_FULL for now,
ALPH_GONE for never.

```mettle
export const ALPH_REFUSED: Word = -18;
```

as ALPH_WORK, for a job that must not be done twice (see alph/place/once).

```mettle
export const ALPH_WORK_ONCE: Word = -21;
```

to a worker before the first ALPH_WORK_ONCE: a new run of refs starts at ref.

```mettle
export const ALPH_HELLO: Word = -22;
```

as ALPH_WORK_BYTES, for bytes beyond a parcel: arg is a long buffer, 0 if
they did not fit.

```mettle
export const ALPH_WORK_LONG: Word = -23;
```

as ALPH_WORKED_BYTES, the same way.

```mettle
export const ALPH_WORKED_LONG: Word = -24;
```

the name of the worker for a shared kind is this plus the kind.

```mettle
export const ALPH_SHARED: Word = 1073741824;
```

as ALPH_WORK_ONCE with bytes, as ALPH_WORK_BYTES and ALPH_WORK_LONG carry them.

```mettle
export const ALPH_WORK_ONCE_BYTES: Word = -28;
export const ALPH_WORK_ONCE_LONG: Word = -29;
```

## alph/place/once

what a worker remembers so that a job sent as ALPH_WORK_ONCE is never done
twice.

new: do it, then call done or undo.

```mettle
export const ALPH_ONCE_RUN: Word = 0;
```

done before: answer again with what it gave.

```mettle
export const ALPH_ONCE_DONE: Word = 1;
```

being done now: say nothing.

```mettle
export const ALPH_ONCE_BUSY: Word = 2;
```

an old copy: say nothing.

```mettle
export const ALPH_ONCE_OLD: Word = 3;
```

not of this asker's run: refuse with ALPH_LOST.

```mettle
export const ALPH_ONCE_STRANGER: Word = 4;
```

### `AlphOnce`

```mettle
export struct AlphOnce {
  asker: Word[8];
  floor: Word[8];
  last: Word[8];
  ref: Word[32];
  out: Word[32];
  busy: Word[32];
  clock: Word;
}
```

eight askers, four jobs each. a ref is a run in the high bits and a number
in the low twelve. the way must deliver no message twice.

### `AlphOnce_init__ptr`

```mettle
export fn AlphOnce_init__ptr(o: AlphOnce*)
```

Call it as `o->init()`, or `o.init()` on a value.

no asker is known after this.

### `AlphOnce_hello__ptr`

```mettle
export fn AlphOnce_hello__ptr(o: AlphOnce*, from: Word, h: Word) -> bool
```

Call it as `o->hello(from, h)`, or `o.hello(from, h)` on a value.

a new run of refs starts at h and that asker's jobs are forgotten. false when
no row is free: say hello again.

### `AlphOnce_seen__ptr`

```mettle
export fn AlphOnce_seen__ptr(o: AlphOnce*, from: Word, ref: Word, out: Word*) -> Word
```

Call it as `o->seen(from, ref, out)`, or `o.seen(from, ref, out)` on a value.

what to do with a job: one of the ALPH_ONCE values. for ALPH_ONCE_DONE *out
is what the job gave when it was done.

### `AlphOnce_begin__ptr`

```mettle
export fn AlphOnce_begin__ptr(o: AlphOnce*, from: Word, ref: Word)
```

Call it as `o->begin(from, ref)`, or `o.begin(from, ref)` on a value.

call only after seen said ALPH_ONCE_RUN. the fifth job for an asker moves the
floor up.

### `AlphOnce_done__ptr`

```mettle
export fn AlphOnce_done__ptr(o: AlphOnce*, from: Word, ref: Word, out: Word)
```

Call it as `o->done(from, ref, out)`, or `o.done(from, ref, out)` on a value.

records what the job gave.

### `AlphOnce_undo__ptr`

```mettle
export fn AlphOnce_undo__ptr(o: AlphOnce*, from: Word, ref: Word)
```

Call it as `o->undo(from, ref)`, or `o.undo(from, ref)` on a value.

forgets a job that had no room, so a copy sent again may run.

## alph/life/life

lives: what happens when an actor ends. a handler that returns non-zero ends
its actor with that return as the reason (ALPH_END when finished, else
failed).

to a watcher: from is the actor, arg the reason, ref the watch.

```mettle
export const ALPH_ENDED: Word = -7;
```

### `AlphWatch`

```mettle
export struct AlphWatch {
  ref: Word;      // 0 while the slot is free
  watcher: Word;
  target: Word;
  owed: Word;     // the target ended and the watcher's mailbox was full
  reason: Word;
  far: Word;      // made for a watcher on another machine, with its ref
}
```

one watch: who is told when which actor ends.

### `AlphKeep`

```mettle
export struct AlphKeep {
  pid: Word;      // 0 while the slot is free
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
}
```

the watches and the kept actors of one set of cores.

### `AlphLife_settle__ptr`

```mettle
export fn AlphLife_settle__ptr(l: AlphLife*)
```

Call it as `l->settle()`, or `l.settle()` on a value.

tells every watcher owed word because its mailbox was full. alph calls it
whenever something ends or is watched; nothing calls it when a mailbox
empties, so a program that fills its watchers' mailboxes calls it from time
to time.

### `AlphLife_init__ptr`

```mettle
export fn AlphLife_init__ptr(l: AlphLife*, cores: AlphCores*, watches: AlphWatch*, watch_room: Word,
                             keeps: AlphKeep*, keep_room: Word)
```

Call it as `l->init(cores, watches, watch_room, keeps, keep_room)`, or `l.init(cores, watches, watch_room, keeps, keep_room)` on a value.

watches holds watch_room watches, keeps holds keep_room keeps. call it
after the cores are set up and before they run.

### `AlphLife_watch__ptr`

```mettle
export fn AlphLife_watch__ptr(l: AlphLife*, watcher: Word, target: Word) -> Word
```

Call it as `l->watch(watcher, target)`, or `l.watch(watcher, target)` on a value.

has watcher sent ALPH_ENDED when target ends. returns the watch's ref (above
0), ALPH_GONE when target is already gone, ALPH_FULL when every watch is in
use. a target on another machine ends for its watchers when its machine is
lost.

### `AlphLife_watch_as__ptr`

```mettle
export fn AlphLife_watch_as__ptr(l: AlphLife*, watcher: Word, target: Word, ref: Word) -> Word
```

Call it as `l->watch_as(watcher, target, ref)`, or `l.watch_as(watcher, target, ref)` on a value.

a watch for a watcher on another machine, under the ref that machine chose:
its door asks for it. returns ALPH_OK, ALPH_GONE when the target is already
gone, ALPH_FULL when every watch is in use.

### `AlphLife_ended_far__ptr`

```mettle
export fn AlphLife_ended_far__ptr(l: AlphLife*, target: Word, ref: Word, reason: Word)
```

Call it as `l->ended_far(target, ref, reason)`, or `l.ended_far(target, ref, reason)` on a value.

an actor watched on another machine ended there: its door says so.

### `AlphLife_unwatch__ptr`

```mettle
export fn AlphLife_unwatch__ptr(l: AlphLife*, ref: Word) -> Word
```

Call it as `l->unwatch(ref)`, or `l.unwatch(ref)` on a value.

stops watching. ALPH_GONE when the watch is over or its message is on the
way.

### `AlphLife_keep__ptr`

```mettle
export fn AlphLife_keep__ptr(l: AlphLife*, pid: Word, reset: fn(rawptr) -> void,
                             times: Word) -> Word
```

Call it as `l->keep(pid, reset, times)`, or `l.keep(pid, reset, times)` on a value.

when its handler fails, reset is called on its state and it goes on with the
same pid and mail, up to times times (keeping again sets times anew); then it
ends like any other. returns ALPH_FULL when every keep is in use, ALPH_GONE
when the actor is not on these cores or not alive.

### `AlphLife_lost__ptr`

```mettle
export fn AlphLife_lost__ptr(l: AlphLife*, first: Word, count: Word)
```

Call it as `l->lost(first, count)`, or `l.lost(first, count)` on a value.

a machine was lost: every actor watched on its places ends with ALPH_LOST,
and the watches kept here for its watchers are over. first and count are the
machine's places, as a link's ALPH_DOWN gives them.

## alph/record/record

a record of the last messages a node ran, for after something went wrong;
needs a port with ALPH_ON_RUN.

### `AlphSeen`

```mettle
export struct AlphSeen {
  to: Word;
  tag: Word;
  from: Word;
  arg: Word;
  ref: Word;
  at: Word;  // when, by the record's clock; 0 without one
}
```

one message that was run.

### `AlphRecordHead`

```mettle
export struct AlphRecordHead {
  mark: Word;
  room: Word;   // entries it holds, a power of two
  count: Word;
  place: Word;
  per_ms: Word; // the clock's steps in a millisecond; 0 with no clock
  stamp: Word;
  now: Word;    // when the time was this, in nanoseconds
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

one node's record: its memory and the clock that stamps entries.

### `AlphRecord_init__ptr`

```mettle
export fn AlphRecord_init__ptr(r: AlphRecord*, memory: uint8*, bytes: Word) -> Word
```

Call it as `r->init(memory, bytes)`, or `r.init(memory, bytes)` on a value.

sets up an empty record in memory of that many bytes. returns how many
messages it holds (a power of two, 48 bytes each after the first 64), 0 when
none fits: such a record is not to be read.

### `AlphRecord_open__ptr`

```mettle
export fn AlphRecord_open__ptr(r: AlphRecord*, memory: uint8*, bytes: Word) -> Word
```

Call it as `r->open(memory, bytes)`, or `r.open(memory, bytes)` on a value.

reads a record left in memory by another program or by this one before a
restart. returns how many messages it holds, or -1 when the memory is not a
record.

### `AlphRecord_timed__ptr`

```mettle
export fn AlphRecord_timed__ptr(r: AlphRecord*, clock: fn() -> Word, per_ms: Word)
```

Call it as `r->timed(clock, per_ms)`, or `r.timed(clock, per_ms)` on a value.

stamps every entry with what clock returns, called once a message; per_ms is
its steps in a millisecond.

### `AlphRecord_at__ptr`

```mettle
export fn AlphRecord_at__ptr(r: AlphRecord*, stamp: Word, now: Word)
```

Call it as `r->at(stamp, now)`, or `r.at(stamp, now)` on a value.

says what time it was, in nanoseconds, when the clock read stamp. say it
again whenever the time is known better.

### `AlphRecord_when__ptr`

```mettle
export fn AlphRecord_when__ptr(r: AlphRecord*, s: AlphSeen*) -> Word
```

Call it as `r->when(s)`, or `r.when(s)` on a value.

when an entry ran, in nanoseconds of the time given with at. only for a
record with a clock.

### `AlphRecord_bytes__ptr`

```mettle
export fn AlphRecord_bytes__ptr(r: AlphRecord*) -> Word
```

Call it as `r->bytes()`, or `r.bytes()` on a value.

how many bytes of its memory the record uses: where the next record starts.

### `AlphRecord_on__ptr`

```mettle
export fn AlphRecord_on__ptr(r: AlphRecord*, n: AlphNode*)
```

Call it as `r->on(n)`, or `r.on(n)` on a value.

starts recording what a node runs: call it before the node runs. a node has
one record.

### `AlphRecord_held__ptr`

```mettle
export fn AlphRecord_held__ptr(r: AlphRecord*) -> Word
```

Call it as `r->held()`, or `r.held()` on a value.

how many messages the record holds.

### `AlphRecord_count__ptr`

```mettle
export fn AlphRecord_count__ptr(r: AlphRecord*) -> Word
```

Call it as `r->count()`, or `r.count()` on a value.

how many messages were recorded since it was set up, forgotten ones too.

### `AlphRecord_back__ptr`

```mettle
export fn AlphRecord_back__ptr(r: AlphRecord*, back: Word) -> AlphSeen*
```

Call it as `r->back(back)`, or `r.back(back)` on a value.

the message run back messages before the last: 0 is the last. back must be
less than held.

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

reads the records one after another in memory, up to most. returns how many
there are.

## alph/record/file

a record's memory is a file that outlives the program (under /dev/shm: memory
only, lost at restart), its clock the cpu's cycle count.

### `alph_record_file`

```mettle
export fn alph_record_file(path: cstring, bytes: Word, length: Word*) -> uint8*
```

opens a file as memory, making it when missing: bytes above 0 makes it that
long, 0 takes it as long as it is. puts the length in *length. returns 0 when
the file cannot be opened.

### `alph_record_stamp`

```mettle
export fn alph_record_stamp() -> Word
```

a clock for a record: the cpu's count.

### `alph_record_per_ms`

```mettle
export fn alph_record_per_ms() -> Word
```

how far that clock goes in a millisecond, measured by sleeping two
milliseconds.

## alph/record/show

prints what records hold.

### `alph_record_show`

```mettle
export fn alph_record_show(r: AlphRecord*, records: Word, most: Word)
```

prints the last `most` messages of up to 64 records, oldest first, one to a
line: microseconds before the last, actor as place:slot.turn, tag, arg, ref
and sender. records with clocks are read as one in running order, else one
after another.

## alph/name/name

names: a number a program chooses for a pid it wants found, kept in the
caller's array.

### `AlphName`

```mettle
export struct AlphName {
  name: Word;
  pid: Word;  // 0 while the slot is free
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
export fn AlphNames_set__ptr(n: AlphNames*, name: Word, pid: Word) -> Word
```

Call it as `n->set(name, pid)`, or `n.set(name, pid)` on a value.

gives a pid a name, or moves the name to another pid. returns ALPH_FULL when
every name is in use.

### `AlphNames_get__ptr`

```mettle
export fn AlphNames_get__ptr(n: AlphNames*, name: Word) -> Word
```

Call it as `n->get(name)`, or `n.get(name)` on a value.

the pid with this name, or 0.

### `AlphNames_forget__ptr`

```mettle
export fn AlphNames_forget__ptr(n: AlphNames*, name: Word)
```

Call it as `n->forget(name)`, or `n.forget(name)` on a value.

takes a name away. it is not taken away when its actor ends: sends to it are
then refused as for any gone actor.

## alph/door/door

the door: the first actor of a machine, at a pid any other machine can work
out, through which actors find and watch other machines' actors by message.

### `AlphDoor`

```mettle
export struct AlphDoor {
  cores: AlphCores*;
  link: AlphLink*;
  names: AlphNames*;
  life: AlphLife*;
  pid: Word;
  tell: Word;  // the actor told of machines coming and going, 0 for none
}
```

a machine's door and the layers it answers from.

### `AlphDoor_init__ptr`

```mettle
export fn AlphDoor_init__ptr(d: AlphDoor*, cores: AlphCores*, link: AlphLink*, names: AlphNames*,
                             life: AlphLife*) -> Word
```

Call it as `d->init(cores, link, names, life)`, or `d.init(cores, link, names, life)` on a value.

it must be the first actor spawned on the cores, after the link, names and
lives are set up and before the link starts. returns its pid, or ALPH_GONE
when it was not the first.

### `AlphDoor_tell__ptr`

```mettle
export fn AlphDoor_tell__ptr(d: AlphDoor*, pid: Word)
```

Call it as `d->tell(pid)`, or `d.tell(pid)` on a value.

the actor sent ALPH_UP and ALPH_DOWN as machines come and go.

### `AlphDoor_find__ptr`

```mettle
export fn AlphDoor_find__ptr(d: AlphDoor*, a: AlphActor*, place: Word, name: Word) -> Word
```

Call it as `d->find(a, place, name)`, or `d.find(a, place, name)` on a value.

asks the machine with a place for the pid behind a name. the answer is
ALPH_HERE with the ref this returns: arg is the pid, 0 for no such name.
returns ALPH_GONE when no machine has the place or it cannot be reached.

### `AlphDoor_watch__ptr`

```mettle
export fn AlphDoor_watch__ptr(d: AlphDoor*, watcher: Word, target: Word) -> Word
```

Call it as `d->watch(watcher, target)`, or `d.watch(watcher, target)` on a value.

has watcher sent ALPH_ENDED when target ends, wherever it is. returns the
watch's ref, ALPH_FULL when every watch is in use or the way is full,
ALPH_GONE when target or its machine is unreachable. a target gone already on
another machine ends with reason ALPH_GONE, one without a watch left there
with ALPH_FULL, a lost machine's actors with ALPH_LOST.

## alph/door/words

what is said to a door and what it says back, apart from the door so a board
too small for a door can answer.

```mettle
export const ALPH_WHERE: Word = -10;  // to a door: arg is a name
```

from a door: arg is the pid with that name, or 0; it comes as from that
actor.

```mettle
export const ALPH_HERE: Word = -11;
```

### `alph_door_of`

```mettle
export fn alph_door_of(first: Word) -> Word
```

the pid of the door on the machine whose places start at first.

## alph/link/link

links: other machines as places. messages to a machine are numbered and sent
again until it has them, so they arrive once and in order.

to the watcher: arg is the first place of a machine that is reachable.

```mettle
export const ALPH_UP: Word = -4;
```

to the watcher: arg is the first place of a machine that is lost.

```mettle
export const ALPH_DOWN: Word = -5;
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
  to: Word;
  from: Word;
  tag: Word;
  ref: Word;
  at: Word;
  next: AlphLong*;
  // a word that goes with the bytes: set it before send_long.
  word: Word;
}
```

the bytes of a long message, and while it is on its way out, the message.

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
  life: uint32;  // which run of that machine this is, 0 before it is heard
  alive: Word;
  told: Word;
  told_life: uint32;
  seen: Word;
  gate: AlphGate;     // the rest is shared by senders and the link's thread
  sent: uint32;
  acked: uint32;
  // on a sealed link: the count of the last datagram taken from it, and when
  // the latest run of it ever heard began, so nothing recorded can be played
  // again.
  heard: Word;
  newest: Word;
  got: uint32;
  owed: Word;
  waiting_since: Word;
  // the last message put on the wire: later ones are held back for a moment.
  wired: uint32;
  // the message last said to be missing: said once, then left to the sender's
  // clock.
  missed: uint32;
  // when, in ns, to send again what found a mailbox full, 0 for not waiting.
  hurry: Word;
  hurry_wait: Word;
  // the message being refused because its actor has no room, and since when.
  stuck: uint32;
  stuck_at: Word;
  again_ms: Word;
  // the messages it has not yet said it has, with the bytes of those that carry
  // any (for a piece of a long message where its bytes are, for the mail that
  // ends one the long to give back).
  window: AlphPacket[64];
  held: AlphParcel*[64];
  part: uint8*[64];
  ends: AlphLong*[64];
  longs: AlphLong*;
  longs_last: AlphLong*;
  filling: AlphLong*;
  // one is arriving that cannot be taken: its bytes are dropped.
  skipping: Word;
}
```

another machine: its places, its address, and how far messages to and from it
have got.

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
  watcher: Word;
  thread: int64;
  stopping: int32;
  port: int64;    // the port the wire is open on, 0 when it is not
  resent: Word;
  // for tests: one in so many messages is not sent the first time.
  lose: Word;
  lost: Word;
  deaf: Word;     // for tests: hears nothing while this is set
  // a sealed link: seal makes a datagram for the machine whose first place is
  // given, open reverses it and says who sent it and which datagram of theirs
  // it is, or -1 for one the seal kept for itself. set by src/seal.
  seal: fn(rawptr, Word, uint8*, uint8*, int64) -> int64;
  open: fn(rawptr, uint8*, uint8*, int64, uint32*, Word*, Word*) -> int64;
  sealer: rawptr;
  // whether the seal holds a key for the machine whose first place is given,
  // 0 for any. a beacon from a machine with none is not heard.
  known: fn(rawptr, Word) -> bool;
  // where the datagram being opened came from.
  from_ip: uint32;
  from_port: int64;
  // beacons: this machine's address said on a shared port once a second, and
  // others' heard there. find is told of a machine heard of for the first
  // time; without it the link adds the machine itself.
  beacon: AlphWire;
  beacon_port: int64;
  beacon_ip: uint32;
  beacon_at: Word;
  find: fn(rawptr, Word, Word, uint32, int64) -> void;
  finder: rawptr;
  told_of: Word[8];
  told_count: Word;
  refused: Word;
  // messages left to be sent again because their actor had no room, and
  // messages dropped after half a second of it.
  full: Word;
  shed: Word;
  // mail for a place that is neither on these cores nor a peer's goes to beyond
  // if it is set (a board on a serial line).
  beyond: fn(AlphLink*, Word, AlphMsg*) -> Word;
  beyond_ctx: rawptr;
  parcels: AlphParcel*;
  parcel_room: Word;
  parcel_free: Word;
  parcel_next: Word;
  parcel_gate: AlphGate;
  longs: AlphLong*;
  long_room: Word;
  skipped: Word;
  // not 0: short messages are held back, to go several to a datagram.
  unsent: int32;
  unsent_at: Word;
  shared: Word;
}
```

this machine's link to the others. a peer quiet for half a second is down:
sends to it return ALPH_GONE and the watcher is told.

### `AlphLink_release__ptr`

```mettle
export fn AlphLink_release__ptr(l: AlphLink*, parcel: AlphParcel*)
```

Call it as `l->release(parcel)`, or `l.release(parcel)` on a value.

gives a parcel back to the pool. the actor it was sent to calls this on its
own machine's link when it has read it. a machine whose actors keep every
parcel takes no more bytes.

### `AlphLink_free__ptr`

```mettle
export fn AlphLink_free__ptr(l: AlphLink*, buffer: AlphLong*)
```

Call it as `l->free(buffer)`, or `l.free(buffer)` on a value.

gives a long buffer back to the pool. the actor a long message was sent to
calls it when it has read the bytes, and so does a program that took a buffer
(long) and did not send it.

### `AlphLink_flush__ptr`

```mettle
export fn AlphLink_flush__ptr(l: AlphLink*)
```

Call it as `l->flush()`, or `l.flush()` on a value.

sends what is held back for every peer. a node calls it when it next looks
for mail, and the link's thread within a few milliseconds. a handler that
runs long calls it to get what it sent out before it returns.

### `AlphLink_moved__ptr`

```mettle
export fn AlphLink_moved__ptr(l: AlphLink*, place: Word, ip: uint32, port: int64)
```

Call it as `l->moved(place, ip, port)`, or `l.moved(place, ip, port)` on a value.

a machine whose datagram opened under its key sent it from ip and port: what
it sends next goes there. call it only on the link's own thread.

### `AlphLink_beacon__ptr`

```mettle
export fn AlphLink_beacon__ptr(l: AlphLink*, port: int64, ip: uint32) -> Word
```

Call it as `l->beacon(port, ip)`, or `l.beacon(port, ip)` on a value.

says this machine's address once a second to ip (255.255.255.255 for the
lan, 127.255.255.255 for this machine) on port, and learns others' there.
call it before start. ALPH_GONE when the port cannot be had.

### `AlphLink_init__ptr`

```mettle
export fn AlphLink_init__ptr(l: AlphLink*, cores: AlphCores*, first: Word, peers: AlphPeer*,
                             room: Word)
```

Call it as `l->init(cores, first, peers, room)`, or `l.init(cores, first, peers, room)` on a value.

makes the cores one machine among several; its places start at first. peers
holds room peers. call it before the first spawn.

### `AlphLink_peer__ptr`

```mettle
export fn AlphLink_peer__ptr(l: AlphLink*, first: Word, count: Word, ip: uint32,
                             port: int64) -> Word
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
export fn AlphLink_send_bytes__ptr(l: AlphLink*, from: Word, to: Word, tag: Word, ref: Word,
                                   bytes: uint8*, count: Word) -> Word
```

Call it as `l->send_bytes(from, to, tag, ref, bytes, count)`, or `l.send_bytes(from, to, tag, ref, bytes, count)` on a value.

sends a message with up to ALPH_PARCEL_BYTES bytes; the actor gets a parcel
in arg and gives it back with release. returns ALPH_FULL when parcels are
short (half the pool is kept for arrivals) or too much waits for that
machine, ALPH_GONE when the actor cannot be reached or the bytes are too
many.

### `AlphLink_longs__ptr`

```mettle
export fn AlphLink_longs__ptr(l: AlphLink*, longs: AlphLong*, room: Word, memory: uint8*,
                              each: Word)
```

Call it as `l->longs(longs, room, memory, each)`, or `l.longs(longs, room, memory, each)` on a value.

gives the link its long buffers: room of them, each of `each` bytes, in
`memory`, which must hold room times each. without any, nothing over
ALPH_PARCEL_BYTES is carried. call it before start.

### `AlphLink_long__ptr`

```mettle
export fn AlphLink_long__ptr(l: AlphLink*) -> AlphLong*
```

Call it as `l->long()`, or `l.long()` on a value.

a long buffer to fill and send (send_long), or 0 when too few are free (half
the pool is kept for arrivals). put the bytes in ->bytes, up to ->room, and
how many in ->count. give it back with free if it is not sent.

### `AlphLink_send_long__ptr`

```mettle
export fn AlphLink_send_long__ptr(l: AlphLink*, from: Word, to: Word, tag: Word, ref: Word,
                                  buffer: AlphLong*) -> Word
```

Call it as `l->send_long(from, to, tag, ref, buffer)`, or `l.send_long(from, to, tag, ref, buffer)` on a value.

sends the bytes of a long buffer to an actor on another machine, which gets a
long buffer of its own in arg (0 when none there is big enough) and gives it
back with free. the buffer is the link's from ALPH_OK on. a short message
sent after it can arrive before it. returns ALPH_GONE, buffer still the
caller's, when the machine cannot be reached.

### `AlphLink_send_much__ptr`

```mettle
export fn AlphLink_send_much__ptr(l: AlphLink*, from: Word, to: Word, tag: Word, ref: Word,
                                  bytes: uint8*, count: Word) -> Word
```

Call it as `l->send_much(from, to, tag, ref, bytes, count)`, or `l.send_much(from, to, tag, ref, bytes, count)` on a value.

sends a message with any number of bytes: in a parcel when they fit, else
copied into a long buffer. returns as send_bytes does, and ALPH_BIG when no
long buffer here holds them.

### `AlphLink_send_with__ptr`

```mettle
export fn AlphLink_send_with__ptr(l: AlphLink*, from: Word, to: Word, tag: Word, ref: Word,
                                  word: Word, bytes: uint8*, count: Word) -> Word
```

Call it as `l->send_with(from, to, tag, ref, word, bytes, count)`, or `l.send_with(from, to, tag, ref, word, bytes, count)` on a value.

as send_much, with a word the actor reads from the parcel's or the long
buffer's ->word.

### `AlphLink_through__ptr`

```mettle
export fn AlphLink_through__ptr(l: AlphLink*, peer: Word, first: Word, count: Word) -> Word
```

Call it as `l->through(peer, first, count)`, or `l.through(peer, first, count)` on a value.

says that places first, first + 1, ... are reached through the peer whose
places start at peer (a board on its serial line). returns ALPH_GONE when
there is no such peer.

### `AlphLink_watch__ptr`

```mettle
export fn AlphLink_watch__ptr(l: AlphLink*, pid: Word)
```

Call it as `l->watch(pid)`, or `l.watch(pid)` on a value.

the actor told on ALPH_UP and ALPH_DOWN. set it before start.

### `AlphLink_start__ptr`

```mettle
export fn AlphLink_start__ptr(l: AlphLink*, port: int64) -> Word
```

Call it as `l->start(port)`, or `l.start(port)` on a value.

listens on a port and starts telling the peers this machine is alive. add the
peers first. returns ALPH_GONE when the port cannot be had.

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

seals: a link only holders of one key can read or speak on, each datagram
encrypted and signed with xchacha20-poly1305.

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

a sealed link's key (32 bytes, the same on every machine) and its count of
datagrams sent. any holder can speak as any machine; sizes, timing and who
talks to whom are not hidden.

### `AlphSeal_init__ptr`

```mettle
export fn AlphSeal_init__ptr(s: AlphSeal*, link: AlphLink*, key: uint8*) -> Word
```

Call it as `s->init(link, key)`, or `s.init(link, key)` on a value.

seals a link with a 32 byte key. call it once, after the link's init and
before its start. returns ALPH_GONE when the link is sealed already or the
system gave no random bytes.

### `AlphSeal_make__ptr`

```mettle
export fn AlphSeal_make__ptr(s: AlphSeal*, out: uint8*, plain: uint8*, count: int64) -> int64
```

Call it as `s->make(out, plain, count)`, or `s.make(out, plain, count)` on a value.

a datagram sealed as this machine would seal it: for tests.

## alph/seal/pairs

seals with a key per machine: each pair of machines agrees its keys with a
noise kk handshake (Noise_KK_25519_ChaChaPoly_SHA256) when one of them first
has something to send.

### `AlphPair`

```mettle
export struct AlphPair {
  first: Word;
  public: CrX25519Public;
  ss: CrX25519Shared;
  ready: Word;
  send: CrKey32;
  recv: CrKey32;
  // a responder's keys, used once a datagram under them shows the initiator
  // holds them too.
  next: Word;
  next_send: CrKey32;
  next_recv: CrKey32;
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
}
```

### `AlphSealPairs_init__ptr`

```mettle
export fn AlphSealPairs_init__ptr(p: AlphSealPairs*, link: AlphLink*, secret: uint8*,
                                  pairs: AlphPair*, room: Word) -> Word
```

Call it as `p->init(link, secret, pairs, room)`, or `p.init(link, secret, pairs, room)` on a value.

seals a link with this machine's 32 byte secret key. pairs has room for
that many other machines; give each with add. call it after the link's init
and before its start. ALPH_GONE when the link is sealed already or the key
or the system's random bytes fail.

### `AlphSealPairs_add__ptr`

```mettle
export fn AlphSealPairs_add__ptr(p: AlphSealPairs*, first: Word, public: uint8*) -> Word
```

Call it as `p->add(first, public)`, or `p.add(first, public)` on a value.

the machine whose places start at first holds the secret key of this 32
byte public key. ALPH_FULL when there is no room, ALPH_GONE for a bad key.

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

polls: a socket or other file descriptor sends a message when it is ready
(epoll on linux). handlers never wait: they read and write what can be done
now.

ready bits: ALPH_READ (or the other side closed), ALPH_WRITE, ALPH_ERROR (the
descriptor failed).

```mettle
export const ALPH_READ: Word = 1;
export const ALPH_WRITE: Word = 2;
export const ALPH_ERROR: Word = 4;
```

### `AlphEar`

```mettle
export struct AlphEar {
  fd: int64;     // -1 while the slot is free
  to: Word;
  tag: Word;
  owed: Word;    // what was ready when its actor had no room for the word
  // goes up each time the slot is given to a descriptor or taken back
  turn: uint32;
  // the next ear with word owed, -1 for the last, -2 when this one is not among
  // them
  after: int32;
}
```

one descriptor someone asked about. its ear is the one with its own number
when that is free (constant time), otherwise any free ear, found by search.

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
  born: Word;    // ears set up so far: the ones from here on were never used
  strays: Word;  // ears that hold a descriptor other than their own number
  // the first and last ear with word owed, -1 for none
  owing: int32;
  owing_last: int32;
  own: Word;
  rouser: int64;
  got: int64;    // events the node's sleep ended with, not yet told
  events: AlphEpollEvent[256];
}
```

the descriptors one node is waiting on.

### `AlphPoll_init__ptr`

```mettle
export fn AlphPoll_init__ptr(p: AlphPoll*, node: AlphNode*, ears: AlphEar*, room: Word) -> Word
```

Call it as `p->init(node, ears, room)`, or `p.init(node, ears, room)` on a value.

ears holds room ears, one for each descriptor asked about at a time. a thread
that sleeps in the kernel sends the messages through node. returns ALPH_GONE
when the kernel gave no epoll.

### `AlphPoll_init_wide__ptr`

```mettle
export fn AlphPoll_init_wide__ptr(p: AlphPoll*, node: AlphNode*, ears: AlphEar*,
                                  room: Word) -> Word
```

Call it as `p->init_wide(node, ears, room)`, or `p.init_wide(node, ears, room)` on a value.

as init, for a great many descriptors: an ear is set up when first reached,
so the array costs memory only as far as the descriptors go.

### `AlphPoll_init_own__ptr`

```mettle
export fn AlphPoll_init_own__ptr(p: AlphPoll*, node: AlphNode*, ears: AlphEar*,
                                 room: Word) -> Word
```

Call it as `p->init_own(node, ears, room)`, or `p.init_own(node, ears, room)` on a value.

as init_wide, with no thread between the kernel and the node: the node sleeps
on the descriptors when idle and looks between messages when busy. only this
node's own actors can be told, and want and forget are for its handlers. call
it before the node runs, and stop after it has stopped.

### `AlphPoll_want__ptr`

```mettle
export fn AlphPoll_want__ptr(p: AlphPoll*, fd: int64, what: Word, to: Word, tag: Word) -> Word
```

Call it as `p->want(fd, what, to, tag)`, or `p.want(fd, what, to, tag)` on a value.

asks for one message when fd is ready for reading (ALPH_READ), writing
(ALPH_WRITE) or either, with the given tag, fd in arg and in ref what it is
ready for (ALPH_ERROR if it failed). ask again for the next. returns
ALPH_FULL when every ear is in use, ALPH_GONE when the kernel refuses fd.

### `AlphPoll_hear__ptr`

```mettle
export fn AlphPoll_hear__ptr(p: AlphPoll*, fd: int64, what: Word, to: Word, tag: Word) -> Word
```

Call it as `p->hear(fd, what, to, tag)`, or `p.hear(fd, what, to, tag)` on a value.

asks for a message every time fd becomes ready (edge triggered), otherwise as
want. the actor must take all there is each time: read until a read gives
fewer bytes than it had room for, write until a write takes fewer than it was
given.

### `AlphPoll_forget__ptr`

```mettle
export fn AlphPoll_forget__ptr(p: AlphPoll*, fd: int64)
```

Call it as `p->forget(fd)`, or `p.forget(fd)` on a value.

stops asking about a descriptor. do this before closing it.

### `AlphPoll_stop__ptr`

```mettle
export fn AlphPoll_stop__ptr(p: AlphPoll*)
```

Call it as `p->stop()`, or `p.stop()` on a value.

no message is sent after this returns, and asking after it is refused.

## alph/file/file

file io for actors: helper threads make the calls that can block, and each
answer comes back as a message.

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
  to: Word;
  tag: Word;
  ref: Word;
  next: Word;
}
```

### `AlphFileHelper`

```mettle
export struct AlphFileHelper {
  files: AlphFiles*;
  thread: int64;
}
```

### `AlphFiles`

```mettle
export struct AlphFiles {
  cores: AlphCores*;
  asks: AlphFileAsk*;
  room: Word;
  free: Word;
  first: Word;
  last: Word;
  refs: Word;
  lock: int32;
  posted: int32;
  stopping: int32;
  helpers: Word;
  helper: AlphFileHelper[16];
}
```

### `AlphFiles_init__ptr`

```mettle
export fn AlphFiles_init__ptr(f: AlphFiles*, cores: AlphCores*, asks: AlphFileAsk*, room: Word,
                              helpers: Word)
```

Call it as `f->init(cores, asks, room, helpers)`, or `f.init(cores, asks, room, helpers)` on a value.

asks has room for that many calls in flight; helpers is at most 16.

### `AlphFiles_stop__ptr`

```mettle
export fn AlphFiles_stop__ptr(f: AlphFiles*)
```

Call it as `f->stop()`, or `f.stop()` on a value.

no answer comes after this returns.

### `AlphFiles_open__ptr`

```mettle
export fn AlphFiles_open__ptr(f: AlphFiles*, a: AlphActor*, path: cstring, flags: Word, mode: Word,
                              tag: Word) -> Word
```

Call it as `f->open(a, path, flags, mode, tag)`, or `f.open(a, path, flags, mode, tag)` on a value.

each call returns the ref its answer will carry, or ALPH_FULL when every
ask is in use. the answer's arg is what the system call returned: -errno
on failure. path, other and bytes must stay as they are until it comes.

### `AlphFiles_close__ptr`

```mettle
export fn AlphFiles_close__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, tag: Word) -> Word
```

Call it as `f->close(a, fd, tag)`, or `f.close(a, fd, tag)` on a value.

### `AlphFiles_read__ptr`

```mettle
export fn AlphFiles_read__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, bytes: uint8*, count: Word,
                              at: Word, tag: Word) -> Word
```

Call it as `f->read(a, fd, bytes, count, at, tag)`, or `f.read(a, fd, bytes, count, at, tag)` on a value.

a read that the page cache can serve is done here, on the asking core, and
its answer is put straight in the asker's mailbox.

### `AlphFiles_write__ptr`

```mettle
export fn AlphFiles_write__ptr(f: AlphFiles*, a: AlphActor*, fd: int64, bytes: uint8*, count: Word,
                               at: Word, tag: Word) -> Word
```

Call it as `f->write(a, fd, bytes, count, at, tag)`, or `f.write(a, fd, bytes, count, at, tag)` on a value.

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
export fn AlphFiles_rename__ptr(f: AlphFiles*, a: AlphActor*, from: cstring, to: cstring,
                                tag: Word) -> Word
```

Call it as `f->rename(a, from, to, tag)`, or `f.rename(a, from, to, tag)` on a value.

replaces `to` if it is there.

### `AlphFiles_remove__ptr`

```mettle
export fn AlphFiles_remove__ptr(f: AlphFiles*, a: AlphActor*, path: cstring, tag: Word) -> Word
```

Call it as `f->remove(a, path, tag)`, or `f.remove(a, path, tag)` on a value.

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

the same on one address (a.b.c.d as one number, 0 for all), with room for
`waiting` unaccepted connections. port 0 takes any free port: alph_tcp_port
says which.

### `alph_tcp_port`

```mettle
export fn alph_tcp_port(fd: int64) -> int64
```

the port a socket is on, or ALPH_BROKEN.

### `alph_tcp_accept`

```mettle
export fn alph_tcp_accept(listener: int64) -> int64
```

returns the next waiting connection, ALPH_LATER when none is, or ALPH_BROKEN.

### `alph_tcp_connect`

```mettle
export fn alph_tcp_connect(ip: uint32, port: int64) -> int64
```

starts a connection to ip (a.b.c.d as one number). it is made once the socket
is ready for writing and alph_tcp_failed is false. ALPH_BROKEN when it could
not start.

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

### `alph_close`

```mettle
export fn alph_close(fd: int64)
```

closes a descriptor.

## port/proc (host port)

other programs: start one and get a descriptor that is ready for reading when
it has ended.

```mettle
export const ALPH_RUNNING: int64 = -1;  // the program has not ended yet
export const ALPH_NO_PROGRAM: int64 = -2;  // the program could not be started
```

### `alph_proc_env`

```mettle
export fn alph_proc_env(envp: cstring*)
```

the environment programs are started with: what main was given, as
argv + argc + 1. without it they get only a PATH.

### `alph_proc_start`

```mettle
export fn alph_proc_start(command: cstring) -> int64
```

starts a command with /bin/sh -c. returns a descriptor that is ready for
reading once the program has ended, or ALPH_NO_PROGRAM. close it when the
result has been read.

### `alph_proc_result`

```mettle
export fn alph_proc_result(fd: int64) -> int64
```

the exit status (0 to 255), or 128 plus the signal; ALPH_RUNNING while it
runs. call it once per program: it also lets the system forget the program.

### `alph_proc_wait`

```mettle
export fn alph_proc_wait(fd: int64) -> int64
```

waits for the program to end and returns its result as alph_proc_result does.
for a thread whose work is to run the program, not for a handler that others
wait behind.

## port/signal (host port)

signals as a descriptor, so that with src/poll a signal is a message.

```mettle
export const ALPH_SIGHUP: Word = 1;
export const ALPH_SIGINT: Word = 2;
export const ALPH_SIGTERM: Word = 15;
```

### `alph_signal_fd`

```mettle
export fn alph_signal_fd(mask: int64) -> int64
```

mask has bit n for signal n. call it before the cores run: their threads
inherit the block. returns the descriptor or -errno.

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
}
```

a udp socket.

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

listens on a port. recv gives up after wait_ms with nothing. false when
the port cannot be had.

### `AlphWire_open_shared__ptr`

```mettle
export fn AlphWire_open_shared__ptr(w: AlphWire*, port: int64) -> bool
```

Call it as `w->open_shared(port)`, or `w.open_shared(port)` on a value.

a socket that sends and hears broadcasts on a port other sockets on this
machine may listen on too.

### `AlphWire_send__ptr`

```mettle
export fn AlphWire_send__ptr(w: AlphWire*, ip: uint32, port: int64, bytes: uint8*,
                             count: int64) -> bool
```

Call it as `w->send(ip, port, bytes, count)`, or `w.send(ip, port, bytes, count)` on a value.

any thread may send. false when the datagram could not go out.

### `AlphWire_recv__ptr`

```mettle
export fn AlphWire_recv__ptr(w: AlphWire*, bytes: uint8*, room: int64, ip: uint32*,
                             port: int64*) -> int64
```

Call it as `w->recv(bytes, room, ip, port)`, or `w.recv(bytes, room, ip, port)` on a value.

the next datagram and who sent it. returns its length, or 0 when none came in
time.

### `AlphWire_recv_now__ptr`

```mettle
export fn AlphWire_recv_now__ptr(w: AlphWire*, bytes: uint8*, room: int64, ip: uint32*,
                                 port: int64*) -> int64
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

a line of bytes to one other machine over a two-way descriptor, such as a
serial port or a tcp connection.

### `alph_line_open`

```mettle
export fn alph_line_open(fd: int64)
```

adds a line on fd, which must wait when read (not be non-blocking). at most
four: a fifth takes the fourth's place. the new line is the one
alph_line_which names until the next opens.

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

lets the next sender have the line this thread holds.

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

sends what was put without waiting: a line whose other end is gone or full
drops the rest.

## port/serial (host port)

a serial device as a line of bytes, set to 8 data bits, no parity, 1 stop
bit, raw. give the descriptor to alph_line_open.

### `alph_serial_open`

```mettle
export fn alph_serial_open(path: cstring, baud: int64) -> int64
```

opens a serial device at `baud` bits a second. returns the descriptor, or a
negative number when it cannot be opened or set.

## alph/tether/tether

a tether: a node tied to one other machine by a line of bytes, such as a
board's serial port.

### `AlphKept`

```mettle
export struct AlphKept {
  to: Word;
  m: AlphMsg;
}
```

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

one end of a line: the node it serves and the message being taken off the
line. a message goes over once, so a lost byte loses it, unless both ends
make the line sure (AlphTether_sure).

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
  helper: Word;
  next: Word;     // 128 and its number while a message's header has come
  gate: AlphGate;
  frames: Word;
  resent: Word;
  lose: Word;     // for tests: about one frame in so many is not sent
  damage: Word;   // for tests: about one frame in so many has a byte changed
}
```

what a sure line keeps; a tether that is not sure has none of it.

### `AlphTether_send__ptr`

```mettle
export fn AlphTether_send__ptr(t: AlphTether*, to: Word, m: AlphMsg*) -> Word
```

Call it as `t->send(to, m)`, or `t.send(to, m)` on a value.

puts a message on the line, whoever it is for.

### `AlphTether_open__ptr`

```mettle
export fn AlphTether_open__ptr(t: AlphTether*, node: AlphNode*, first: Word, count: Word)
```

Call it as `t->open(node, first, count)`, or `t.open(node, first, count)` on a value.

starts the line for a node that is already placed; the other machine's places
are first, first + 1, ... whether mail is passed on (relay) is kept.

### `AlphTether_init__ptr`

```mettle
export fn AlphTether_init__ptr(t: AlphTether*, node: AlphNode*, place: Word, first: Word,
                               count: Word)
```

Call it as `t->init(node, place, first, count)`, or `t.init(node, place, first, count)` on a value.

ties a node, place `place`, to the machine at the other end of the port's
line, whose places are first, first + 1, ... call it before the first spawn.

### `AlphTether_keep__ptr`

```mettle
export fn AlphTether_keep__ptr(t: AlphTether*, to: Word, m: AlphMsg*) -> Word
```

Call it as `t->keep(to, m)`, or `t.keep(to, m)` on a value.

sends on a sure line: the message is kept and sent again until the other side
has it. returns ALPH_FULL when room messages are kept already. on a line that
is not sure it is send.

### `AlphTether_tick__ptr`

```mettle
export fn AlphTether_tick__ptr(t: AlphTether*)
```

Call it as `t->tick()`, or `t.tick()` on a value.

the line's clock: at least one side of a sure line calls it about as often as
a message goes there and back (20 to 100 ms on a serial line). kept messages
not acked for over a tick are sent again; after a quiet tick the other side
is asked to send again, waiting twice as long after each ask, up to 8 ticks.
does nothing on a line that is not sure.

### `AlphTether_sure__ptr`

```mettle
export fn AlphTether_sure__ptr(t: AlphTether*, s: AlphSure*, kept: AlphKept*, room: Word) -> Word
```

Call it as `t->sure(s, kept, room)`, or `t.sure(s, kept, room)` on a value.

makes the line sure: each message arrives once and in order while both ends
are up; what the line loses or damages is sent again. both ends call it,
after init or relay, and one calls tick. s is all 0; kept holds the messages
the other side lacks, room of them (1, 2, 4 ... 64; another room rounds
down). a restarted side drops what was kept for its last run. takes one actor
of the node; returns ALPH_FULL when none is left.

## alph/tether/relay

a relay passes mail between the link and a board on a serial line, both ways.

### `AlphTether_relay__ptr`

```mettle
export fn AlphTether_relay__ptr(t: AlphTether*, link: AlphLink*, first: Word, count: Word)
```

Call it as `t->relay(link, first, count)`, or `t.relay(link, first, count)` on a value.

puts the board on the line opened last (alph_line_open) behind the link; its
places are first, first + 1, ... call after the link's init and before its
start. linux only, at most four relays. a thread of its own writes the 64
message queue; when full, a sender gets ALPH_FULL and mail from another
machine is dropped. the board is reached by pid, never by name.

## port/board (mcu port)

what a board needs before alph runs on it; each other board has its own in
its port folder.

### `alph_board_start`

```mettle
export fn alph_board_start()
```

does what this board needs before anything else. call it first in main.

### `alph_board_fresh`

```mettle
export fn alph_board_fresh() -> Word
```

a number this board has not given before, for work done at most once
(alph/board/asks). the first call after a start waits for the next step of
qemu's 134 ms clock, so the number cannot repeat one from before a restart.
