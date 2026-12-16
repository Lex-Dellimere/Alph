#!/usr/bin/env bash
# check.sh: checks that docs/reference.md matches the doc comments in the source, then builds every
# tests/t_*.mettle and examples/*.mettle in each mode and runs it.
# a program passes when it exits 0. every test runs in debug and in release.
#
#   ./check.sh                  all tests and examples, then the board steps
#   ./check.sh --quick          every test and example in release only, then the board steps
#   ./check.sh --changed        only what the changes since the last pass can touch
#   ./check.sh tests/t_actor    one program (or several)
#   JOBS=4 ./check.sh           at most 4 builds or runs at once (default: one per CPU)
#   METTLE=/path/to/mettle ./check.sh
#
# every mode carries -s: without it the compiler emits inserted traps as an inline exit that alph's
# crash recovery cannot catch.
#
# order of work: build everything JOBS at a time, run the programs JOBS at a time except those in
# ALONE (one after another at the end), then the board steps one after another.
# results print in the order of a serial run (tests then examples, debug then release) once all
# programs have run.

set -u
started=$SECONDS
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT" || exit 2
METTLE="${METTLE:-$ROOT/../Mettle/bin/mettle}"
OUT="build/check"
# the pico2 board and its chip library come from the hal package.
HAL="${HAL:-$ROOT/../hal}"
PICO2=(--target riscv32-none --board "$HAL/src/board/pico2.mettle"
       -I "$OUT/inc" -I ports/pico2 -I ports/mcu)
MODES=("-s" "-s --release")
MCU_LIMIT=3072  # bytes: blink's whole RISC-V image, board startup included
TETHER_LIMIT=3584  # bytes: the same for tether, which also talks over the board's line
HARTS_LIMIT=4096  # bytes: the same for harts, the cores layer on two harts
JOBS="${JOBS:-$(nproc)}"
# tests that fail when the machine is loaded run alone, one at a time, after the parallel part. add
# a test here if it fails only in a full run.
# t_places is here: beside examples/frames the gpu is sometimes tried once in 300 small jobs, rather
# than twice.
LOADED="t_places"
# tests that crash on purpose by writing through null, which the compiler proves and refuses without
# --allow-faults.
FAULTS=" t_heaps t_lend t_life t_record "
# tests built with ports/solo, for programs that start no thread, and ports/lean, for ones that
# never watch turns, end actors from outside, wait for room or make an actor urgent.
SOLO=" t_solo "
LEAN=" t_solo "
ALONE="$LOADED"
# programs that listen on ports, as <name>:<lock>. they run in the parallel part, but two with the
# same lock never run at once.
# each lock is named after the lowest port of its range.
# board steps take their own ranges, apart from each other, so they run at once:
# tether 7421, relay 8431, arm 9441 to 13049, sure 13101, two 14431, lines 16431, clock 17431, pair
# 18031, once 18631.
# ports worked out from the pid overlap: t_door 8000 to 9999 and t_poll 9000 to 9899; t_link 12000
# to 31999 with t_parcel 13000 to 16999,
# t_machine 14000 to 17999, t_three 15000 to 20999, t_own 21000 to 26999, t_wide 26000 to 31999,
# t_long 13000 to 16999, t_big 22000 to 25999,
# t_bundle 28000 to 30999, t_pieces 24000 to 27999, t_clock 19000 to 24999, t_fallback 26000 to
# 29999 and t_many 30000 to 32411; t_far 10000 to 10999, t_seal 11000 to 11899, t_find 2000 to 3999,
# t_pairs 6000 to 7199, t_far_gpu 7200 to 7399, t_rekey 4000 to 4999, t_ring 5000 to 5999 and t_wire
# 1024 to 1923 overlap only their own other mode.
# examples on fixed ports take the same one in debug and release; examples/record writes one file,
# so its two runs take one lock too.
PORTS="t_door:8000 t_poll:8000 t_link:12000 t_parcel:12000 t_machine:12000
  t_three:12000 t_own:12000 t_back:12000 t_wide:12000 t_long:12000
  t_big:12000 t_bundle:12000 t_pieces:12000 t_clock:12000 t_fallback:12000 t_many:12000
  t_far:10000 t_seal:11000
  t_find:2000 t_pairs:6000 t_far_gpu:7200 t_rekey:4000 t_ring:5000 t_wire:1024
  far:7401 talk:7411 run:7441 share:7451 picture:7471 frames:7481 record:record"
mkdir -p "$OUT"

# any exit, Ctrl-C included, stops every process this script started and what those started: a test
# left running holds a CPU and its ports.
# programs run under timeout, which makes its own process group, so they are found by parent pid.
descendants() {
  local child
  for child in $(ps -o pid= --ppid "$1"); do
    echo "$child"
    descendants "$child"
  done
}
# a second Ctrl-C, or the copy of the signal that reaches the script through its process group, must
# not cut this short, so signals are ignored while it runs.
# it goes over the tree twice: a job can start its next program between the listing and the kill.
stop_children() {
  local pids _
  trap '' INT TERM
  for _ in 1 2; do
    pids=$(descendants $$)
    # shellcheck disable=SC2086
    [ -n "$pids" ] && kill -TERM $pids 2> /dev/null
  done
  wait 2> /dev/null
}
trap stop_children EXIT
trap 'trap "" INT TERM; echo "interrupted"; exit 130' INT TERM

# runs the function $1 once for each further argument, at most JOBS at once, and returns when all
# are done. each job writes to files, never to the terminal.
# set -m gives each job a process group of its own, so Ctrl-C reaches only this script, which stops
# the jobs whole; otherwise a job and flock die at once and leave their program running.
pool() {
  local fn="$1" item
  shift
  set -m
  for item in "$@"; do
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
    "$fn" "$item" < /dev/null &
  done
  wait
  set +m
}

# mettle.deps is generated (mbuild writes it on every build). without mbuild, write the two mappings
# the compiler needs, in mbuild's own block so a later mbuild run replaces them.
# alph is a Mettle project: no Erlang or Elixir sources may be tracked.
foreign=$(git ls-files 2>/dev/null | grep -E '\.(erl|hrl|ex|exs)$')
if [ -n "$foreign" ]; then
  echo "FAIL  Erlang/Elixir sources are tracked in git:"
  echo "$foreign"
  exit 1
fi

if [ ! -f mettle.deps ]; then
  printf '%s\n' '# >>> mbuild: generated, edits inside this block are overwritten' 'alph=./src' \
    'cryptex=../cryptex/src' '# <<< mbuild' > mettle.deps
fi

case "$JOBS" in
  '' | *[!0-9]* | 0) echo "JOBS must be a number above 0, not '$JOBS'"; exit 2 ;;
esac

if [ ! -x "$METTLE" ]; then
  echo "no compiler at $METTLE (set METTLE)"
  exit 2
fi

# the files a program reads: itself and what it imports, followed through src, every port and the
# program's own folder; std and cryptex are not followed.
declare -A IMPORTS=()
closure() {
  local -A seen=()
  local queue=("$1") f imp dir
  while [ "${#queue[@]}" -gt 0 ]; do
    f="${queue[0]}"
    queue=("${queue[@]:1}")
    [ -n "${seen[$f]:-}" ] && continue
    seen[$f]=1
    [ -f "$f" ] || continue
    echo "$f"
    [ -n "${IMPORTS[$f]+x}" ] || IMPORTS[$f]=$(sed -n 's/^import "\([^"]*\)".*/\1/p' "$f")
    dir=$(dirname "$f")
    for imp in ${IMPORTS[$f]}; do
      case "$imp" in
        alph/*) queue+=("src/${imp#alph/}.mettle") ;;
        port/*) queue+=(ports/*/"$imp".mettle) ;;
        *) [ -f "$dir/$imp.mettle" ] && queue+=("$dir/$imp.mettle") ;;
      esac
    done
  done
}

# whether any of the programs reads a changed file.
touched() {
  local src
  for src in "$@"; do
    closure "$src" | grep -qxF -f <(echo "$changed") && return 0
  done
  return 1
}

full=0   # the docs check, every program in both modes
boards=0 # the board steps
record=0 # a pass is written down, for --changed to start from
if [ "${1:-}" = "--changed" ]; then
  shift
  base=$(cat "$OUT/passed" 2> /dev/null)
  if [ -z "$base" ] || ! git cat-file -e "$base^{commit}" 2> /dev/null ||
      [ "$METTLE" -nt "$OUT/passed" ]; then
    set --
    echo "..    no pass to start from, or a newer compiler: checking everything"
  else
    changed=$( { git diff --name-only "$base"; git ls-files --others --exclude-standard; } |
      sort -u)
    if echo "$changed" | grep -qE '^(check\.sh|tools/)'; then
      set --
      echo "..    check.sh or tools changed: checking everything"
    else
      record=1
      tests=()
      for src in tests/t_*.mettle examples/*.mettle; do
        touched "$src" && tests+=("$src")
      done
      touched examples/mcu/*.mettle tests/mcu/*.mettle && boards=1
      echo "$changed" | grep -q '^src/' && full=2
      echo "..    $(echo "$changed" | grep -c .) files changed since the last pass:" \
        "${#tests[@]} programs, board steps $([ "$boards" -eq 1 ] && echo yes || echo no)"
    fi
  fi
fi
if [ "$record" -eq 1 ]; then
  :
elif [ "${1:-}" = "--quick" ]; then
  shift
  boards=1
  MODES=("-s --release")
  tests=(tests/t_*.mettle examples/*.mettle)
elif [ $# -gt 0 ]; then
  tests=()
  for name in "$@"; do tests+=("${name%.mettle}.mettle"); done
else
  full=1
  boards=1
  record=1
  tests=(tests/t_*.mettle examples/*.mettle)
fi
qemu=0
command -v qemu-system-riscv32 > /dev/null 2>&1 && qemu=1
# with a cross gcc, qemu-aarch64 and the compiler's runtime sources, the arm64 step links and runs
# each test under emulation.
ARM64_SYSROOT="${ARM64_SYSROOT:-/usr/aarch64-linux-gnu}"
ARM64_RT="$(dirname "$METTLE")/.."
arm64_run=0
command -v aarch64-linux-gnu-gcc > /dev/null 2>&1 && command -v qemu-aarch64 > /dev/null 2>&1 &&
  [ -f "$ARM64_RT/src/runtime/freestanding.c" ] && arm64_run=1
# tests that read out of bounds on purpose and need the guard to take the thread back
ARM64_TRAPS=" t_batch t_life t_poll "
# the compiler builds static programs for 64-bit RISC-V Linux by itself; qemu-riscv64 runs them.
rv64_run=0
command -v qemu-riscv64 > /dev/null 2>&1 && rv64_run=1
# tests that crash on purpose or end a handler past its time: no guard on this port takes the
# thread back
RV64_TRAPS=" t_batch t_heaps t_lend t_life t_limit t_poll t_record t_sup "
# a static program cannot load the gpu's driver
RV64_LEFT=" t_piece_gpu "
# tests of the seal, built once cryptex builds for riscv64
RV64_SEAL=" t_fuzz t_pairs t_rekey t_seal "
rv64_seal=0
[ -f "$(sed -n 's/^cryptex=//p' mettle.deps 2> /dev/null)/core/sys_generic.mettle" ] && rv64_seal=1

fails=0
if [ "$full" -ge 1 ]; then
  if tools/apidoc.sh --check > "$OUT/apidoc.log" 2>&1; then
    echo "ok    docs/reference.md matches the source"
  else
    echo "FAIL  docs/reference.md (see $OUT/apidoc.log)"
    sed 's/^/      /' "$OUT/apidoc.log"
    fails=$((fails + 1))
  fi
fi

# a program's two modes are built one after the other in one job: the compiler names its object file
# after the output without its extension, so t_x.s and t_x.srelease both write t_x.o.
# each build or run writes what it would print to $OUT/<name>.<tag>.result.
build_program() {
  local src="$1" name mode tag exe log result faults="" solo=""
  name="$(basename "$src" .mettle)"
  [[ "$FAULTS" == *" $name "* ]] && faults="--allow-faults"
  [[ "$SOLO" == *" $name "* ]] && solo="-I ports/solo"
  [[ "$LEAN" == *" $name "* ]] && solo="$solo -I ports/lean"
  for mode in "${MODES[@]}"; do
    tag="${mode//[- ]/}"
    exe="$OUT/$name.$tag"
    log="$OUT/$name.$tag.log"
    result="$OUT/$name.$tag.result"
    : > "$result"
    rm -f "$exe"
    # shellcheck disable=SC2086
    if ! "$METTLE" --build $mode $faults "$src" $solo -I ports/host -o "$exe" > "$log" 2>&1; then
      {
        echo "FAIL  $name [$mode] build (see $log)"
        tail -n 8 "$log" | sed 's/^/      /'
      } > "$result"
    fi
  done
}

# a program in one mode, given as "<src>|<mode>"; it runs only if it built.
run_program() {
  local src="${1%%|*}" mode="${1#*|}" name tag exe log result code lock entry
  name="$(basename "$src" .mettle)"
  tag="${mode//[- ]/}"
  exe="$OUT/$name.$tag"
  log="$OUT/$name.$tag.log"
  result="$OUT/$name.$tag.result"
  [ -s "$result" ] && return
  lock=()
  for entry in $PORTS; do
    [ "${entry%%:*}" = "$name" ] && lock=(flock "$OUT/ports.${entry#*:}.lock")
  done
  "${lock[@]}" timeout 60 "$exe" >> "$log" 2>&1
  code=$?
  if [ "$code" -eq 0 ]; then
    echo "ok    $name [$mode]" > "$result"
  else
    {
      echo "FAIL  $name [$mode] exit $code (see $log)"
      tail -n 8 "$log" | sed 's/^/      /'
    } > "$result"
  fi
}

# the board images and the Linux programs on their lines are built here with the rest, and each
# board step runs what was built.
# a step's builds stay together in one job; its exit status goes to $OUT/<step>.built.
pico2_inc() {
  if [ ! -f "$HAL/src/board/pico2.mettle" ]; then
    echo "no hal package at $HAL (set HAL)" >> "$log"
    return 1
  fi
  mkdir -p "$OUT/inc" && ln -sfn "$(cd "$HAL/src" && pwd)" "$OUT/inc/hal"
}

# rvsim as mbuild finds it, copied to $OUT/rvsim.
find_rvsim() {
  local sim src
  for sim in "${MBUILD_RVSIM:-}" "$(command -v rvsim)" \
      "${MBUILD_HOME:-$HOME/.mbuild}/tools/rvsim"; do
    if [ -n "$sim" ] && [ -x "$sim" ]; then
      [ "$sim" -ef "$OUT/rvsim" ] || cp "$sim" "$OUT/rvsim"
      return 0
    fi
  done
  src="$(dirname "$METTLE")/../tools/riscv-sim/rvsim.c"
  [ -f "$src" ] && command -v gcc > /dev/null &&
    gcc -std=c99 -O2 -o "$OUT/rvsim" "$src" -lm && return 0
  [ -x "$OUT/rvsim" ]
}

# the compiler's hosted runtime for ARM64, made as its Makefile makes the host's, then each test
# linked against it and the ARM C library.
arm64_link() {
  local flags=(-std=c99 -Os -ffreestanding -fno-builtin -fno-ident -fno-stack-protector
    -fno-asynchronous-unwind-tables -fno-unwind-tables -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0
    -ffunction-sections -fdata-sections -fno-jump-tables -DMT_HOSTED -fvisibility=hidden)
  local log="$OUT/arm64_rt.log" src name
  aarch64-linux-gnu-gcc "${flags[@]}" -c "$ARM64_RT/src/runtime/freestanding.c" \
    -o "$OUT/arm64_core.o" > "$log" 2>&1 &&
  aarch64-linux-gnu-gcc "${flags[@]}" -D_GNU_SOURCE -I "$ARM64_RT/src" \
    -c "$ARM64_RT/src/runtime/hosted_posix.c" -o "$OUT/arm64_posix.o" >> "$log" 2>&1 &&
  aarch64-linux-gnu-ld -r "$OUT/arm64_core.o" "$OUT/arm64_posix.o" -o "$OUT/arm64_rt.o" \
    >> "$log" 2>&1 &&
  sh "$ARM64_RT/tools/runtime_defaults.sh" aarch64-linux-gnu-nm aarch64-linux-gnu-objcopy \
    "$OUT/arm64_rt.o" >> "$log" 2>&1 &&
  "$METTLE" -s --release --target aarch64-linux "$ARM64_RT/src/runtime/string.mettle" \
    -o "$OUT/arm64_string.o" >> "$log" 2>&1 &&
  aarch64-linux-gnu-gcc "${flags[@]}" -D_GNU_SOURCE -I "$ARM64_RT/src" \
    -c "$ARM64_RT/src/runtime/crash_handler.c" -o "$OUT/arm64_crash.o" >> "$log" 2>&1 ||
    { echo "runtime" >> "$OUT/arm64.unbuilt"; return 1; }
  for src in tests/t_*.mettle; do
    name=$(basename "$src" .mettle)
    [ -f "$OUT/arm64_$name.o" ] || continue
    aarch64-linux-gnu-gcc "$OUT/arm64_rt.o" "$OUT/arm64_$name.o" "$OUT/arm64_string.o" \
      "$OUT/arm64_crash.o" -o "$OUT/arm64_$name" -pthread -ldl >> "$OUT/arm64_$name.log" 2>&1 ||
      echo "$name" >> "$OUT/arm64.unbuilt"
  done
  [ ! -s "$OUT/arm64.unbuilt" ]
}

build_board() {
  local step="$1" bin host log status=0
  case "$step" in
    blink)
      bin="$OUT/blink.bin"
      log="$OUT/blink.log"
      "$METTLE" --release examples/mcu/blink.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$bin" -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    tether)
      bin="$OUT/tether.bin"
      host="$OUT/tether_host"
      log="$OUT/tether.log"
      "$METTLE" --release examples/mcu/tether.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --build -s --release examples/mcu/tether_host.mettle \
        -I ports/host -o "$host" >> "$log" 2>&1 || status=1
      ;;
    relay)
      host="$OUT/relay_host"
      log="$OUT/relay.log"
      "$METTLE" --build -s --release examples/mcu/relay_host.mettle \
        -I ports/host -o "$host" > "$log" 2>&1 || status=1
      ;;
    pico2)
      # the images, then the chip's model when rvsim is here.
      # status 2: the images built but there is no model to run them on.
      log="$OUT/pico2.log"
      : > "$log"
      pico2_inc
      for name in blink tether asker arm two_a; do
        if ! "$METTLE" --release "examples/mcu/$name.mettle" "${PICO2[@]}" \
            --emit-flat "$OUT/pico2_$name.bin" >> "$log" 2>&1; then
          echo "$name" >> "$OUT/pico2.unbuilt"
          status=1
        fi
      done
      # what speaks to the tether image on the model, and checks its answers.
      "$METTLE" --build -s --release tests/mcu/model_line.mettle \
        -I ports/host -o "$OUT/model_line" >> "$log" 2>&1 || status=1
      if [ "$status" -eq 0 ] && ! find_rvsim >> "$log" 2>&1; then
        status=2
      fi
      ;;
    arm)
      bin="$OUT/arm.bin"
      log="$OUT/arm.log"
      "$METTLE" --release examples/mcu/arm.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/slow_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/slow_board.bin" -I ports/mcu >> "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/asking_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/asking_board.bin" -I ports/mcu >> "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/safe_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/safe_board.bin" -I ports/mcu >> "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/second_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/second_board.bin" -I ports/mcu >> "$log" 2>&1 &&
      "$METTLE" --build -s --release examples/mcu/arm_host.mettle \
        -I ports/host -o "$OUT/arm_host" >> "$log" 2>&1 &&
      "$METTLE" --build -s --release examples/mcu/line_watch.mettle \
        -I ports/host -o "$OUT/line_watch" >> "$log" 2>&1 &&
      "$METTLE" --build -s --release tests/mcu/arm_test.mettle \
        -I ports/host -o "$OUT/arm_test" >> "$log" 2>&1 || status=1
      ;;
    harts)
      bin="$OUT/harts.bin"
      log="$OUT/harts.log"
      "$METTLE" --release examples/mcu/harts.mettle --target riscv32-none --board qemu-virt \
        --isa rv32imac --emit-flat "$bin" -I ports/harts -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    pair)
      bin="$OUT/asker.bin"
      log="$OUT/pair.log"
      "$METTLE" --release examples/mcu/asker.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$bin" -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    sure)
      log="$OUT/sure.log"
      "$METTLE" --release tests/mcu/sure_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/sure_board.bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/sure_arm_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/sure_arm_board.bin" -I ports/mcu >> "$log" 2>&1 &&
      "$METTLE" --build -s --release tests/mcu/sure_host.mettle \
        -I ports/host -o "$OUT/sure_host" >> "$log" 2>&1 &&
      "$METTLE" --build -s --release tests/mcu/sure_arm.mettle \
        -I ports/host -o "$OUT/sure_arm" >> "$log" 2>&1 || status=1
      ;;
    irq)
      log="$OUT/irq.log"
      "$METTLE" --release tests/mcu/irq_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/irq_board.bin" -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    heap)
      log="$OUT/heap.log"
      "$METTLE" --release tests/mcu/heap_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/heap_board.bin" -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    message)
      log="$OUT/message.log"
      "$METTLE" --release tests/mcu/message_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/message_board.bin" -I ports/mcu > "$log" 2>&1 || status=1
      ;;
    bench)
      for src in bench/alph/*.mettle; do
        name=$(basename "$src" .mettle)
        (cd bench && "$METTLE" --build -s --release "alph/$name.mettle" -I ../ports/host -I . \
          -o "../$OUT/bench_$name" > "../$OUT/bench_$name.log" 2>&1) ||
          { echo "$name" >> "$OUT/bench.unbuilt"; status=1; }
      done
      ;;
    refused)
      # each must stop the build with the text after "refused:" on its first line
      for src in tests/refused/*.mettle; do
        name=$(basename "$src" .mettle)
        log="$OUT/refused_$name.log"
        if [[ "$name" == *_board ]]; then
          "$METTLE" --release "$src" --target riscv32-none --board qemu-virt \
            --emit-flat "$OUT/refused_$name.bin" -I ports/mcu > "$log" 2>&1
        elif [[ "$name" == *_solo || "$name" == *_lean ]]; then
          "$METTLE" --build -s "$src" -I "ports/${name##*_}" -I ports/host \
            -o "$OUT/refused_$name" > "$log" 2>&1
        elif [ -d "tests/refused/$name.port" ]; then
          # a test that brings a port part of its own
          "$METTLE" --build -s "$src" -I "tests/refused/$name.port" -I ports/host \
            -o "$OUT/refused_$name" > "$log" 2>&1
        else
          "$METTLE" --build -s "$src" -I ports/host -o "$OUT/refused_$name" > "$log" 2>&1
        fi
        code=$?
        want=$(sed -n '1s|^// refused: ||p' "$src")
        if [ "$code" -eq 0 ] || [ -z "$want" ] || ! grep -qF "$want" "$log"; then
          echo "$name" >> "$OUT/refused.wrong"
          status=1
        fi
      done
      ;;
    once)
      # the asking board also as a Pico 2 image, for the board's own source of fresh numbers: built,
      # not run.
      log="$OUT/once.log"
      "$METTLE" --release tests/mcu/once_asker.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/once_asker.bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --release tests/mcu/once_worker.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/once_worker.bin" -I ports/mcu >> "$log" 2>&1 &&
      pico2_inc &&
      "$METTLE" --release tests/mcu/once_asker.mettle "${PICO2[@]}" \
        --emit-flat "$OUT/pico2_once_asker.bin" >> "$log" 2>&1 || status=1
      ;;
    clock)
      log="$OUT/clock.log"
      "$METTLE" --release tests/mcu/clock_board.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/clock_board.bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --build -s --release tests/mcu/clock_host.mettle \
        -I ports/host -o "$OUT/clock_host" >> "$log" 2>&1 || status=1
      ;;
    two)
      log="$OUT/two.log"
      "$METTLE" --release examples/mcu/two_a.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/two_a.bin" -I ports/mcu > "$log" 2>&1 &&
      "$METTLE" --release examples/mcu/two_b.mettle --target riscv32-none --board qemu-virt \
        --emit-flat "$OUT/two_b.bin" -I ports/mcu >> "$log" 2>&1 || status=1
      ;;
    arm64)
      # every test and example as an object for 64-bit ARM Linux, and each test linked when it can.
      for src in tests/t_*.mettle examples/*.mettle examples/mcu/arm_host.mettle \
          examples/mcu/tether_host.mettle examples/mcu/relay_host.mettle \
          tests/mcu/arm_test.mettle; do
        src="${src%.mettle}"
        name=$(basename "$src")
        faults=""
        solo=""
        [[ "$FAULTS" == *" $name "* ]] && faults="--allow-faults"
        [[ "$SOLO" == *" $name "* ]] && solo="-I ports/solo"
        [[ "$LEAN" == *" $name "* ]] && solo="$solo -I ports/lean"
        # shellcheck disable=SC2086
        if ! "$METTLE" -s --release $faults --target aarch64-linux "$src.mettle" $solo \
            -I ports/arm64 -I ports/host -o "$OUT/arm64_$name.o" > "$OUT/arm64_$name.log" 2>&1; then
          echo "$name" >> "$OUT/arm64.unbuilt"
          status=1
        fi
      done
      if [ "$arm64_run" -eq 1 ] && ! arm64_link; then
        status=1
      fi
      ;;
    riscv64)
      # every test as a static program for 64-bit RISC-V Linux.
      for src in tests/t_*.mettle; do
        name=$(basename "$src" .mettle)
        [[ "$RV64_LEFT" == *" $name "* ]] && continue
        [ "$rv64_seal" -eq 0 ] && [[ "$RV64_SEAL" == *" $name "* ]] && continue
        faults=""
        solo=""
        [[ "$FAULTS" == *" $name "* ]] && faults="--allow-faults"
        [[ "$SOLO" == *" $name "* ]] && solo="-I ports/solo"
        [[ "$LEAN" == *" $name "* ]] && solo="$solo -I ports/lean"
        # shellcheck disable=SC2086
        if ! "$METTLE" --build -s $faults "$src" --target riscv64-linux $solo -I ports/riscv64 \
            -I ports/host -o "$OUT/rv64_$name" > "$OUT/rv64_$name.log" 2>&1; then
          echo "$name" >> "$OUT/riscv64.unbuilt"
          status=1
        fi
      done
      ;;
  esac
  echo "$status" > "$OUT/$step.built"
}
built() { [ "$(cat "$OUT/$1.built" 2> /dev/null)" = "${2:-0}" ]; }

# a compiler without the riscv32-none target or std/board cannot build a board image: the board
# steps are skipped and said to be.
if [ "$boards" -eq 1 ] && "$METTLE" --release examples/mcu/blink.mettle --target riscv32-none \
    --board qemu-virt --emit-flat "$OUT/probe.bin" -I ports/mcu 2>&1 |
    grep -qE 'unknown (board|target)'; then
  echo "skip  board steps: $METTLE has no riscv32-none target or no boards"
  boards=0
fi

board_steps=()
if [ "$boards" -eq 1 ]; then
  board_steps=(pico2 arm64 riscv64 refused bench)
  [ "$qemu" -eq 1 ] &&
    board_steps+=(blink tether relay arm harts pair two once clock sure irq heap message)
  rm -f "$OUT"/*.built "$OUT"/*.out "$OUT"/*.secs "$OUT/pico2.unbuilt" "$OUT/arm64.unbuilt" \
    "$OUT/riscv64.unbuilt" "$OUT/refused.wrong" "$OUT/bench.unbuilt"
fi

echo "..    building ${#tests[@]} programs in ${#MODES[@]} mode(s) and ${#board_steps[@]} board" \
  "steps, $JOBS at a time"
pool build_program "${tests[@]}"
pool build_board "${board_steps[@]}"

# running: the programs not in ALONE run JOBS at a time; then the ones in it run one at a time.
together=()
alone=()
for src in "${tests[@]}"; do
  name="$(basename "$src" .mettle)"
  for mode in "${MODES[@]}"; do
    case " $ALONE " in
      *" $name "*) alone+=("$src|$mode") ;;
      *) together+=("$src|$mode") ;;
    esac
  done
done
echo "..    running ${#together[@]} programs $JOBS at a time ($((SECONDS - started))s so far)"
pool run_program "${together[@]}"
if [ "${#alone[@]}" -gt 0 ]; then
  echo "..    running ${#alone[@]} programs alone ($((SECONDS - started))s so far)"
  JOBS=1 pool run_program "${alone[@]}"
fi

for src in "${tests[@]}"; do
  name="$(basename "$src" .mettle)"
  for mode in "${MODES[@]}"; do
    result="$OUT/$name.${mode//[- ]/}.result"
    cat "$result"
    grep -q '^FAIL' "$result" && fails=$((fails + 1))
  done
done

# t_heaps crashes three handlers: a guard reports the first with its stack, and the rest nothing.
for mode in "${MODES[@]}"; do
  log="$OUT/t_heaps.${mode//[- ]/}.log"
  grep -q '^ok' "$OUT/t_heaps.${mode//[- ]/}.result" || continue
  got="$(grep -c '^Stack trace:' "$log") $(grep -c '^alph: that handler ended' "$log")"
  if [ "$got" != "1 1" ]; then
    echo "FAIL  t_heaps [$mode] printed $got stacks and notes of its crashes, where 1 1 (see $log)"
    fails=$((fails + 1))
  fi
done

# the board steps run one after another: each takes ports worked out from this script's pid, and
# some of those ranges overlap.

# the core on a bare 32-bit RISC-V board: it must run and stay small.
step_blink() {
  local bin="$OUT/blink.bin" log="$OUT/blink.log" size got
  if ! built blink; then
    echo "FAIL  mcu/blink build (see $log)"
    fails=$((fails + 1))
  else
    size=$(stat -c %s "$bin")
    got=$(timeout 20 qemu-system-riscv32 -M virt -bios none -nographic \
      -device loader,file="$bin",addr=0x80000000,force-raw=on 2>> "$log" | tr -d '\r\n')
    if [ "$got" = "12345" ] && [ "$size" -lt "$MCU_LIMIT" ]; then
      echo "ok    mcu/blink [riscv32, $size bytes]"
    else
      echo "FAIL  mcu/blink printed '$got', $size bytes (limit $MCU_LIMIT)"
      fails=$((fails + 1))
    fi
  fi
}

# a board tied to this machine by its serial line: the board in QEMU, the other end a Linux process,
# 200 requests and replies between them.
step_tether() {
  local bin="$OUT/tether.bin" host="$OUT/tether_host" log="$OUT/tether.log"
  local size port host_pid board code
  if ! built tether; then
    echo "FAIL  mcu/tether build (see $log)"
    fails=$((fails + 1))
  else
    size=$(stat -c %s "$bin")
    port=$((7421 + $$ % 500))
    "$host" "$port" >> "$log" 2>&1 &
    host_pid=$!
    sleep 0.3
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    board=$?
    wait "$host_pid"
    code=$?
    if [ "$code" -eq 0 ] && [ "$board" -eq 0 ] && [ "$size" -lt "$TETHER_LIMIT" ]; then
      echo "ok    mcu/tether [riscv32, $size bytes, with a Linux process on its line]"
    else
      echo "FAIL  mcu/tether: host exit $code, board exit $board, $size bytes (see $log)"
      tail -n 4 "$log" | sed 's/^/      /'
      fails=$((fails + 1))
    fi
  fi
}

# the same board reached from a third machine, through the one on its line.
step_relay() {
  local bin="$OUT/tether.bin" host="$OUT/relay_host" log="$OUT/relay.log" port host_pid board code
  [ -f "$OUT/tether.bin" ] || return
  if ! built relay; then
    echo "FAIL  mcu/relay build (see $log)"
    fails=$((fails + 1))
  else
    port=$((8431 + $$ % 300 * 3))
    "$host" "$port" >> "$log" 2>&1 &
    host_pid=$!
    sleep 0.3
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    board=$?
    wait "$host_pid"
    code=$?
    if [ "$code" -eq 0 ] && [ "$board" -eq 0 ]; then
      echo "ok    mcu/relay [a third machine reaches the board through the one on its line]"
    else
      echo "FAIL  mcu/relay: hosts exit $code, board exit $board (see $log)"
      tail -n 4 "$log" | sed 's/^/      /'
      fails=$((fails + 1))
    fi
  fi
}

# the same board programs for a Raspberry Pi Pico 2: built, and the blink runs on the compiler's
# model of the chip when a C compiler is here to build it.
step_pico2() {
  local log="$OUT/pico2.log" name got
  if built pico2 1; then
    while read -r name; do
      echo "FAIL  pico2/$name build (see $log)"
      fails=$((fails + 1))
    done < "$OUT/pico2.unbuilt"
  elif built pico2; then
    got=$(timeout 30 "$OUT/rvsim" --machine rp2350 --load "$OUT/pico2_blink.bin" --until-ms 3000 \
      2>> "$log" | tr -d '\r\n')
    if [ "$got" = "12345" ]; then
      echo "ok    pico2/blink [on the chip's model, $(stat -c %s "$OUT/pico2_blink.bin") bytes;" \
        "asker and two build]"
    else
      echo "FAIL  pico2/blink printed '$got' on the model"
      fails=$((fails + 1))
    fi
    # the tether image on the model: fifty questions come in on the chip's UART at 115,200 baud and
    # its fifty answers are read back.
    # any use of the chip the model finds wrong ends the run.
    "$OUT/model_line" script 50 > "$OUT/pico2_line.script"
    got=$(timeout 60 "$OUT/rvsim" --machine rp2350 --load "$OUT/pico2_tether.bin" --until-ms 400 \
      --strict-fatal --uart-script "$OUT/pico2_line.script" 2>> "$log" | "$OUT/model_line" check 50)
    if [ "$got" = "50 answers over the board's UART, 0 wrong" ]; then
      echo "ok    pico2/tether [on the chip's model, $(stat -c %s "$OUT/pico2_tether.bin") bytes:" \
        "$got, at 115,200 baud]"
    else
      echo "FAIL  pico2/tether on the model: '$got' (see $log)"
      fails=$((fails + 1))
    fi
    # the arm image the same way: who does each kind, six angles, four chunks of primes, and moves
    # that must not be made twice (one is sent twice).
    "$OUT/model_line" arm > "$OUT/pico2_arm.script"
    got=$(timeout 60 "$OUT/rvsim" --machine rp2350 --load "$OUT/pico2_arm.bin" --until-ms 400 \
      --strict-fatal --uart-script "$OUT/pico2_arm.script" 2>> "$log" |
      "$OUT/model_line" armcheck | tail -n 1)
    if [ "$got" = "18 answers over the board's UART, 0 wrong" ]; then
      echo "ok    pico2/arm [on the chip's model, $(stat -c %s "$OUT/pico2_arm.bin") bytes:" \
        "angles, primes and a move made once though asked for twice]"
    else
      echo "FAIL  pico2/arm on the model: '$got' (see $log)"
      fails=$((fails + 1))
    fi
  else
    echo "ok    pico2 [blink, tether, asker, arm and two build; no model here to run them on]"
  fi
}

# a board that shares work with the machine on its line: the six jobs only the board can do all go
# to it, and it takes some of the rest.
# then the board is lost mid batch, reached from a machine that is not on its line, and a board with
# 700 ms jobs is waited for.
step_arm() {
  local bin="$OUT/arm.bin" log="$OUT/arm.log"
  local base at run port prog mode board_bin host_pid board code
  if ! built arm; then
    echo "FAIL  mcu/arm build (see $log)"
    fails=$((fails + 1))
  else
    base=$((9441 + $$ % 300 * 12))
    at=0
    for run in "arm_host" "arm_test lost" "arm_test beyond" "arm_test slow" "arm_test asks" \
        "arm_test quiet" "arm_test passes"; do
      port=$((base + at * 3))
      at=$((at + 1))
      prog=${run%% *}
      mode=${run#"$prog"}
      board_bin="$bin"
      if [ "$run" = "arm_test slow" ]; then
        board_bin="$OUT/slow_board.bin"
      fi
      if [ "$run" = "arm_test asks" ] || [ "$run" = "arm_test passes" ]; then
        board_bin="$OUT/asking_board.bin"
      fi
      if [ "$run" = "arm_test quiet" ]; then
        board_bin="$OUT/safe_board.bin"
      fi
      # shellcheck disable=SC2086
      timeout 60 "$OUT/$prog" "$port" $mode > "$log.host" 2>&1 &
      host_pid=$!
      sleep 0.3
      timeout 50 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
        -serial "tcp:127.0.0.1:$port" \
        -device loader,file="$board_bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
      board=$?
      wait "$host_pid"
      code=$?
      cat "$log.host" >> "$log"
      if [ "$code" -eq 0 ] && [ "$board" -eq 0 ]; then
        echo "ok    mcu/$run [$(stat -c %s "$board_bin") bytes: $(tail -n 1 "$log.host")]"
      else
        echo "FAIL  mcu/$run: host exit $code, board exit $board (see $log)"
        tail -n 4 "$log.host" | sed 's/^/      /'
        fails=$((fails + 1))
      fi
    done
  fi
}

# the arm example over a serial device in place of a TCP port: QEMU gives its serial line a
# pseudo-terminal, and the computer's side opens it as it would a real board's /dev/ttyUSB0.
step_device() {
  local log="$OUT/device.log" board_pid dev n code board
  built arm || return
  : > "$log"
  timeout 50 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
    -serial pty -device loader,file="$OUT/arm.bin",addr=0x80000000,force-raw=on > "$log" 2>&1 &
  board_pid=$!
  n=0
  until grep -q '/dev/pts/' "$log" || [ "$n" -ge 50 ]; do
    sleep 0.1
    n=$((n + 1))
  done
  dev=$(grep -o '/dev/pts/[0-9]*' "$log" | head -n 1)
  timeout 40 "$OUT/arm_host" "$dev" > "$log.host" 2>&1
  code=$?
  wait "$board_pid"
  board=$?
  cat "$log.host" >> "$log"
  if [ -n "$dev" ] && [ "$code" -eq 0 ] && [ "$board" -eq 0 ]; then
    echo "ok    mcu/device [the arm example with the board on a serial device, not a TCP port]"
  else
    echo "FAIL  mcu/device: host exit $code, board exit $board, device '$dev' (see $log)"
    fails=$((fails + 1))
  fi
  # the tool for the first day with a real board: it asks the board's door three questions over the
  # same kind of device and shows the answers.
  timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
    -serial pty \
    -device loader,file="$OUT/arm.bin",addr=0x80000000,force-raw=on > "$log.watch" 2>&1 &
  board_pid=$!
  n=0
  until grep -q '/dev/pts/' "$log.watch" || [ "$n" -ge 50 ]; do
    sleep 0.1
    n=$((n + 1))
  done
  dev=$(grep -o '/dev/pts/[0-9]*' "$log.watch" | head -n 1)
  timeout 20 "$OUT/line_watch" "$dev" 8 3 > "$log.host" 2>&1
  code=$?
  kill "$board_pid" 2> /dev/null
  wait "$board_pid" 2> /dev/null
  cat "$log.host" >> "$log"
  if [ "$code" -eq 0 ] && [ "$(grep -c '(here), arg 1' "$log.host")" -eq 3 ]; then
    echo "ok    mcu/watch [line_watch shows a board's three answers on a serial device]"
  else
    echo "FAIL  mcu/watch: exit $code (see $log)"
    fails=$((fails + 1))
  fi
}

# one computer with two boards, each on a serial line of its own: work only a board can do goes to
# both.
step_lines() {
  local log="$OUT/arm.log" port host_pid first_pid first second code
  built arm || return
  port=$((16431 + $$ % 300 * 3))
  timeout 60 "$OUT/arm_test" "$port" two > "$log.host" 2>&1 &
  host_pid=$!
  sleep 0.3
  timeout 50 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
    -serial "tcp:127.0.0.1:$port" \
    -device loader,file="$OUT/arm.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1 &
  first_pid=$!
  sleep 0.5
  timeout 50 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
    -serial "tcp:127.0.0.1:$((port + 1))" \
    -device loader,file="$OUT/second_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
  second=$?
  wait "$first_pid"
  first=$?
  wait "$host_pid"
  code=$?
  cat "$log.host" >> "$log"
  if [ "$code" -eq 0 ] && [ "$first" -eq 0 ] && [ "$second" -eq 0 ]; then
    echo "ok    mcu/arm_test two [$(tail -n 1 "$log.host")]"
  else
    echo "FAIL  mcu/arm_test two: host exit $code, boards exit $first and $second (see $log)"
    tail -n 4 "$log.host" | sed 's/^/      /'
    fails=$((fails + 1))
  fi
}

# both harts of one board: the cores layer with a node on each.
step_harts() {
  local bin="$OUT/harts.bin" log="$OUT/harts.log" got size
  if ! built harts; then
    echo "FAIL  mcu/harts build (see $log)"
    fails=$((fails + 1))
  else
    got=$(timeout 20 qemu-system-riscv32 -M virt -smp 2 -bios none -nographic \
      -device loader,file="$bin",addr=0x80000000,force-raw=on 2>> "$log" | tr -d '\r\n')
    size=$(stat -c %s "$bin")
    case "$got" in
      *" 2262 ")
        if [ "$size" -lt "$HARTS_LIMIT" ]; then
          echo "ok    mcu/harts [riscv32, two harts, $size bytes: chunks by hart and primes: $got]"
        else
          echo "FAIL  mcu/harts takes $size bytes (limit $HARTS_LIMIT)"
          fails=$((fails + 1))
        fi
        ;;
      *) echo "FAIL  mcu/harts printed '$got'"; fails=$((fails + 1)) ;;
    esac
  fi
}

# two boards as one: each in its own QEMU, their serial lines joined.
step_pair() {
  local bin="$OUT/asker.bin" log="$OUT/pair.log" port other asked answered
  [ -f "$OUT/tether.bin" ] || return
  if ! built pair; then
    echo "FAIL  mcu/pair build (see $log)"
    fails=$((fails + 1))
  else
    port=$((18031 + $$ % 500))
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port,server=on,wait=off" \
      -device loader,file="$OUT/tether.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1 &
    other=$!
    sleep 0.4
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    asked=$?
    wait "$other"
    answered=$?
    if [ "$asked" -eq 0 ] && [ "$answered" -eq 0 ]; then
      echo "ok    mcu/pair [two boards, $(stat -c %s "$bin") and $(stat -c %s "$OUT/tether.bin")" \
        "bytes, on one serial line]"
    else
      echo "FAIL  mcu/pair: asking board exit $asked, answering board exit $answered (see $log)"
      fails=$((fails + 1))
    fi
  fi
}

# two boards that share work with no bigger machine: each does one kind for the other and asks it
# for the kind it cannot do.
step_two() {
  local log="$OUT/two.log" port other first second
  if ! built two; then
    echo "FAIL  mcu/two build (see $log)"
    fails=$((fails + 1))
  else
    port=$((14431 + $$ % 500))
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port,server=on,wait=off" \
      -device loader,file="$OUT/two_b.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1 &
    other=$!
    sleep 0.4
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$OUT/two_a.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    first=$?
    wait "$other"
    second=$?
    if [ "$first" -eq 0 ] && [ "$second" -eq 0 ]; then
      echo "ok    mcu/two [two boards of $(stat -c %s "$OUT/two_a.bin") bytes each do a kind of" \
        "work for the other]"
    else
      echo "FAIL  mcu/two: first board exit $first, second board exit $second (see $log)"
      fails=$((fails + 1))
    fi
  fi
}

# a board asks another for work done at most once, with answers lost and both boards forgetting
# everything once: no job is done twice.
step_once() {
  local log="$OUT/once.log" port other asked worked
  if ! built once; then
    echo "FAIL  mcu/once build (see $log)"
    fails=$((fails + 1))
  else
    port=$((18631 + $$ % 500))
    timeout 40 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port,server=on,wait=off" \
      -device loader,file="$OUT/once_worker.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1 &
    other=$!
    sleep 0.4
    timeout 40 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$OUT/once_asker.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    asked=$?
    wait "$other"
    worked=$?
    if [ "$asked" -eq 0 ] && [ "$worked" -eq 0 ]; then
      echo "ok    mcu/once [a board of $(stat -c %s "$OUT/once_asker.bin") bytes asks another for" \
        "32 jobs done at most once: answers lost, both forget everything once, none done twice]"
    else
      echo "FAIL  mcu/once: asking board exit $asked, working board exit $worked (see $log)"
      fails=$((fails + 1))
    fi
  fi
}

# a board's stamps in the machines' time: forty jobs each give back what the board's clock read, and
# each reading falls in the moment its job was out.
step_clock() {
  local log="$OUT/clock.log" port host_pid board code
  if ! built clock; then
    echo "FAIL  mcu/clock build (see $log)"
    fails=$((fails + 1))
  else
    port=$((17431 + $$ % 500))
    timeout 40 "$OUT/clock_host" "$port" > "$log.host" 2>&1 &
    host_pid=$!
    sleep 0.3
    timeout 30 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
      -serial "tcp:127.0.0.1:$port" \
      -device loader,file="$OUT/clock_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
    board=$?
    wait "$host_pid"
    code=$?
    cat "$log.host" >> "$log"
    if [ "$code" -eq 0 ] && [ "$board" -eq 0 ]; then
      echo "ok    mcu/clock [$(stat -c %s "$OUT/clock_board.bin") bytes: $(tail -n 1 "$log.host")]"
    else
      echo "FAIL  mcu/clock: host exit $code, board exit $board (see $log)"
      fails=$((fails + 1))
    fi
  fi
}

# an interrupt as a message: the QEMU board's clock raises five alarms, and each reaches an actor as
# a message.
step_irq() {
  local log="$OUT/irq.log" code
  if ! built irq; then
    echo "FAIL  mcu/irq build (see $log)"
    fails=$((fails + 1))
    return
  fi
  timeout 20 qemu-system-riscv32 -M virt -bios none -display none -monitor none -serial null \
    -device loader,file="$OUT/irq_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
  code=$?
  if [ "$code" -eq 0 ]; then
    echo "ok    mcu/irq [$(stat -c %s "$OUT/irq_board.bin") bytes: five interrupts from the" \
      "board's clock arrive as five messages]"
  else
    echo "FAIL  mcu/irq: board exit $code (see $log)"
    fails=$((fails + 1))
  fi
}

# a bare board's actor takes blocks from its own pages, and all of them come back at its end.
step_heap() {
  local log="$OUT/heap.log" code size
  if ! built heap; then
    echo "FAIL  mcu/heap build (see $log)"
    fails=$((fails + 1))
    return
  fi
  timeout 20 qemu-system-riscv32 -M virt -bios none -display none -monitor none -serial null \
    -device loader,file="$OUT/heap_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
  code=$?
  if [ "$code" -eq 0 ]; then
    size=$(stat -c %s "$OUT/heap_board.bin")
    echo "ok    mcu/heap [$size bytes: an actor's pages come back at its end]"
  else
    echo "FAIL  mcu/heap: board exit $code (see $log)"
    fails=$((fails + 1))
  fi
}

# a typed message on a board: its tag and its value fit the board's 32-bit Word.
step_message() {
  local log="$OUT/message.log" code size
  if ! built message; then
    echo "FAIL  mcu/message build (see $log)"
    return
  fi
  timeout 20 qemu-system-riscv32 -M virt -bios none -display none -monitor none -serial null \
    -device loader,file="$OUT/message_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
  code=$?
  if [ "$code" -eq 0 ]; then
    size=$(stat -c %s "$OUT/message_board.bin")
    echo "ok    mcu/message [$size bytes: a typed message travels in a 32-bit Word]"
  else
    echo "FAIL  mcu/message: board exit $code (see $log)"
  fi
}

# programs that must not build, each with the text its error holds on its first line.
step_refused() {
  local name count
  # the programs alone: one may bring a port part or a layer in a folder beside it
  count=$(find tests/refused -maxdepth 1 -name '*.mettle' | wc -l)
  if built refused; then
    echo "ok    refused [$count programs stop the build, each with the error it names]"
    return
  fi
  while read -r name; do
    echo "FAIL  refused/$name builds, or its error lacks the text on its first line" \
      "(see $OUT/refused_$name.log)"
  done < "$OUT/refused.wrong"
}

# the bench programs build, so a change to the api cannot leave them behind.
step_bench() {
  local name
  if built bench; then
    echo "ok    bench [$(find bench/alph -name '*.mettle' | wc -l) programs build]"
    return
  fi
  while read -r name; do
    echo "FAIL  bench/alph/$name does not build (see $OUT/bench_$name.log)"
  done < "$OUT/bench.unbuilt"
}

# a sure line that loses about a quarter of the frames each way and damages some: 300 requests and
# replies arrive once each and in order.
# then the machine on the line leaves mid questions and returns as a new run, and then a machine
# shares work with a board over such a line.
step_sure() {
  local log="$OUT/sure.log" port run prog bin board_pid host_pid first code board
  if ! built sure; then
    echo "FAIL  mcu/sure build (see $log)"
    fails=$((fails + 1))
    return
  fi
  port=$((13101 + $$ % 300 * 3))
  for run in lossy restart arm; do
    : > "$log.host"
    if [ "$run" = restart ]; then
      timeout 60 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
        -serial "tcp:127.0.0.1:$port,server=on,wait=off" \
        -device loader,file="$OUT/sure_board.bin",addr=0x80000000,force-raw=on >> "$log" 2>&1 &
      board_pid=$!
      sleep 0.3
      timeout 60 "$OUT/sure_host" "$port" first >> "$log.host" 2>&1
      first=$?
      timeout 60 "$OUT/sure_host" "$port" second >> "$log.host" 2>&1
      code=$((first + $?))
      wait "$board_pid"
      board=$?
    else
      prog="$OUT/sure_host"
      bin="$OUT/sure_board.bin"
      if [ "$run" = arm ]; then
        prog="$OUT/sure_arm"
        bin="$OUT/sure_arm_board.bin"
      fi
      # shellcheck disable=SC2046
      timeout 60 "$prog" "$port" $([ "$run" = lossy ] && echo lossy) >> "$log.host" 2>&1 &
      host_pid=$!
      sleep 0.3
      timeout 60 qemu-system-riscv32 -M virt -bios none -display none -monitor none \
        -serial "tcp:127.0.0.1:$port" \
        -device loader,file="$bin",addr=0x80000000,force-raw=on >> "$log" 2>&1
      board=$?
      wait "$host_pid"
      code=$?
    fi
    port=$((port + 1))
    cat "$log.host" >> "$log"
    if [ "$code" -eq 0 ] && [ "$board" -eq 0 ]; then
      echo "ok    mcu/sure $run [$(tail -n 1 "$log.host")]"
    else
      echo "FAIL  mcu/sure $run: host exit $code, board exit $board (see $log)"
      tail -n 4 "$log.host" | sed 's/^/      /'
      fails=$((fails + 1))
    fi
  done
}

# the same layers for 64-bit ARM Linux (a Raspberry Pi, a Jetson): built, and with arm64_run each
# test run under qemu-aarch64.
step_arm64() {
  local name src ran=0 bad=0
  if ! built arm64; then
    while read -r name; do
      echo "FAIL  arm64/$name build (see $OUT/arm64_$name.log)"
    done < "$OUT/arm64.unbuilt"
    return
  fi
  if [ "$arm64_run" -eq 0 ]; then
    echo "ok    arm64 [tests and examples build for ARM Linux; not run: needs" \
      "aarch64-linux-gnu-gcc and qemu-aarch64]"
    return
  fi
  # a compiler whose ARM64 checks end in puts and exit cannot give a guard its thread back
  local traps=1 left=""
  aarch64-linux-gnu-nm "$OUT/arm64_t_poll.o" 2> /dev/null | grep -q " U mettle_crash_trap_ex" ||
    traps=0
  for src in tests/t_*.mettle; do
    name=$(basename "$src" .mettle)
    [ -x "$OUT/arm64_$name" ] || continue
    if [ "$traps" -eq 0 ] && [[ "$ARM64_TRAPS" == *" $name "* ]]; then
      left="$left $name"
      continue
    fi
    ran=$((ran + 1))
    # qemu runs a vfork as a fork, so a child's memory is a copy
    if ! ALPH_FORKS=1 timeout 240 qemu-aarch64 -L "$ARM64_SYSROOT" "$OUT/arm64_$name" \
        > "$OUT/arm64_$name.run" 2>&1; then
      bad=1
      echo "FAIL  arm64/$name (see $OUT/arm64_$name.run)"
      sed 's/^/      /' "$OUT/arm64_$name.run" | grep -m5 -v '^      $'
    fi
  done
  if [ -n "$left" ]; then
    left="; not run, as this compiler's failed checks skip the crash handler:$left"
  fi
  [ "$bad" -eq 0 ] &&
    echo "ok    arm64 [built for ARM Linux; $ran tests run under qemu-aarch64$left]"
}

# the layers for 64-bit RISC-V Linux: built, and with qemu-riscv64 each test run.
step_riscv64() {
  local name src ran=0 bad=0 left=""
  if ! built riscv64; then
    while read -r name; do
      echo "FAIL  riscv64/$name build (see $OUT/rv64_$name.log)"
    done < "$OUT/riscv64.unbuilt"
    return
  fi
  if [ "$rv64_run" -eq 0 ]; then
    echo "ok    riscv64 [tests build for RISC-V Linux; not run: needs qemu-riscv64]"
    return
  fi
  for src in tests/t_*.mettle; do
    name=$(basename "$src" .mettle)
    [ -x "$OUT/rv64_$name" ] || continue
    if [[ "$RV64_TRAPS" == *" $name "* ]]; then
      left="$left $name"
      continue
    fi
    ran=$((ran + 1))
    if ! ALPH_FORKS=1 timeout 240 qemu-riscv64 "$OUT/rv64_$name" > "$OUT/rv64_$name.run" 2>&1; then
      bad=1
      echo "FAIL  riscv64/$name (see $OUT/rv64_$name.run)"
      sed 's/^/      /' "$OUT/rv64_$name.run" | grep -m5 -v '^      $'
    fi
  done
  left="; not run, as no guard takes a thread back on this port:$left"
  if [ "$rv64_seal" -eq 0 ]; then
    left="$left; not built, as cryptex does not build for riscv64:${RV64_SEAL% }"
  fi
  [ "$bad" -eq 0 ] &&
    echo "ok    riscv64 [built for RISC-V Linux; $ran tests run under qemu-riscv64$left]"
}

# the board steps run JOBS at a time, each on its own ports, except clock and irq, which time what
# they see and run alone afterwards.
board_step() {
  local began=$SECONDS
  "step_$1" > "$OUT/$1.out" 2>&1
  echo "$((SECONDS - began))s $1" > "$OUT/$1.secs"
}
if [ "$boards" -eq 1 ]; then
  echo "..    board steps ($((SECONDS - started))s so far)"
  together=(pico2 arm64 riscv64 refused bench)
  alone=()
  if [ "$qemu" -eq 1 ]; then
    together+=(blink tether relay arm device lines harts pair two once sure heap message)
    alone=(clock irq)
  fi
  pool board_step "${together[@]}"
  JOBS=1 pool board_step "${alone[@]}"
  for step in blink tether relay pico2 arm device lines harts pair two once clock sure irq heap \
      message arm64 riscv64 refused bench; do
    [ -f "$OUT/$step.out" ] || continue
    cat "$OUT/$step.out"
    fails=$((fails + $(grep -c '^FAIL' "$OUT/$step.out")))
  done
  echo "..    slowest board steps: $(cat "$OUT"/*.secs | sort -rn | head -3 | tr '\n' ' ')"
fi

echo "..    took $((SECONDS - started))s"
if [ "$fails" -eq 0 ]; then
  if [ "$record" -eq 1 ]; then
    commit=$(git stash create 2> /dev/null)
    echo "${commit:-$(git rev-parse HEAD)}" > "$OUT/passed"
  fi
  echo "PASS"
else
  echo "$fails failed"
  exit 1
fi
