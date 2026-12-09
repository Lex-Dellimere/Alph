#!/usr/bin/env bash
# runs a command while nvidia-smi samples the GPU every 50 ms, and adds gpu_busy_pct to its RESULT
# line: the mean of the samples that saw a kernel run, which leaves out loading before the work.
set -u
samples="$(mktemp)"
nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits -lms 50 > "$samples" \
  2> /dev/null &
smi=$!
out="$("$@")"
code=$?
kill "$smi" 2> /dev/null
wait "$smi" 2> /dev/null
busy="$(awk '$1 > 0 {s += $1; n++} END {if (n) printf "%d", s / n; else print 0}' "$samples")"
rm -f "$samples"
echo "$out" | sed "/^RESULT /s/\$/ gpu_busy_pct=$busy/"
exit "$code"
