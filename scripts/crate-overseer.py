#!/usr/bin/env python3
import json
import urllib.request
from pathlib import Path
from datetime import datetime

MON_DIR = Path("/home/serverman/CrateOS/monitoring")
OUT_FILE = MON_DIR / "morning-briefing-health.json"

def read_log(name):
    p = MON_DIR / name
    return p.read_text(errors="ignore")[-4000:] if p.exists() else f"{name} not found."

logs = (
    f"--- TELEMETRY ---\n{read_log('latest-telemetry.txt')}\n\n"
    f"--- SECURITY ---\n{read_log('latest-sec-audit.txt')}\n\n"
    f"--- STORAGE ---\n{read_log('latest-storage-health.txt')}"
)

prompt = f"""Analyze these CrateOS server logs. Return ONLY valid JSON with these exact keys:
- "status": "GREEN", "WARN", or "CRITICAL"
- "alerts": array of short strings for any real issues (empty array if all clear)
- "phone_markdown": concise bulleted health overview for Aiden's phone (no emojis)
- "alexa_spoken": 1-2 natural spoken sentences for TTS (no symbols, URLs, or abbreviations)

Logs:
{logs}
/no_think"""

req = urllib.request.Request(
    "http://127.0.0.1:11434/api/generate",
    data=json.dumps({
        "model": "qwen3:30b-a3b",
        "prompt": prompt,
        "format": "json",
        "stream": False
    }).encode("utf-8"),
    headers={"Content-Type": "application/json"}
)

with urllib.request.urlopen(req, timeout=120) as resp:
    raw = json.loads(resp.read().decode("utf-8"))["response"]
    report = json.loads(raw)
    report["generated_at"] = datetime.now().isoformat()
    OUT_FILE.write_text(json.dumps(report, indent=2))
    print(f"Overseer report written to {OUT_FILE} (Status: {report.get('status')})")
