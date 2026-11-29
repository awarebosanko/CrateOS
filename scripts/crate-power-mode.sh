#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-night}" # night | day

if [[ "$MODE" == "night" ]]; then
  # Unload all running Ollama models so Tesla P40 drops to P8 idle
  for model in $(docker exec crate-ollama ollama ps 2>/dev/null | awk 'NR>1 {print $1}'); do
    docker exec crate-ollama ollama stop "$model" >/dev/null 2>&1 || true
  done
  for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    [[ -f "$gov" ]] && echo "powersave" > "$gov" 2>/dev/null || true
  done
  echo "$(date): Night power-saving mode active (P40 idle, CPU powersave)."
else
  for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    [[ -f "$gov" ]] && (echo "schedutil" > "$gov" 2>/dev/null || echo "ondemand" > "$gov" 2>/dev/null || echo "performance" > "$gov" 2>/dev/null || true)
  done
  echo "$(date): Day performance mode restored."
fi
