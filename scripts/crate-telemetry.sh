#!/usr/bin/env bash
set -euo pipefail

echo "=== CRATEOS TELEMETRY ($(date '+%Y-%m-%d %H:%M:%S %Z')) ==="

echo -e "\n[GPU STATUS]"
nvidia-smi --query-gpu=index,name,temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw,pstate \
  --format=csv,noheader,nounits | while IFS=',' read -r idx name temp util mem_u mem_t pwr pstate; do
    temp_clean=$(echo "$temp" | xargs)
    warn=""
    if [[ "$temp_clean" -ge 80 ]]; then warn=" [THERMAL WARNING]"; fi
    printf "GPU %s (%s): %sC%s | Util: %s%% | VRAM: %s/%s MiB | Power: %sW | State: %s\n" \
      "$(echo "$idx" | xargs)" "$(echo "$name" | xargs)" "$temp_clean" "$warn" \
      "$(echo "$util" | xargs)" "$(echo "$mem_u" | xargs)" "$(echo "$mem_t" | xargs)" \
      "$(echo "$pwr" | xargs)" "$(echo "$pstate" | xargs)"
done

echo -e "\n[SYSTEM LOAD & MEMORY]"
uptime -p
free -h | awk '/^Mem:/ {print "RAM: " $3 " used / " $2 " total (" $7 " available)"}'

echo -e "\n[STORAGE]"
df -h / /mnt/storage | awk 'NR==1 || NR>1 {printf "%-15s %6s / %-6s (%s) -> %s\n", $1, $3, $2, $5, $6}'

echo -e "\n[DOCKER CONTAINERS]"
docker ps -a --format "table {{.Names}}\t{{.Status}}" | head -n 30
