#!/usr/bin/env bash
# crate-sec-audit.sh v2.2 - daily read-only security audit for CrateOS (run as root).
#
#   crate-sec-audit.sh                 full audit
#   crate-sec-audit.sh --accept        accept current listening ports + auth files as baseline
set -uo pipefail

CRATE="${CRATE_HOME:-/home/serverman/CrateOS}"
MON="$CRATE/monitoring"; mkdir -p "$MON"
[ -f "$CRATE/config/crate.conf" ] && . "$CRATE/config/crate.conf"
GLUETUN="${GLUETUN:-crate-gluetun}"
WG_PEER_IP="${WG_PEER_IP:-10.10.10.1}"
VPS_IP="${VPS_IP:-}"
VPS_EXPECT_OPEN="${VPS_EXPECT_OPEN:-22 80 443}"
VPS_PROBE_PORTS="${VPS_PROBE_PORTS:-21 22 23 25 80 443 2375 2376 3306 5432 6379 8080 8096 8123 8989 7878 9000 9090 9443 11434 27017}"
DOMAIN="${DOMAIN:-crateos.top}"
DNS_CHECK_HOST="${DNS_CHECK_HOST:-media.$DOMAIN}"
TLS_HOST="${TLS_HOST:-media.$DOMAIN}"
PUBLIC_HOSTS="${PUBLIC_HOSTS:-media jellyseerr ai photos music auth}"
ADMIN_HOSTS="${ADMIN_HOSTS:-}"
EXPECT_VPN_COUNTRY="${EXPECT_VPN_COUNTRY:-}"
EXPECT_DNS="${EXPECT_DNS:-}"
SSH_FAIL_WARN="${SSH_FAIL_WARN:-100}"
BASE_PORTS="$MON/sec.ports.baseline"; BASE_AUTH="$MON/sec.auth.baseline"

W=0; F=0
ok()   { echo "[OK]   $*"; }
warn() { echo "[WARN] $*"; W=$((W+1)); }
fail() { echo "[FAIL] $*"; F=$((F+1)); }
have() { command -v "$1" >/dev/null 2>&1; }
dk()   { have docker && docker "$@"; }

ports_now() { ss -tulnH 2>/dev/null | awk '{print $1, $5}' | grep -vE ' (127\.|\[::1\]|\[?fe80)' | sed 's/%[^:]*//' | sort -u; }
auth_now() {
  { awk -F: '$3>=1000 || $3==0 {print "user:"$1":"$3":"$7}' /etc/passwd
    for f in /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys; do [ -f "$f" ] && echo "keys:$f:$(sha256sum "$f" | cut -c1-16)"; done
    for f in /etc/sudoers /etc/sudoers.d/*; do [ -f "$f" ] && echo "sudo:$f:$(sha256sum "$f" | cut -c1-16)"; done
  } | sort; }

if [ "${1:-}" = "--accept" ]; then
  ports_now > "$BASE_PORTS"; auth_now > "$BASE_AUTH"; echo "Baselines updated in $MON"; exit 0
fi

echo "=== CRATEOS SECURITY AUDIT ($(date '+%Y-%m-%d %H:%M:%S %Z')) ==="

echo -e "\n[SSH AUTH - LAST 24H]"
unit=ssh; systemctl list-units --all 2>/dev/null | grep -q 'sshd.service' && unit=sshd
ev=$(journalctl -u "$unit" --since "24 hours ago" --no-pager 2>/dev/null)
nfail=$(echo "$ev" | grep -cE 'Failed password|Invalid user')
echo "failed/invalid attempts: $nfail"
echo "$ev" | grep -E 'Accepted' | tail -n 10
[ "$nfail" -gt "$SSH_FAIL_WARN" ] && warn "$nfail failed SSH attempts in 24h (is SSH reachable from the internet?)" || ok "failed SSH attempts: $nfail"
if have sshd; then
  cfg=$(sshd -T 2>/dev/null)
  echo "$cfg" | grep -qi '^passwordauthentication yes' && warn "SSH password authentication is ENABLED" || ok "SSH password auth disabled"
  echo "$cfg" | grep -qiE '^permitrootlogin (yes)' && fail "SSH root login permitted" || ok "SSH root login not permitted with password"
fi
if have fail2ban-client; then
  b=$(fail2ban-client status sshd 2>/dev/null | awk -F: '/Currently banned/ {gsub(/ /,"",$2); print $2}')
  t=$(fail2ban-client status sshd 2>/dev/null | awk -F: '/Total banned/ {gsub(/ /,"",$2); print $2}')
  [ -n "$b" ] && ok "fail2ban sshd: ${b} banned now, ${t} total" || warn "fail2ban sshd jail not reporting"
fi

echo -e "\n[WIREGUARD & TAILSCALE]"
wg_cmd() {
  if have wg && wg show 2>/dev/null | grep -q 'interface:'; then wg "$@"
  elif dk ps --format '{{.Names}}' | grep -qx 'crate-wg-vps-tunnel'; then dk exec crate-wg-vps-tunnel wg "$@"
  else return 1; fi
}
if [ -n "$VPS_IP" ]; then
  wg_cmd show 2>/dev/null | grep -E "interface:|latest handshake:|transfer:" || echo "No active wg interface."
  wg_prefix="${WG_PEER_IP%.*}."
  peer=$(wg_cmd show all allowed-ips 2>/dev/null | awk -v p="$wg_prefix" '$0 ~ p {print $1, $2; exit}')
  if [ -n "$peer" ]; then
    set -- $peer
    hs=$(wg_cmd show "$1" latest-handshakes 2>/dev/null | awk -v k="$2" '$1==k {print $2}')
    if [ -z "${hs:-}" ] || [ "$hs" = 0 ]; then fail "VPS tunnel peer ($1) has never completed a handshake"
    else age=$(( $(date +%s) - hs )); [ "$age" -gt 300 ] && fail "VPS tunnel handshake ${age}s old (tunnel likely down)" || ok "VPS tunnel handshake ${age}s ago"; fi
  else
    warn "no WireGuard peer matching ${wg_prefix}* found (clear VPS_IP in crate.conf if VPS is retired)"
  fi
  ping -c2 -W2 "$WG_PEER_IP" >/dev/null 2>&1 && ok "VPS peer $WG_PEER_IP answers ping" || fail "VPS peer $WG_PEER_IP unreachable"
else
  echo "VPS_IP is empty (VPS retired) - skipping VPS WireGuard check."
fi
if have tailscale; then
  tailscale status 2>/dev/null | head -n 10
  tailscale status --json 2>/dev/null | grep -q '"BackendState": "Running"' && ok "Tailscale running" || warn "Tailscale not in Running state"
else echo "Tailscale unavailable."; fi

echo -e "\n[VPN / GLUETUN EXIT CHECK]"
if dk ps --format '{{.Names}}' | grep -qx "$GLUETUN"; then
  gluetun_id=$(dk inspect -f '{{.Id}}' "$GLUETUN" 2>/dev/null)
  info=$(dk exec "$GLUETUN" wget -qO- --timeout=10 https://ipinfo.io/json 2>/dev/null)
  echo "$info" | grep -E '"ip"|"city"|"country"|"org"'
  vip=$(echo "$info" | grep -m1 '"ip"' | sed 's/.*: *"\(.*\)".*/\1/')
  hip=$(curl -s --max-time 8 https://ipinfo.io/ip 2>/dev/null)
  echo "home public IP: ${hip:-unknown}"
  if [ -z "${vip:-}" ]; then fail "Gluetun has no outbound connectivity (tunnel down, kill switch engaged)"
  elif [ -n "${hip:-}" ] && [ "$vip" = "$hip" ]; then fail "VPN LEAK: Gluetun exit IP equals home IP"
  else ok "Gluetun exit IP ($vip) differs from home IP"; fi
  [ -n "$EXPECT_VPN_COUNTRY" ] && { echo "$info" | grep -q "\"country\": \"$EXPECT_VPN_COUNTRY\"" && ok "exit country $EXPECT_VPN_COUNTRY" || warn "exit country is not $EXPECT_VPN_COUNTRY"; }
  hs=$(dk inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$GLUETUN" 2>/dev/null)
  [ -n "$hs" ] && { [ "$hs" = healthy ] && ok "Gluetun healthcheck: healthy" || warn "Gluetun healthcheck: $hs"; }
  for c in $(dk ps --format '{{.Names}}' | grep -E 'qbit|prowlarr'); do
    mode=$(dk inspect -f '{{.HostConfig.NetworkMode}}' "$c" 2>/dev/null)
    if [[ "$mode" == *"$GLUETUN"* ]] || [[ -n "$gluetun_id" && "$mode" == *"$gluetun_id"* ]]; then
      cip=$(dk exec "$c" wget -qO- --timeout=8 https://ipinfo.io/ip 2>/dev/null || dk exec "$c" curl -s --max-time 8 https://ipinfo.io/ip 2>/dev/null)
      if [ -z "$cip" ]; then warn "$c routes via Gluetun but could not read its IP"
      elif [ "$cip" != "${vip:-x}" ]; then fail "$c IP ($cip) differs from Gluetun exit ($vip)"
      else ok "$c exits via Gluetun ($cip)"; fi
    else
      fail "$c network mode '$mode' is NOT behind Gluetun (kill switch bypass)"
    fi
  done
else warn "Gluetun container '$GLUETUN' not running or named differently"; fi

echo -e "\n[DNS RESOLUTION]"
for h in github.com "$DNS_CHECK_HOST"; do getent hosts "$h" >/dev/null && ok "resolves $h" || fail "DNS RESOLUTION FAILED for $h"; done
RESOLV="${RESOLV_FILE:-/etc/resolv.conf}"; [ -r "$RESOLV" ] || RESOLV=/run/systemd/resolve/resolv.conf
NS_LIST=$(grep -E '^nameserver' "$RESOLV" 2>/dev/null | awk '{print $2}')
[ -z "$NS_LIST" ] && have resolvectl && NS_LIST=$(resolvectl dns 2>/dev/null | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | sort -u)
[ -z "$NS_LIST" ] && warn "could not determine DNS resolvers (no resolv.conf, resolvectl empty)"
echo "resolvers: $(echo $NS_LIST)"
have resolvectl && resolvectl status 2>/dev/null | grep -E 'Current DNS Server|DNS Servers' | head -4
if [ -n "$EXPECT_DNS" ]; then
  for s in $NS_LIST; do
    echo " $EXPECT_DNS " | grep -q " $s " && ok "resolver $s is expected" || warn "unexpected resolver $s (possible DNS leak path)"; done
fi
dk ps --format '{{.Names}}' | grep -qi adguard && ok "AdGuard container running" || warn "no AdGuard container running"

echo -e "\n[LISTENING PORTS]"
ss -tuln | awk 'NR==1 || /LISTEN/' | head -n 30
if [ -f "$BASE_PORTS" ]; then
  new=$(comm -13 "$BASE_PORTS" <(ports_now))
  gone=$(comm -23 "$BASE_PORTS" <(ports_now))
  [ -n "$new" ]  && warn "NEW listening ports since baseline: $(echo $new | tr '\n' ';')" || ok "no new listening ports vs baseline"
  [ -n "$gone" ] && echo "   (no longer listening: $(echo $gone | tr '\n' ';'))"
else ports_now > "$BASE_PORTS"; warn "no port baseline existed, created one now (review it, then run --accept)"; fi

echo -e "\n[AUTH / ACCOUNT DRIFT]"
if [ -f "$BASE_AUTH" ]; then
  d=$(diff <(cat "$BASE_AUTH") <(auth_now) | grep '^[<>]')
  [ -n "$d" ] && { warn "users/keys/sudoers changed since baseline:"; echo "$d" | sed 's/^/     /'; } || ok "users, authorized_keys, sudoers unchanged"
else auth_now > "$BASE_AUTH"; warn "no auth baseline existed, created one now (review, then --accept)"; fi

echo -e "\n[EXTERNAL EXPOSURE]"
if [ -n "$VPS_IP" ]; then
  openp=""
  for p in $VPS_PROBE_PORTS; do timeout 2 bash -c "</dev/tcp/$VPS_IP/$p" 2>/dev/null && openp="$openp $p"; done
  echo "VPS $VPS_IP open ports:${openp:- none}"
  for p in $openp; do echo " $VPS_EXPECT_OPEN " | grep -q " $p " || fail "VPS port $p open to the internet and not expected"; done
  [ -z "$(for p in $openp; do echo " $VPS_EXPECT_OPEN " | grep -q " $p " || echo x; done)" ] && ok "VPS exposes only expected ports ($VPS_EXPECT_OPEN)"
else echo "VPS_IP not set in crate.conf, skipping VPS port probe"; fi
for h in $PUBLIC_HOSTS; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://$h.$DOMAIN" 2>/dev/null)
  case "$code" in 2*|3*|401|403) ok "$h.$DOMAIN -> $code" ;; *) fail "$h.$DOMAIN -> ${code:-no response}" ;; esac
done
for h in $ADMIN_HOSTS; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://$h" 2>/dev/null)
  case "$code" in 2*|3*|401|403) fail "ADMIN host $h is publicly reachable (HTTP $code)" ;; *) ok "admin host $h not public (${code:-no response})" ;; esac
done
if have openssl; then
  exp=$(echo | timeout 10 openssl s_client -servername "$TLS_HOST" -connect "$TLS_HOST:443" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  if [ -n "$exp" ]; then days=$(( ($(date -d "$exp" +%s) - $(date +%s)) / 86400 ))
    [ "$days" -lt 5 ] && fail "TLS cert for $TLS_HOST expires in ${days}d" || { [ "$days" -lt 14 ] && warn "TLS cert expires in ${days}d" || ok "TLS cert for $TLS_HOST valid for ${days}d"; }
  else warn "could not read TLS cert for $TLS_HOST"; fi
fi

echo -e "\n[CONTAINER RISK]"
if have docker; then
  for c in $(docker ps --format '{{.Names}}'); do
    flags=$(docker inspect -f '{{if .HostConfig.Privileged}}privileged {{end}}{{range .Mounts}}{{if eq .Source "/var/run/docker.sock"}}docker.sock {{end}}{{end}}{{if eq .HostConfig.NetworkMode "host"}}host-net{{end}}' "$c" 2>/dev/null)
    [ -n "${flags// /}" ] && echo "   $c: $flags"
  done
  echo "   (info only: Portainer, Watchtower and Autoheal legitimately need docker.sock.)"
fi

echo -e "\n[UPDATES]"
if have apt-get; then
  sec=$(apt-get -s upgrade 2>/dev/null | grep -c '^Inst.*[Ss]ecurity')
  [ "${sec:-0}" -gt 0 ] && warn "$sec security updates pending" || ok "no pending security updates"
fi
[ -f /var/run/reboot-required ] && warn "reboot required"

echo -e "\nSUMMARY: $F fail, $W warn"
[ "$F" -gt 0 ] && exit 2; [ "$W" -gt 0 ] && exit 1; exit 0
