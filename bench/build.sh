#!/usr/bin/env bash
# builds every bench program into build/b: alph in release, C -O2, Rust -O3, Go as is. a language
# whose compiler is missing is left out. METTLE names the compiler, mettle on the PATH by default.
set -u
shopt -s nullglob
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$here/.."
out="$root/build/b"
mettle="${METTLE:-mettle}"
mkdir -p "$out"
if [ ! -f "$root/mettle.deps" ]; then
  printf '%s\n' '# >>> mbuild: generated, edits inside this block are overwritten' 'alph=./src' \
    'cryptex=../cryptex/src' '# <<< mbuild' > "$root/mettle.deps"
fi
cd "$here" || exit 2
bad=0
ulimit -v 8000000
for f in alph/*.mettle; do
  n="$(basename "$f" .mettle)"
  if ! nice -n 10 "$mettle" --build -s --release "$f" -I "$root/ports/host" -I . \
      -o "$out/alph_$n" > "$out/alph_$n.log" 2>&1 ||
      grep -B1 warning "$out/alph_$n.log" | grep -q -E "/alph/(src|ports|bench)/"; then
    echo "alph $n: $(grep -m3 -E 'error|warning' "$out/alph_$n.log")"
    bad=1
  fi
done
# one-core programs that start no thread, built again with ports/solo, whose gates take no lock,
# and with ports/lean too, which drops watching, ending from outside, waiting for room and urgency
for n in pingpong_same ring spawn; do
  for layers in solo solo_lean; do
    if ! nice -n 10 "$mettle" --build -s --release "alph/$n.mettle" -I "$root/ports/solo" \
        $([ "$layers" = solo_lean ] && echo "-I $root/ports/lean") -I "$root/ports/host" -I . \
        -o "$out/alph_${n}_$layers" > "$out/alph_${n}_$layers.log" 2>&1; then
      echo "alph $n $layers: $(grep -m3 -E 'error|warning' "$out/alph_${n}_$layers.log")"
      bad=1
    fi
  done
done
if command -v gcc > /dev/null; then
  for f in c/*.c; do
    gcc -O2 -march=native -pthread -fopenmp "$f" -o "$out/c_$(basename "$f" .c)" || bad=1
  done
fi
if command -v go > /dev/null; then
  for f in go/*.go; do
    go build -o "$out/go_$(basename "$f" .go)" "$f" || bad=1
  done
fi
if command -v rustc > /dev/null; then
  for f in rs/*.rs; do
    rustc -C opt-level=3 -C target-cpu=native "$f" -o "$out/rs_$(basename "$f" .rs)" 2>&1 || bad=1
  done
fi
# a Rust program that needs a crate is a folder with a Cargo.toml and its lock file
if command -v cargo > /dev/null; then
  for d in rs/*/; do
    n="$(basename "$d")"
    RUSTFLAGS="-C target-cpu=native" cargo build --release --locked --quiet \
      --manifest-path "$d/Cargo.toml" --target-dir "$out/cargo" || bad=1
    cp "$out/cargo/release/$n" "$out/rs_$n" || bad=1
  done
fi
if command -v erlc > /dev/null; then
  for f in erl/*.erl; do
    erlc -o "$out" "$f" || bad=1
  done
fi
exit "$bad"
