#!/usr/bin/env bash
set -euo pipefail

echo "=== CRATEOS SECURITY AUDIT ($(date '+%Y-%m-%d %H:%M:%S %Z')) ==="

echo -e "\n[SSH AUTH - LAST 24H]"
journalctl -u ssh --since "24 hours ago" --no-pager 2>/dev/null | grep -E "Failed password|Accepted|Invalid user" | tail -n 20 || echo "No SSH auth events."

echo -e "\n[VPN / GLUETUN EXIT CHECK]"
docker exec crate-gluetun wget -qO- https://ipinfo.io/json 2>/dev/null | grep -E '"ip"|"city"|"country"|"org"' || echo "Gluetun container not reachable or named differently."

echo -e "\n[WIREGUARD & TAILSCALE]"
wg show 2>/dev/null | grep -E "interface:|latest handshake:|transfer:" || echo "No active wg0 interface."
tailscale status 2>/dev/null | head -n 10 || echo "Tailscale unavailable."

echo -e "\n[DNS RESOLUTION]"
getent hosts github.com >/dev/null && echo "Internal/Host DNS: OK" || echo "DNS RESOLUTION FAILED"

echo -e "\n[LISTENING PORTS]"
ss -tuln | awk 'NR==1 || /LISTEN/' | head -n 30
