#!/usr/bin/env bash
# crate-collect.sh v2.2 - read-only data collectors for CrateOS (Dumbledore).
#
#   crate-collect.sh sample   every 15 min -> appends a CSV row to history/vitals.csv
#   crate-collect.sh stack    every 10 min -> latest-stack.txt (containers, GPUs, power, Ollama)
#   crate-collect.sh trends   weekly       -> latest-trends.txt (7d vs prior 30d anomalies)
set -u
CRATE="${CRATE_HOME:-/home/serverman/CrateOS}"
MON="$CRATE/monitoring"; HIST="$MON/history"
[ -f "$CRATE/config/crate.conf" ] && . "$CRATE/config/crate.conf"
POOL="${POOL_MOUNT:-/mnt/storage}"
IGNORE_STOPPED="${IGNORE_STOPPED:-}"
mkdir -p "$HIST"
have() { command -v "$1" >/dev/null 2>&1; }
stamp() { date '+%Y-%m-%d %H:%M:%S %Z'; }

sample() {
  local f="$HIST/vitals.csv" ts cpu load1 drv gpu0 gpu1 pwr0 pwr1 rootpct poolpct ram
  [ -f "$f" ] || echo "ts,cpu_c,load1,drive_max_c,gpu0_c,gpu1_c,gpu0_w,gpu1_w,root_pct,pool_pct,ram_pct" > "$f"
  ts=$(date +%s)
  cpu=$(sensors 2>/dev/null | awk '/Package id 0/ {gsub(/[+°C]/,"",$4); print int($4); exit}')
  load1=$(cut -d' ' -f1 /proc/loadavg)
  drv=$(for h in /sys/class/hwmon/hwmon*; do
    case "$(cat "$h/name" 2>/dev/null)" in drivetemp|nvme) ;; *) continue ;; esac
    t=$(cat "$h/temp1_input" 2>/dev/null)
    [ -n "$t" ] && echo $((t / 1000))
  done | sort -n | tail -1)
  if have nvidia-smi; then
    mapfile -t g < <(nvidia-smi --query-gpu=temperature.gpu,power.draw --format=csv,noheader,nounits 2>/dev/null)
    gpu0=$(echo "${g[0]:-,}" | cut -d, -f1 | tr -d ' '); pwr0=$(echo "${g[0]:-,}" | cut -d, -f2 | tr -d ' ')
    gpu1=$(echo "${g[1]:-,}" | cut -d, -f1 | tr -d ' '); pwr1=$(echo "${g[1]:-,}" | cut -d, -f2 | tr -d ' ')
  fi
  rootpct=$(df -P / | awk 'NR==2 {gsub("%","",$5); print $5}')
  poolpct=$(mountpoint -q "$POOL" && df -P "$POOL" | awk 'NR==2 {gsub("%","",$5); print $5}' || echo "")
  ram=$(free | awk '/^Mem:/ {printf "%d", $3*100/$2}')
  echo "$ts,${cpu:-},${load1:-},${drv:-},${gpu0:-},${gpu1:-},${pwr0:-},${pwr1:-},${rootpct:-},${poolpct:-},${ram:-}" >> "$f"
  if [ "$(wc -l < "$f")" -gt 13000 ]; then
    { head -1 "$f"; tail -n 12960 "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"
  fi
}

stack() {
  local F=0 W=0
  {
    echo "CrateOS stack snapshot  $(stamp)"
    echo; echo "== Power mode =="
    cat "$MON/power.state" 2>/dev/null; tail -n 3 "$MON/power.log" 2>/dev/null || echo "no power.log"
    echo "cpu governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo n/a)"
    echo; echo "== GPUs =="
    nvidia-smi --query-gpu=index,name,temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw,pstate --format=csv 2>&1
    echo; echo "== Containers (name | status | restarts) =="
    if have docker; then
      PAUSED=$(grep -m1 '^stopped=' "$MON/power.state" 2>/dev/null | cut -d= -f2-)
      while read -r n; do
        line=$(docker inspect -f '{{.Name}} | {{.State.Status}}{{if .State.Health}} ({{.State.Health.Status}}){{end}} | restarts={{.RestartCount}} | started {{.State.StartedAt}}' "$n" 2>/dev/null | sed 's#^/##')
        echo "$line"
        cname=${line%% |*}
        case "$line" in
          *"| restarting"*|*"(unhealthy)"*) echo "[FAIL] container unhealthy/restarting: $line"; F=$((F+1)) ;;
          *"| exited"*|*"| dead"*|*"| created"*)
            case " $PAUSED $IGNORE_STOPPED " in
              *" $cname "*) ;;
              *) echo "[WARN] container not running: $line"; W=$((W+1)) ;;
            esac ;;
        esac
      done < <(docker ps -a --format '{{.Names}}' | sort)
      echo; echo "== Container CPU/MEM =="
      docker stats --no-stream --format '{{.Name}}: cpu {{.CPUPerc}} mem {{.MemUsage}}' 2>/dev/null | sort
    else echo "[FAIL] docker unavailable"; F=$((F+1)); fi
    echo; echo "== Pool / mounts =="
    df -hP | grep -E 'mergerfs|/mnt|/srv' || echo "no pool mounts found"
    echo; echo "== Ollama models loaded =="
    curl -s --max-time 5 http://127.0.0.1:11434/api/ps 2>/dev/null | head -c 1500 || echo "ollama unreachable"
    echo; echo "SUMMARY: $F fail, $W warn"
  } > "$MON/latest-stack.txt.tmp" 2>&1 && mv "$MON/latest-stack.txt.tmp" "$MON/latest-stack.txt"
}

trends() {
  local f="$HIST/vitals.csv" out="$MON/latest-trends.txt"
  [ -f "$f" ] || { echo "no history yet" > "$out"; return; }
  python3 -I - "$f" > "$out.tmp" <<'PY'
import csv, sys, time, statistics as st
rows = list(csv.DictReader(open(sys.argv[1])))
now = time.time(); week = [r for r in rows if now - float(r["ts"]) <= 7*86400]
prior = [r for r in rows if 7*86400 < now - float(r["ts"]) <= 37*86400]
print(f"7-day trends, {len(week)} samples ({time.strftime('%Y-%m-%d %H:%M')})")
for col in ["cpu_c","drive_max_c","gpu0_c","gpu1_c","gpu0_w","gpu1_w","load1","root_pct","pool_pct","ram_pct"]:
    v = [float(r[col]) for r in week if r.get(col) not in ("", None)]
    if not v: continue
    line = f"{col:11} min {min(v):6.1f}  avg {st.mean(v):6.1f}  max {max(v):6.1f}"
    p = [float(r[col]) for r in prior if r.get(col) not in ("", None)]
    if len(p) > 50:
        mu, sd = st.mean(p), (st.pstdev(p) or 1)
        z = (st.mean(v) - mu) / sd
        line += f"  | vs prior 30d avg {mu:.1f}: {st.mean(v)-mu:+.1f}"
        if abs(z) > 2: line += "  <-- ANOMALY"
        if max(v) > mu + 4*sd: line += "  <-- spike"
    print(line)
for label, col in [("root disk", "root_pct"), ("storage pool", "pool_pct")]:
    v = [(float(r[col]), float(r["ts"])) for r in week if r.get(col)]
    if len(v) > 20:
        print(f"{label} change over week: {v[-1][0]-v[0][0]:+.1f} pts")
PY
  mv "$out.tmp" "$out"
}

case "${1:-}" in
  sample) sample ;; stack) stack ;; trends) trends ;;
  *) echo "Usage: $0 {sample|stack|trends}"; exit 1 ;;
esac
