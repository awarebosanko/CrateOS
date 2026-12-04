#!/usr/bin/env bash
# crate-storage-deep.sh v2.2 - read-only storage & hardware audit (run as root).
#
#   crate-storage-deep.sh check   read-only health report (default)
#   crate-storage-deep.sh short   report + start SMART short self-tests
#   crate-storage-deep.sh long    report + start SMART extended self-tests
set -uo pipefail

MODE="${1:-check}"
CRATE="${CRATE_HOME:-/home/serverman/CrateOS}"
MON="$CRATE/monitoring"; HIST="$MON/history"; mkdir -p "$HIST"
[ -f "$CRATE/config/crate.conf" ] && . "$CRATE/config/crate.conf"
POOL="${POOL_MOUNT:-/mnt/storage}"
HDD_TEMP_WARN="${HDD_TEMP_WARN:-50}"; HDD_TEMP_FAIL="${HDD_TEMP_FAIL:-55}"
NVME_TEMP_WARN="${NVME_TEMP_WARN:-70}"; NVME_TEMP_FAIL="${NVME_TEMP_FAIL:-80}"
POOL_WARN="${POOL_WARN:-90}"; POOL_FAIL="${POOL_FAIL:-97}"
SM="smartctl"; [ "$(id -u)" != 0 ] && SM="sudo -n smartctl"
W=0; F=0
ok()   { echo "[OK]   $*"; }
warn() { echo "[WARN] $*"; W=$((W+1)); }
fail() { echo "[FAIL] $*"; F=$((F+1)); }
num()  { local v="${1:-}"; v="${v//[^0-9]/}"; echo "${v:-0}"; }

echo "=== CRATEOS STORAGE & HARDWARE AUDIT ($MODE - $(date '+%Y-%m-%d %H:%M:%S')) ==="
command -v smartctl >/dev/null || { fail "smartctl not installed"; echo; echo "SUMMARY: $F fail, $W warn"; exit 2; }

NOW=$(date +%s)
HF="$HIST/smart.csv"
[ -f "$HF" ] || echo "ts,serial,dev,type,temp,realloc,pending,uncorr,crc,poh,wear" > "$HF"

devs=$($SM --scan 2>/dev/null | grep -v '^#' | awk '{print $1}' | grep -v '/dev/bus' | sort -u)
[ -z "$devs" ] && fail "smartctl found no drives (permissions or HBA problem)"

for dev in $devs; do
  out=$($SM -a "$dev" 2>/dev/null)
  [ -z "$out" ] && { warn "$dev: no SMART output"; continue; }
  model=$(echo "$out" | grep -iE '^(Device Model|Model Number|Product):' | head -1 | cut -d: -f2- | xargs)
  serial=$(echo "$out" | grep -iE '^Serial [Nn]umber:' | head -1 | awk '{print $NF}')
  [ -z "$serial" ] && serial="$dev"
  type=ATA
  echo "$out" | grep -qE '^SMART/Health Information' && type=NVME
  echo "$out" | grep -qiE 'grown defect list|Transport protocol:.*SAS' && type=SAS
  echo; echo "[$dev] $model  (S/N $serial, $type)"

  health=$(echo "$out" | grep -iE 'overall-health|SMART Health Status' | head -1 | cut -d: -f2 | xargs)
  case "$health" in PASSED|OK) ok "$dev SMART health: $health" ;; "") warn "$dev: no health status reported" ;; *) fail "$dev SMART health: $health" ;; esac

  temp=0; realloc=0; pending=0; uncorr=0; crc=0; poh=0; wear=0; limit_w=$HDD_TEMP_WARN; limit_f=$HDD_TEMP_FAIL
  case "$type" in
  ATA)
    attr() { echo "$out" | awk -v id="$1" '$1==id {print $10; exit}'; }
    temp=$(num "$(attr 194)"); [ "$temp" = 0 ] && temp=$(num "$(attr 190)")
    realloc=$(num "$(attr 5)"); pending=$(num "$(attr 197)"); uncorr=$(num "$(attr 198)")
    crc=$(num "$(attr 199)"); poh=$(num "$(attr 9)")
    ;;
  SAS)
    temp=$(num "$(echo "$out" | grep -i 'Current Drive Temperature' | head -1 | cut -d: -f2)")
    realloc=$(num "$(echo "$out" | grep -i 'Elements in grown defect list' | head -1 | cut -d: -f2)")
    uncorr=$(echo "$out" | awk '/^(read|write|verify):/ {s+=$NF} END {printf "%d", s}')
    poh=$(num "$(echo "$out" | grep -i 'Accumulated power on time' | head -1 | sed 's/.*hours:minutes *//' | cut -d: -f1)")
    ;;
  NVME)
    limit_w=$NVME_TEMP_WARN; limit_f=$NVME_TEMP_FAIL
    temp=$(num "$(echo "$out" | grep -m1 '^Temperature:' | cut -d: -f2)")
    wear=$(num "$(echo "$out" | grep -m1 '^Percentage Used:' | cut -d: -f2)")
    spare=$(num "$(echo "$out" | grep -m1 '^Available Spare:' | cut -d: -f2)")
    uncorr=$(num "$(echo "$out" | grep -m1 '^Media and Data Integrity Errors:' | cut -d: -f2)")
    poh=$(num "$(echo "$out" | grep -m1 '^Power On Hours:' | cut -d: -f2)")
    cw=$(echo "$out" | grep -m1 '^Critical Warning:' | awk '{print $NF}')
    [ -n "$cw" ] && [ "$cw" != "0x00" ] && fail "$dev NVMe critical warning flag $cw"
    [ "$wear" -ge 80 ] && warn "$dev NVMe wear ${wear}% used"
    [ "${spare:-100}" -le 20 ] && warn "$dev NVMe available spare ${spare}%"
    ;;
  esac

  if   [ "$temp" -ge "$limit_f" ] && [ "$temp" -gt 0 ]; then fail "$dev temperature ${temp}C"
  elif [ "$temp" -ge "$limit_w" ] && [ "$temp" -gt 0 ]; then warn "$dev temperature ${temp}C"
  elif [ "$temp" -gt 0 ]; then ok "$dev temperature ${temp}C"; fi
  [ "$realloc" -gt 100 ] && fail "$dev reallocated/grown defects: $realloc" || { [ "$realloc" -gt 0 ] && warn "$dev reallocated/grown defects: $realloc"; }
  [ "$pending" -gt 0 ] && warn "$dev pending sectors: $pending"
  [ "$uncorr" -gt 0 ] && warn "$dev uncorrectable errors: $uncorr"
  [ "$crc" -gt 0 ] && warn "$dev interface CRC errors: $crc (cable/backplane/HBA link)"
  [ "$poh" -gt 0 ] && echo "       power-on hours: $poh   wear: ${wear}%"

  prev=$(grep ",$serial," "$HF" | tail -1)
  if [ -n "$prev" ]; then
    p_re=$(echo "$prev" | cut -d, -f6); p_pe=$(echo "$prev" | cut -d, -f7); p_un=$(echo "$prev" | cut -d, -f8)
    [ "$realloc" -gt "${p_re:-0}" ] && fail "$dev reallocated count GROWING (${p_re} -> ${realloc})"
    [ "$pending"  -gt "${p_pe:-0}" ] && fail "$dev pending sectors GROWING (${p_pe} -> ${pending})"
    [ "$uncorr"   -gt "${p_un:-0}" ] && fail "$dev uncorrectable errors GROWING (${p_un} -> ${uncorr})"
  fi
  echo "$NOW,$serial,$dev,$type,$temp,$realloc,$pending,$uncorr,$crc,$poh,$wear" >> "$HF"

  st=$(echo "$out" | grep -m1 -E '^# ?1 ')
  if [ -n "$st" ]; then
    if echo "$st" | grep -qiE 'Completed: |Failed|Fatal|unknown failure|electrical|servo|read failure|handling damage'; then
      fail "$dev last self-test FAILED: $(echo "$st" | tr -s ' ' | cut -c1-90)"
    elif echo "$st" | grep -qiE 'Aborted|Interrupted'; then
      warn "$dev last self-test did not finish: $(echo "$st" | tr -s ' ' | cut -c1-90)"
    else ok "$dev last self-test: $(echo "$st" | tr -s ' ' | cut -c1-90)"; fi
  else echo "       no self-test history"; fi

  if [[ "$MODE" == short || "$MODE" == long ]]; then
    if echo "$out" | grep -qiE 'in progress|Self-test routine in progress'; then
      echo "       self-test already running on $dev, not starting another"
    else
      $SM -t "$MODE" "$dev" >/dev/null 2>&1 && echo "Triggered $MODE SMART self-test on $dev" || warn "$dev: could not start $MODE self-test"
    fi
  fi
done

if [ "$(wc -l < "$HF")" -gt 5200 ]; then
  { head -1 "$HF"; tail -n 5000 "$HF"; } > "$HF.tmp" && mv "$HF.tmp" "$HF"
fi

echo; echo "[GPU]"
if command -v nvidia-smi >/dev/null; then
  nvidia-smi --query-gpu=index,name,temperature.gpu,ecc.errors.uncorrected.volatile.total,clocks_throttle_reasons.hw_thermal_slowdown --format=csv,noheader 2>/dev/null |
  while IFS=, read -r i n t e th; do echo "GPU$i$n  temp ${t// /}C  uncorrected ECC:${e}  hw thermal slowdown:${th}"; done
  nvidia-smi >/dev/null 2>&1 && ok "nvidia-smi responding" || fail "nvidia-smi failed (driver/GPU problem)"
fi

echo; echo "[MERGERFS POOL $POOL]"
if mountpoint -q "$POOL"; then
  ok "$POOL is mounted"
  src=$(findmnt -no SOURCE "$POOL" 2>/dev/null)
  [[ "$src" != */* ]] && src=$(awk -v p="$POOL" '$1!~/^#/ && $2==p {print $1; exit}' /etc/fstab 2>/dev/null)
  if [[ "$src" == */* ]]; then
    IFS=: read -ra branches <<< "$src"
    for b in "${branches[@]}"; do
      for p in $b; do
        [ -d "$p" ] && mountpoint -q "$p" && ok "branch mounted: $p" || fail "branch NOT a mountpoint: $p (writes would land on the root disk)"
      done
    done
  fi
  pct=$(df -P "$POOL" | awk 'NR==2 {gsub("%","",$5); print $5}')
  df -h "$POOL" | tail -1
  if   [ "$pct" -ge "$POOL_FAIL" ]; then fail "pool ${pct}% full"
  elif [ "$pct" -ge "$POOL_WARN" ]; then warn "pool ${pct}% full"
  else ok "pool ${pct}% full"; fi
else
  fail "$POOL is NOT mounted. Do not run any destructive commands against it."
fi

echo; echo "[KERNEL LOG - last 7 days]"
kl=$(journalctl -k --since "7 days ago" --no-pager 2>/dev/null)
io=$(echo "$kl" | grep -ciE 'I/O error|blk_update_request|Buffer I/O error|ata[0-9.]+.*(failed command|error)|EXT4-fs error|XFS.*(error|corrupt)')
hba=$(echo "$kl" | grep -ciE 'mpt[23]sas.*(fault|reset|timeout)|SAS.*(error|reset)')
xid=$(echo "$kl" | grep -c 'NVRM: Xid')
[ "$io"  -gt 0 ] && warn "$io disk I/O error lines in kernel log" || ok "no disk I/O errors in kernel log"
[ "$hba" -gt 0 ] && warn "$hba HBA fault/reset lines in kernel log" || ok "no HBA faults"
[ "$xid" -gt 0 ] && warn "$xid NVIDIA Xid events (GPU errors, check which Xid)" || ok "no NVIDIA Xid events"

echo; echo "SUMMARY: $F fail, $W warn"
[ "$F" -gt 0 ] && exit 2; [ "$W" -gt 0 ] && exit 1; exit 0
