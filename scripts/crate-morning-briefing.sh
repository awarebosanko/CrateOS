#!/usr/bin/env bash
set -Eeuo pipefail

BASE="/home/serverman/CrateOS/scripts"
ENV_FILE="$HOME/.config/crateos.env"
[[ -f "$ENV_FILE" ]] && source "$ENV_FILE"

OLLAMA_URL="${OLLAMA_URL:-http://127.0.0.1:11434/api/generate}"
MODEL="${OLLAMA_MODEL:-qwen3:30b-a3b}"
WEBHOOK_URL="${CRATE_WEBHOOK_URL:-}"

CONTEXT_FILE="$BASE/daily_context.txt"
LATEST="$BASE/latest_newsletter.md"
BRIEF_LOG="$BASE/briefing.log"
ARCHIVE="$BASE/newsletters"
BRIEF_ARCHIVE="$BASE/briefings"
mkdir -p "$ARCHIVE" "$BRIEF_ARCHIVE"

TODAY="$(date +%F)"
DATE_HUMAN="$(date '+%A, %B %d, %Y')"

WEATHER="$(python3 - <<'PY'
import urllib.request, json
try:
    raw = urllib.request.urlopen("https://wttr.in/College+Station?format=j1", timeout=10).read().decode()
    cur = json.loads(raw)["current_condition"][0]
    print(f"{cur['weatherDesc'][0]['value']}, {cur['temp_F']}F (feels {cur['FeelsLikeF']}F), wind {cur['windspeedMiles']} mph")
except Exception:
    print("Weather unavailable")
PY
)"

STORAGE="$(df -h /mnt/storage 2>/dev/null | awk 'NR==2 {print $3 " used of " $2 " (" $5 ")"}')"
CONTAINERS="$(docker ps --format '{{.Names}}' 2>/dev/null | wc -l)"
UNHEALTHY="$(docker ps --filter health=unhealthy --format '{{.Names}}' 2>/dev/null | paste -sd ', ' -)"
STOPPED="$(docker ps -a --filter status=exited --format '{{.Names}}' 2>/dev/null | paste -sd ', ' -)"
SERVER_DATA="Containers: ${CONTAINERS:-0} | Unhealthy: ${UNHEALTHY:-None} | Stopped: ${STOPPED:-None} | Storage: ${STORAGE:-N/A}"

NEWS_ITEMS="$(python3 - <<'PY'
import urllib.request, xml.etree.ElementTree as ET
feeds = [("HN", "https://hnrss.org/frontpage"), ("Verge", "https://www.theverge.com/rss/index.xml")]
out, seen = [], set()
for src, url in feeds:
    try:
        root = ET.fromstring(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "CrateOS/2.0"}), timeout=10).read())
        for it in root.findall(".//item")[:5]:
            t = (it.findtext("title") or "").strip()
            l = (it.findtext("link") or "").strip()
            if t and t.lower() not in seen:
                seen.add(t.lower())
                out.append(f"[{src}] {t} ({l})")
    except Exception:
        pass
print("\n".join(out[:10]) or "No headlines available")
PY
)"

PERSONAL_NOTES="None logged"
[[ -s "$CONTEXT_FILE" ]] && PERSONAL_NOTES="$(cat "$CONTEXT_FILE")"

RECENT_BRIEFINGS=""
for f in "$BRIEF_ARCHIVE"/*.txt; do
    [[ -f "$f" ]] || continue
    [[ "$(basename "$f" .txt)" == "$TODAY" ]] && continue
    RECENT_BRIEFINGS+=$'\n---\n'"$(cat "$f")"$'\n'
done
RECENT_BRIEFINGS="$(printf '%s\n' "$RECENT_BRIEFINGS" | tail -c 8000)"

SOURCE_DATA="DATE: $DATE_HUMAN
WEATHER: $WEATHER
SERVER: $SERVER_DATA
NEWS:
$NEWS_ITEMS
NOTES:
$PERSONAL_NOTES
RECENT:
$RECENT_BRIEFINGS"

call_llm() {
    jq -n --arg model "$MODEL" --arg prompt "$1" \
      '{model:$model,prompt:$prompt,stream:false,think:false,options:{temperature:0.85,top_p:0.92,repeat_penalty:1.12,num_predict:1400}}' |
    curl -fsSL --max-time 600 "$OLLAMA_URL" -H "Content-Type: application/json" -d @- |
    jq -er '.response | select(type == "string" and length > 0)' |
    python3 -c 'import re, sys; out = re.sub(r"<think>[\s\S]*?</think>", "", sys.stdin.read()).strip(); assert out; print(out)'
}

BRIEFING="$(call_llm "You are Aiden's casual, smart CrateOS morning host. Vary your opening, tone, and structure each day—never use a rigid checklist or invent classes/exams/facts not in NOTES or NEWS. Keep it natural (~300-500 words if busy, shorter if quiet) and avoid repeating RECENT briefings.
$SOURCE_DATA")"

printf '%s\n' "$BRIEFING" > "$BRIEF_ARCHIVE/$TODAY.txt"
{ echo "=== $DATE_HUMAN ==="; echo "$BRIEFING"; echo; } | tee -a "$BRIEF_LOG"

NEWSLETTER="$(call_llm "Write Aiden's mobile Markdown morning newsletter for $DATE_HUMAN (~800-1,200 words when material warrants). Use headings, links, 'why it matters' context, weather/commute, notes (only if logged), and server stats. Never invent commitments or metrics.
$SOURCE_DATA")"

TMP="$(mktemp "$BASE/newsletter.XXXXXX")"
{ echo "# CrateOS Morning Newsletter"; echo; echo "**$DATE_HUMAN**"; echo; echo "$NEWSLETTER"; } > "$TMP"
mv "$TMP" "$LATEST"
cp "$LATEST" "$ARCHIVE/$TODAY.md"
echo "Saved $LATEST"

NEWS_ITEMS="$(python3 - <<'PY'
import urllib.request, xml.etree.ElementTree as ET
feeds = [("HN", "https://hnrss.org/frontpage"), ("Verge", "https://www.theverge.com/rss/index.xml")]
out, seen = [], set()
for src, url in feeds:
    try:
        root = ET.fromstring(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "CrateOS/2.0"}), timeout=10).read())
        for it in root.findall(".//item")[:5]:
            t = (it.findtext("title") or "").strip()
            l = (it.findtext("link") or "").strip()
            if t and t.lower() not in seen:
                seen.add(t.lower())
                out.append(f"[{src}] {t} ({l})")
    except Exception:
        pass
print("\n".join(out[:10]) or "No headlines available")
PY
)"

PERSONAL_NOTES="None logged"
[[ -s "$CONTEXT_FILE" ]] && PERSONAL_NOTES="$(cat "$CONTEXT_FILE")"

RECENT_BRIEFINGS=""
for f in "$BRIEF_ARCHIVE"/*.txt; do
    [[ -f "$f" ]] || continue
    [[ "$(basename "$f" .txt)" == "$TODAY" ]] && continue
    RECENT_BRIEFINGS+=$'\n---\n'"$(cat "$f")"$'\n'
done
RECENT_BRIEFINGS="$(printf '%s\n' "$RECENT_BRIEFINGS" | tail -c 8000)"

SOURCE_DATA="DATE: $DATE_HUMAN
WEATHER: $WEATHER
SERVER: $SERVER_DATA
NEWS:
$NEWS_ITEMS
NOTES:
$PERSONAL_NOTES
RECENT:
$RECENT_BRIEFINGS"

call_llm() {
    jq -n --arg model "$MODEL" --arg prompt "$1" \
      '{model:$model,prompt:$prompt,stream:false,think:false,options:{temperature:0.85,top_p:0.92,repeat_penalty:1.12,num_predict:1400}}' |
    curl -fsSL --max-time 600 "$OLLAMA_URL" -H "Content-Type: application/json" -d @- |
    jq -er '.response | select(type == "string" and length > 0)'
}

BRIEFING="$(call_llm "You are Aiden's casual, smart CrateOS morning host. Vary your opening, tone, and structure each day—never use a rigid checklist or invent classes/exams/facts not in NOTES or NEWS. Keep it natural (~300-500 words if busy, shorter if quiet) and avoid repeating RECENT briefings.
$SOURCE_DATA")"

printf '%s\n' "$BRIEFING" > "$BRIEF_ARCHIVE/$TODAY.txt"
{ echo "=== $DATE_HUMAN ==="; echo "$BRIEFING"; echo; } | tee -a "$BRIEF_LOG"

NEWSLETTER="$(call_llm "Write Aiden's mobile Markdown morning newsletter for $DATE_HUMAN (~800-1,200 words when material warrants). Use headings, links, 'why it matters' context, weather/commute, notes (only if logged), and server stats. Never invent commitments or metrics.
$SOURCE_DATA")"

TMP="$(mktemp "$BASE/newsletter.XXXXXX")"
{ echo "# CrateOS Morning Newsletter"; echo; echo "**$DATE_HUMAN**"; echo; echo "$NEWSLETTER"; } > "$TMP"
mv "$TMP" "$LATEST"
cp "$LATEST" "$ARCHIVE/$TODAY.md"
echo "Saved $LATEST"
