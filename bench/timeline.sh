#!/usr/bin/env bash
# runs bench timeline from build/b: machine b with the GPU on CPUs 8 to 14 and machine a on 0 to 6.
# b is killed stop_ms after a's first round, and each round of a prints with the GPU's mean busy
# percent from nvidia-smi's samples in its span.
# usage: bash ../../bench/timeline.sh [run_ms] [stop_ms]
set -u
run_ms=${1:-8000}
stop_ms=${2:-4000}
gpu="$(mktemp)"
rounds="$(mktemp)"
nvidia-smi --query-gpu=timestamp,utilization.gpu --format=csv,noheader,nounits -lms 50 \
  > "$gpu" 2> /dev/null &
smi=$!
taskset -c 8,10,12,14 ./alph_timeline b > /dev/null 2>&1 &
b=$!
taskset -c 0,2,4,6 ./alph_timeline a "$run_ms" > "$rounds" &
a=$!
tries=0
while ! grep -q '^ROUND' "$rounds" && [ "$tries" -lt 200 ]; do
  sleep 0.05
  tries=$((tries + 1))
done
sleep "$(awk -v s="$stop_ms" 'BEGIN { print s / 1000 }')"
kill -9 "$b" 2> /dev/null
wait "$a"
code=$?
kill "$smi" 2> /dev/null
wait "$smi" 2> /dev/null
awk -F', ' 'NR == FNR {
    split($1, d, /[\/ :.]/)
    t[NR] = mktime(d[1] " " d[2] " " d[3] " " d[4] " " d[5] " " d[6]) * 1000 + d[7]
    u[NR] = $2
    n = NR
    next
  }
  /^ROUND/ {
    split($0, f, /[ =]/)
    from = f[3]
    to = f[5]
    s = 0
    c = 0
    for (i = 1; i <= n; i++) {
      if (t[i] >= from && t[i] <= to) {
        s += u[i]
        c++
      }
    }
    printf "%s gpu_busy_pct=%s\n", $0, (c ? int(s / c) : "none")
    next
  }
  { print }' "$gpu" "$rounds"
rm -f "$gpu" "$rounds"
exit "$code"
