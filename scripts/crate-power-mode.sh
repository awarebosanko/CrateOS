#!/usr/bin/env bash
# crate-power-mode.sh v2.2 - activity-aware power management for CrateOS (run as root).
#
#   crate-power-mode.sh auto     decide from time window + activity (use this in cron)
#   crate-power-mode.sh night    deep savings (skipped if busy, FORCE=1 overrides)
#   crate-power-mode.sh eco      moderate savings for peak hours
#   crate-power-mode.sh day      restore full performance + restart stopped NIGHT_STOP containers
#   crate-power-mode.sh status   print current mode and activity
set -uo pipefail

CRATE="${CRATE_HOME:-/home/serverman/CrateOS}"
MON="$CRATE/monitoring"; STATE="$MON/power.state"
[ -f "$CRATE/config/crate.conf" ] && . "$CRATE/config/crate.conf"
mkdir -p "$MON"

NIGHT_START="${NIGHT_START:-0000}"
NIGHT_END="${NIGHT_END:-0700}"
PEAK_START="${PEAK_START-1100}"
PEAK_END="${PEAK_END-1400}"
PEAK_DAYS="${PEAK_DAYS:-1-5}"
IDLE_LOAD_MAX="${IDLE_LOAD_MAX:-1.5}"
GPU_BUSY_PCT="${GPU_BUSY_PCT:-15}"
JELLYFIN_PORT="${JELLYFIN_PORT:-8096}"
JELLYFIN_URL="${JELLYFIN_URL:-http://127.0.0.1:8096}"
JELLYFIN_API_KEY="${JELLYFIN_API_KEY:-}"
OLLAMA_CONTAINER="${OLLAMA_CONTAINER:-crate-ollama}"
NIGHT_STOP="${NIGHT_STOP:-}"
P40_MATCH="${P40_MATCH:-P40}"; RTX_MATCH="${RTX_MATCH:-3070}"
PL_NIGHT_P40="${PL_NIGHT_P40:-}"; PL_ECO_P40="${PL_ECO_P40:-}"
PL_NIGHT_RTX="${PL_NIGHT_RTX:-}"; PL_ECO_RTX="${PL_ECO_RTX:-}"

log() { echo "$(date): $*"; }
have() { command -v "$1" >/dev/null 2>&1; }
hhmm() { date +%H%M; }

in_window() {
  local s=$((10#$1)) e=$((10#$2)) n=$((10#$(hhmm)))
  if [ "$s" -le "$e" ]; then [ "$n" -ge "$s" ] && [ "$n" -lt "$e" ]
  else [ "$n" -ge "$s" ] || [ "$n" -lt "$e" ]; fi
}

in_peak() {
  [ -n "$PEAK_START" ] && [ -n "$PEAK_END" ] || return 1
  local d; d=$(date +%u); local a=${PEAK_DAYS%-*} b=${PEAK_DAYS#*-}
  [ "$d" -ge "$a" ] && [ "$d" -le "$b" ] && in_window "$PEAK_START" "$PEAK_END"
}

busy_reason() {
  local sess; sess=$(who -u 2>/dev/null | awk '$5=="." || $5 ~ /^00:/ {print $1}' | sort -u | tr '\n' ' ')
  if [ -n "${sess// /}" ]; then echo "active login session ($sess)"; return 0; fi
  local l; l=$(cut -d' ' -f1 /proc/loadavg)
  if awk -v l="$l" -v m="$IDLE_LOAD_MAX" 'BEGIN{exit !(l>m)}'; then echo "load $l > $IDLE_LOAD_MAX"; return 0; fi
  if have nvidia-smi; then
    local u; u=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | sort -n | tail -1 | tr -d ' ')
    if [ -n "$u" ] && [ "$u" -gt "$GPU_BUSY_PCT" ]; then echo "GPU util ${u}%"; return 0; fi
  fi
  if [ -n "$JELLYFIN_API_KEY" ]; then
    local n; n=$(curl -s --max-time 5 -H "X-Emby-Token: $JELLYFIN_API_KEY" "$JELLYFIN_URL/Sessions?ActiveWithinSeconds=90" 2>/dev/null | grep -o '"NowPlayingItem"' | wc -l)
    if [ "${n:-0}" -gt 0 ]; then echo "$n active Jellyfin playback(s)"; return 0; fi
  else
    local c; c=$(ss -Htn state established "( sport = :$JELLYFIN_PORT )" 2>/dev/null | wc -l)
    if [ "${c:-0}" -gt 0 ]; then echo "$c open connection(s) on Jellyfin port $JELLYFIN_PORT"; return 0; fi
  fi
  return 1
}

set_governor() {
  local g f
  for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    [ -f "$f" ] || continue
    for g in "$@"; do echo "$g" > "$f" 2>/dev/null && break; done
  done
}
set_epp() {
  local f; for f in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
    [ -f "$f" ] && echo "$1" > "$f" 2>/dev/null; done; return 0
}
set_pl() {
  have nvidia-smi || return 0
  [ -n "$2" ] || return 0
  nvidia-smi --query-gpu=index,name,power.default_limit --format=csv,noheader,nounits 2>/dev/null |
  while IFS=, read -r idx name def; do
    [[ "$name" =~ $1 ]] || continue
    local w="$2"; [ "$w" = default ] && w=${def%.*}; w=${w// /}
    nvidia-smi -i "${idx// /}" -pl "$w" >/dev/null 2>&1 && log "GPU${idx// /} (${name# }) power limit -> ${w}W"       || log "GPU${idx// /} power limit change to ${w}W failed"
  done
}
unload_ollama() {
  have docker || return 0
  local m n=0
  for m in $(docker exec "$OLLAMA_CONTAINER" ollama ps 2>/dev/null | awk 'NR>1 {print $1}'); do
    docker exec "$OLLAMA_CONTAINER" ollama stop "$m" >/dev/null 2>&1 && n=$((n+1))
  done
  [ "$n" -gt 0 ] && log "unloaded $n Ollama model(s) (P40 can drop to idle P8)"; return 0
}
stop_listed() {
  local c stopped=""
  for c in $NIGHT_STOP; do
    if docker ps --format '{{.Names}}' | grep -qx "$c"; then
      docker stop "$c" >/dev/null 2>&1 && { stopped="$stopped $c"; log "stopped $c"; }
    fi
  done
  echo "${stopped# }"
}

cur_mode() { grep -m1 '^mode=' "$STATE" 2>/dev/null | cut -d= -f2; }
write_state() { printf 'mode=%s\nts=%s\nstopped=%s\n' "$1" "$(date +%s)" "${2:-}" > "$STATE"; }

do_night() {
  local why
  if why=$(busy_reason) && [ "${FORCE:-0}" != 1 ]; then log "night mode skipped: busy ($why)"; return 0; fi
  unload_ollama
  set_governor powersave; set_epp power
  set_pl "$P40_MATCH" "$PL_NIGHT_P40"; set_pl "$RTX_MATCH" "$PL_NIGHT_RTX"
  local s; s=$(stop_listed)
  write_state night "$s"
  log "Night power-saving mode active (P40 idle, CPU powersave${s:+, stopped: $s})."
}
do_eco() {
  local why
  if why=$(busy_reason) && [ "${FORCE:-0}" != 1 ]; then
    set_epp balance_power; write_state eco ""; log "Eco mode (peak hours), busy ($why): EPP only."; return 0
  fi
  unload_ollama; set_epp balance_power
  set_pl "$P40_MATCH" "$PL_ECO_P40"; set_pl "$RTX_MATCH" "$PL_ECO_RTX"
  write_state eco ""
  log "Eco mode (peak hours) active."
}
do_day() {
  set_governor schedutil ondemand performance; set_epp balance_performance
  set_pl "$P40_MATCH" default; set_pl "$RTX_MATCH" default
  local c
  for c in $(grep -m1 '^stopped=' "$STATE" 2>/dev/null | cut -d= -f2-); do
    docker start "$c" >/dev/null 2>&1 && log "started $c"
  done
  write_state day ""
  log "Day performance mode restored."
}

case "${1:-auto}" in
  night) do_night ;;
  eco)   do_eco ;;
  day)   do_day ;;
  auto)
    cur=$(cur_mode)
    if in_window "$NIGHT_START" "$NIGHT_END"; then
      if [ "$cur" = night ]; then
        if why=$(busy_reason); then log "activity during night mode ($why), restoring day mode"; do_day; fi
      else
        do_night
      fi
    elif in_peak; then
      [ "$cur" = eco ] || do_eco
    else
      [ "$cur" = day ] || do_day
    fi ;;
  status)
    echo "mode: $(cur_mode || true) ($(cat "$STATE" 2>/dev/null | tr '\n' ' '))"
    busy_reason && echo "(busy now)" || echo "(idle now)"
    nvidia-smi --query-gpu=name,pstate,power.draw,power.limit --format=csv 2>/dev/null ;;
  *) echo "Usage: $0 {auto|night|eco|day|status}"; exit 1 ;;
esac
