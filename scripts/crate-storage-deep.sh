#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-check}" # check | short | long
echo "=== CRATEOS STORAGE & HARDWARE AUDIT ($MODE - $(date '+%Y-%m-%d %H:%M:%S')) ==="

for dev in /dev/sda /dev/sdb /dev/sdc /dev/sdd /dev/sde; do
  if [[ -b "$dev" ]]; then
    echo -e "\n[$dev]"
    smartctl -H -A "$dev" 2>/dev/null | grep -iE "result|realloc|pending|uncorrect|temp|grown defect" || true
    if [[ "$MODE" == "short" || "$MODE" == "long" ]]; then
      smartctl -t "$MODE" "$dev" >/dev/null 2>&1 || true
      echo "Triggered $MODE SMART self-test on $dev"
    fi
  fi
done

echo -e "\n[GPU ECC ERRORS]"
nvidia-smi --query-gpu=index,name,ecc.errors.uncorrected.volatile.total --format=csv,noheader 2>/dev/null || true

echo -e "\n[MERGERFS POOL]"
df -h /mnt/storage
