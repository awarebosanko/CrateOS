#!/usr/bin/env bash
set -euo pipefail
cd /home/serverman/CrateOS

# Pull any web UI uploads (like assets/) first to avoid conflicts
git pull --rebase --autostash origin main --quiet || true

if [[ -n "$(git status --porcelain)" ]]; then
    CHANGED=$(git status --short | awk '{print $2}' | tr '\n' ' ' | sed 's/ $//')
    git add -A
    git commit -m "Vault Manager Sync ($(date '+%Y-%m-%d %H:%M')): ${CHANGED}"
    git push origin main
fi
