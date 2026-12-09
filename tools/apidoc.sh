#!/usr/bin/env bash
# apidoc.sh: builds docs/reference.md from the doc comments in the source. an item with no comment
# is shown by its signature alone and listed on standard error.
#
#   tools/apidoc.sh            writes docs/reference.md
#   tools/apidoc.sh --check    fails if docs/reference.md is out of date

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

check=0
for arg in "$@"; do
  case "$arg" in
    --check) check=1 ;;
    *) echo "usage: tools/apidoc.sh [--check]"; exit 2 ;;
  esac
done

# modules in reading order: what programs use first, the parts below them after.
MODULES=(
  src/machine/machine.mettle
  src/batch/batch.mettle
  src/gpu/gpu.mettle
  src/board/board.mettle
  src/board/once.mettle
  src/board/asks.mettle
  src/board/irq.mettle
  src/actor/actor.mettle
  src/actor/message.mettle
  src/cores/cores.mettle
  src/cores/lanes.mettle
  src/cores/spread.mettle
  src/time/time.mettle
  src/time/wheel.mettle
  src/place/place.mettle
  src/place/words.mettle
  src/place/once.mettle
  src/life/life.mettle
  src/sup/sup.mettle
  src/heap/heap.mettle
  src/record/record.mettle
  src/record/file.mettle
  src/record/show.mettle
  src/name/name.mettle
  src/group/group.mettle
  src/table/table.mettle
  src/door/door.mettle
  src/door/words.mettle
  src/link/link.mettle
  src/seal/seal.mettle
  src/seal/pairs.mettle
  src/poll/poll.mettle
  src/ring/ring.mettle
  src/file/file.mettle
  ports/host/port/net.mettle
  ports/host/port/proc.mettle
  ports/host/port/signal.mettle
  ports/host/port/wire.mettle
  ports/host/port/line.mettle
  ports/host/port/serial.mettle
  src/tether/tether.mettle
  src/tether/relay.mettle
  ports/mcu/port/board.mettle
)

# a section heading: the import path of a source file, or a port file's name and its port.
title_of() {
  case "$1" in
    src/*) t="${1#src/}"; echo "alph/${t%.mettle}" ;;
    ports/*/port/*) p="${1#ports/}"; echo "port/$(basename "${1%.mettle}") (${p%%/*} port)" ;;
    *) echo "$1" ;;
  esac
}

render() {
  echo "# alph reference"
  echo
  echo "This page lists the structs, constants and functions of alph, with the comment from the" \
    "source above each. It is built by \`tools/apidoc.sh\` from the source files, so do not edit" \
    "it by hand. [docs/start.md](start.md) shows how to use the layers. A function named" \
    "\`Type_name__ptr\` is a method: the line under its signature shows how to call it."
  echo
  for file in "${MODULES[@]}"; do
    awk -v file="$file" -v title="$(title_of "$file")" -v missfile="$missing" \
      -f "$ROOT/tools/apidoc.awk" "$file" || return 1
  done
}

target=docs/reference.md
missing="$(mktemp)"
trap 'rm -f "$missing"' EXIT
out="$(render)" || exit 1

status=0
if [ "$check" -eq 1 ]; then
  if [ "$out" != "$(cat "$target" 2>/dev/null)" ]; then
    echo "$target is out of date: run tools/apidoc.sh"
    status=1
  fi
else
  mkdir -p docs
  printf '%s\n' "$out" > "$target"
  echo "wrote $target"
fi

if [ -s "$missing" ]; then
  cat "$missing" >&2
fi
exit "$status"
