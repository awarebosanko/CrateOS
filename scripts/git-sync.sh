#!/usr/bin/env bash
set -euo pipefail
cd /home/serverman/CrateOS

if [[ -n "$(git status --porcelain)" ]]; then
    CHANGED=$(git status --short | awk '{print $2}' | tr '\n' ' ' | sed 's/ $//')
    git add -A
    git commit -m "Auto-sync $(date '+%Y-%m-%d %H:%M'): ${CHANGED}"
    git push origin main
fi
