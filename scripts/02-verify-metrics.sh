#!/usr/bin/env bash
# Read the KV pool from /metrics, compute the 79 % load-test size, check swap.
set -euo pipefail

URL="${1:-http://127.0.0.1:8100}"
GATE_MIN="${2:-15927808}"       # report if the pool is below this (target; goal floor 15728640)
METRICS_FILE="/tmp/flare-metrics.txt"

echo "=== Fetching metrics from ${URL}/metrics ==="
curl -fsS "${URL}/metrics" > "$METRICS_FILE"

grep -E '^flare_(total_kv_pages|device_kv_pages|kv_cache_usage_ratio|swapped_requests|admission_rejections_total)' "$METRICS_FILE" || true

TOTAL_PAGES=$(awk '/^flare_total_kv_pages / {print int($2); exit}' "$METRICS_FILE" || echo 0)
if [ "${TOTAL_PAGES:-0}" -gt 0 ]; then
  TOTAL_TOKENS=$((TOTAL_PAGES * 128))
  LOAD_PER_REQ=$(( (TOTAL_TOKENS * 79) / (100 * 32) ))
  echo ""
  echo "Measured KV pool : ${TOTAL_TOKENS} tokens (${TOTAL_PAGES} pages x 128)"
  echo "79% test sizing  : ${LOAD_PER_REQ} tokens/request across 32 concurrent slots"
  if [ "$TOTAL_TOKENS" -lt "$GATE_MIN" ]; then
    echo "NOTE: pool ${TOTAL_TOKENS} is below the target ${GATE_MIN} — continue, size the load test from the measured pool and report the number"
  else
    echo "GATE: ok — pool ${TOTAL_TOKENS} >= ${GATE_MIN}"
  fi
else
  echo "WARNING: could not parse flare_total_kv_pages from ${METRICS_FILE}"
fi

echo ""
echo "=== VmSwap per flare process (must stay < 1024 kB) ==="
for p in $(pgrep -x flare || true); do
  printf "  pid=%s: " "$p"
  grep '^VmSwap:' "/proc/$p/status" || echo "n/a"
done

echo ""
echo "=== Local free memory and swap ==="
free -m | head -n 2
swapon --show || true
