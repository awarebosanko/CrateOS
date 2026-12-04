#!/usr/bin/env python3
"""crate-overseer.py v2.2 - deterministic status + LLM summary + CRITICAL push alerts."""
import json
import os
import re
import time
import urllib.request
from datetime import datetime
from pathlib import Path

CRATE = Path(os.environ.get("CRATE_HOME", "/home/serverman/CrateOS"))


def load_conf():
    p = CRATE / "config" / "crate.conf"
    if not p.exists():
        return
    for line in p.read_text(errors="ignore").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


load_conf()
MON = Path(os.environ.get("CRATE_MON", str(CRATE / "monitoring")))
OUT_FILE = MON / "morning-briefing-health.json"
HISTORY = MON / "overseer-history.jsonl"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://127.0.0.1:11434").rstrip("/")
MODEL = os.environ.get("OVERSEER_MODEL", "qwen3:30b-a3b")
NUM_CTX = int(os.environ.get("OVERSEER_NUM_CTX", "8192"))
MAX_AGE_MIN = {
    "latest-telemetry.txt": 30, "latest-sec-audit.txt": 1560,
    "latest-storage-health.txt": 10080 + 1440, "latest-health.txt": 1560,
    "latest-stack.txt": 30, "latest-trends.txt": 10080 + 1440,
}
REPORTS = {
    "TELEMETRY": "latest-telemetry.txt", "SECURITY": "latest-sec-audit.txt",
    "STORAGE": "latest-storage-health.txt", "HEALTH": "latest-health.txt",
    "STACK": "latest-stack.txt", "TRENDS": "latest-trends.txt",
}
TAG = re.compile(r"^\[(FAIL|WARN)\]\s*(.*)")


def load(name):
    p = MON / name
    if not p.exists():
        return None, None
    return p.read_text(errors="ignore"), (time.time() - p.stat().st_mtime) / 60


def collect():
    alerts, fails, warns, blocks = [], 0, 0, []
    for label, fn in REPORTS.items():
        text, age = load(fn)
        if text is None:
            if fn in ("latest-health.txt", "latest-stack.txt", "latest-trends.txt"):
                continue
            alerts.append((1, f"{label.lower()} report missing ({fn})"))
            warns += 1
            continue
        limit = MAX_AGE_MIN.get(fn)
        if limit and age > limit:
            alerts.append((1, f"{label.lower()} report is stale ({int(age // 60)}h old), its cron job may have stopped"))
            warns += 1
        for line in text.splitlines():
            m = TAG.match(line.strip())
            if m:
                sev = 2 if m.group(1) == "FAIL" else 1
                fails += sev == 2
                warns += sev == 1
                alerts.append((sev, f"{label.lower()}: {m.group(2)}"))
        blocks.append(f"--- {label} ---\n{text.strip()[-2500:]}")
    alerts.sort(key=lambda a: -a[0])
    status = "CRITICAL" if fails else ("WARN" if warns else "GREEN")
    return status, [a[1] for a in alerts], "\n\n".join(blocks), fails, warns


def fallback(status, alerts):
    if not alerts:
        return ("- All monitored systems report healthy.",
                "All systems are healthy this morning. Nothing needs your attention.")
    md = "\n".join(f"- {a}" for a in alerts[:8])
    spoken = (f"The server has {len(alerts)} item{'s' if len(alerts) != 1 else ''} that need attention. "
              f"The most important is: {re.sub(r'[^A-Za-z0-9 .,%-]', ' ', alerts[0])}.")
    return md, spoken


def ask_llm(status, alerts, context):
    facts = "\n".join(f"- {a}" for a in alerts) or "- none"
    prompt = f"""You write a morning server health summary for Aiden. Overall status is already decided: {status}.
Confirmed issues (the only issues that exist; do not add others):
{facts}

Context from the reports, for numbers and detail only:
{context}

Return ONLY valid JSON with exactly these keys:
- "phone_markdown": concise bulleted overview for a phone, issues first, no emojis. If there are no issues, say all clear in one or two bullets and add a couple of useful vitals (temps, disk use) taken from the context.
- "alexa_spoken": one or two natural spoken sentences for text to speech, no symbols, URLs or abbreviations.
Never mention a problem that is not in the confirmed issues list. Do not invent numbers."""
    if "qwen3" in MODEL:
        prompt += "\n/no_think"
    body = {"model": MODEL, "prompt": prompt, "format": "json", "stream": False,
            "keep_alive": "2m", "options": {"num_ctx": NUM_CTX, "temperature": 0.1}}
    req = urllib.request.Request(f"{OLLAMA}/api/generate", json.dumps(body).encode(),
                                 {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=300) as resp:
        raw = json.loads(resp.read().decode())["response"]
    raw = re.sub(r"(?s)<think>.*?</think>", "", raw).strip()
    data = json.loads(raw)
    md, spoken = data.get("phone_markdown"), data.get("alexa_spoken")
    if isinstance(md, list):
        md = "\n".join(str(x) for x in md)
    if not (isinstance(md, str) and isinstance(spoken, str) and md.strip() and spoken.strip()):
        raise ValueError("missing keys")
    return md.strip(), spoken.strip()


def send_alert(status, alerts):
    url = os.environ.get("ALERT_WEBHOOK", "").strip()
    if not url or status != "CRITICAL":
        return
    msg = f"[CrateOS {status}]\n" + "\n".join(f"- {a}" for a in alerts[:6])
    try:
        if "discord.com/api/webhooks" in url:
            req = urllib.request.Request(
                url, json.dumps({"content": msg}).encode(),
                {"Content-Type": "application/json", "User-Agent": "CrateOS-Overseer"},
            )
        else:
            req = urllib.request.Request(
                url, msg.encode(), {"Title": f"CrateOS {status}", "Priority": "high"}
            )
        urllib.request.urlopen(req, timeout=15).read()
    except Exception as e:
        print(f"alert webhook failed: {e}")


def main():
    status, alerts, context, fails, warns = collect()
    source = "llm"
    try:
        md, spoken = ask_llm(status, alerts, context)
    except Exception as e:
        md, spoken = fallback(status, alerts)
        source = f"fallback ({type(e).__name__})"
    report = {"status": status, "alerts": alerts, "phone_markdown": md,
              "alexa_spoken": spoken, "generated_at": datetime.now().isoformat(),
              "summary_source": source, "model": MODEL}
    tmp = OUT_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(report, indent=2))
    tmp.replace(OUT_FILE)
    send_alert(status, alerts)
    with HISTORY.open("a") as h:
        h.write(json.dumps({"ts": int(time.time()), "status": status, "fails": fails,
                            "warns": warns, "source": source}) + "\n")
    print(f"Overseer report written to {OUT_FILE} (Status: {status}, summary: {source})")


if __name__ == "__main__":
    main()
