#!/usr/bin/env bash
# runs each line of bench/list RUNS times, the sides of a workload taking turns, and prints for
# each metric the median with the least and most beside it.
#   bash bench/run.sh                  every workload
#   bash bench/run.sh pingpong_cross   the workloads named
#   bench/list.local, when there, holds more lines of the same form
#   RUNS=7 TIMEOUT=60 bash bench/run.sh
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here/../build/b" || exit 2
RUNS="${RUNS:-5}"
# c_peak adds peak_kb, the largest resident set of the run's processes
peak=()
[ -x ./c_peak ] && peak=(./c_peak)
TIMEOUT="${TIMEOUT:-120}"
raw="$(mktemp)"
lines=()
while IFS= read -r l; do
  lines+=("$l")
done < <(cat "$here/list" "$here/list.local" 2>/dev/null | grep -v '^#' | grep '|')
works=()
for l in "${lines[@]}"; do
  w="$(echo "${l%%|*}" | xargs)"
  [[ " ${works[*]} " == *" $w "* ]] || works+=("$w")
done
if [ $# -gt 0 ]; then
  works=("$@")
fi
echo "cpu: $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)"
echo "governor: $(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_governor 2>/dev/null)"
echo "load before: $(cut -d' ' -f1-3 /proc/loadavg)  runs: $RUNS"
wi=0
for w in "${works[@]}"; do
  wi=$((wi + 1))
  for r in $(seq 1 "$RUNS"); do
    si=0
    for l in "${lines[@]}"; do
      IFS='|' read -r lw side cmd <<< "$l"
      lw="$(echo "$lw" | xargs)"
      side="$(echo "$side" | xargs)"
      [ "$lw" = "$w" ] || continue
      si=$((si + 1))
      got="$(timeout "$TIMEOUT" "${peak[@]}" bash -c "$cmd" 2>/dev/null)"
      result="$(echo "$got" | grep '^RESULT ' | head -2)"
      if [ "$(echo "$result" | grep -c .)" -ne 1 ]; then
        echo "$wi|$si|$w|$side|FAIL|$(echo "$got" | grep -m1 FAIL | tr '|' ' ')" >> "$raw"
        continue
      fi
      used="$(echo "$got" | grep -m1 '^PEAK ' | cut -d' ' -f2-)"
      for kv in $(echo "$result" | cut -d' ' -f3-) $used; do
        echo "$wi|$si|$w|$side|${kv%%=*}|${kv#*=}" >> "$raw"
      done
    done
  done
done
echo "load after: $(cut -d' ' -f1-3 /proc/loadavg)"
sort -t'|' -k1,1n -k2,2n -k5,5 -k6,6g "$raw" | awk -F'|' '
  function flush() {
    if (n == 0) return
    if (key == "FAIL") { printf "  %-22s FAIL %s\n", side, v[1]; n = 0; return }
    m = (n % 2) ? v[(n + 1) / 2] : (v[n / 2] + v[n / 2 + 1]) / 2
    if (key == "cpu_pct") {
      printf "  %-22s %-20s %12.2f  (%.2f-%.2f)\n", side, "cores_busy", m / 100, v[1] / 100,
        v[n] / 100
    } else {
      printf "  %-22s %-20s %12.0f  (%.0f-%.0f)\n", side, key, m, v[1], v[n]
    }
    n = 0
  }
  {
    g = $1 "|" $2 "|" $5
    if (g != last) { flush(); if ($3 != work) { work = $3; print work }; last = g }
    side = $4; key = $5; n++; v[n] = $6
  }
  END { flush() }'
rm -f "$raw"
