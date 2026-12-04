#!/usr/bin/env python3
"""crate-advisor.py v2.2 - weekly read-only AI infrastructure review."""
import csv
import json
import os
import re
import statistics as st
import sys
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
ADIR = MON / "advisor"
SUG = ADIR / "suggestions.json"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://127.0.0.1:11434").rstrip("/")
MODEL = os.environ.get("ADVISOR_MODEL", os.environ.get("OVERSEER_MODEL", "qwen3:30b-a3b"))
NUM_CTX = int(os.environ.get("ADVISOR_NUM_CTX", "12288"))
REPORTS = ["latest-health.txt", "latest-stack.txt", "latest-telemetry.txt", "latest-storage-health.txt",
           "latest-sec-audit.txt", "latest-trends.txt", "power.log", "overseer-history.jsonl"]
SECRET = re.compile(r"KEY|PASS|TOKEN|SECRET|WEBHOOK", re.I)


def read(name, n=3500):
    p = MON / name
    return p.read_text(errors="ignore").strip()[-n:] if p.exists() else ""


def config_text():
    p = CRATE / "config" / "crate.conf"
    if not p.exists():
        return "(no crate.conf)"
    return "\n".join(l for l in p.read_text().splitlines() if l.strip() and not SECRET.search(l))


def facts():
    out = []
    f = MON / "history" / "vitals.csv"
    if f.exists():
        rows = list(csv.DictReader(f.open()))
        now = time.time()
        wk = [r for r in rows if now - float(r["ts"]) <= 7 * 86400]
        pr = [r for r in rows if 7 * 86400 < now - float(r["ts"]) <= 37 * 86400]
        for col in ("cpu_c", "gpu0_c", "gpu1_c", "drive_max_c", "load1", "ram_pct"):
            a = [float(r[col]) for r in wk if r.get(col)]
            b = [float(r[col]) for r in pr if r.get(col)]
            if len(a) > 50 and len(b) > 50:
                out.append(f"FACT {col}: week avg {st.mean(a):.1f}, prior-30d avg {st.mean(b):.1f}, week max {max(a):.1f}")
        for label, col in (("root disk", "root_pct"), ("storage pool", "pool_pct")):
            d = [(float(r["ts"]), float(r[col])) for r in rows if r.get(col) and now - float(r["ts"]) <= 30 * 86400]
            if len(d) > 100:
                days = (d[-1][0] - d[0][0]) / 86400 or 1
                slope = (d[-1][1] - d[0][1]) / days
                if slope > 0.01:
                    out.append(f"FACT {label} grows {slope * 7:.2f} points/week; full in about {int((100 - d[-1][1]) / slope)} days at this rate")
                else:
                    out.append(f"FACT {label} flat at {d[-1][1]:.0f}% over the last 30 days")
        out.append(f"FACT history spans {len(rows)} samples")
    return "\n".join(out) or "FACT no history yet"


def load_sug():
    return json.loads(SUG.read_text()) if SUG.exists() else []


def save_sug(s):
    ADIR.mkdir(parents=True, exist_ok=True)
    SUG.write_text(json.dumps(s, indent=2))


def norm(t):
    return re.sub(r"\W+", " ", t.lower()).strip()


def llm(prompt):
    if "qwen3" in MODEL:
        prompt += "\n/no_think"
    body = {"model": MODEL, "prompt": prompt, "format": "json", "stream": False,
            "keep_alive": "2m", "options": {"num_ctx": NUM_CTX, "temperature": 0.2}}
    req = urllib.request.Request(f"{OLLAMA}/api/generate", json.dumps(body).encode(),
                                 {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=900) as r:
        raw = json.loads(r.read())["response"]
    return json.loads(re.sub(r"(?s)<think>.*?</think>", "", raw).strip())


def review():
    ctx = {n: read(n) for n in REPORTS}
    fx = facts()
    corpus = "\n".join(ctx.values()) + "\n" + fx
    existing = load_sug()
    known = {norm(s["title"]) for s in existing if s["status"] in ("pending", "rejected")}
    blocks = "\n\n".join(f"--- {n} ---\n{t or '(missing)'}" for n, t in ctx.items())
    prompt = f"""You are the CrateOS infrastructure reviewer for Aiden's home server (Docker stack, RTX 3070 + Tesla P40, mergerfs pool, Gluetun, Jellyfin media server).
Review the data below like a careful sysadmin. Be skeptical; only report what the data supports.

Config (secrets removed):
{config_text()}

Computed facts:
{fx}

Reports:
{blocks}

Already pending or rejected suggestions (do not repeat): {sorted(known) or 'none'}

Return ONLY JSON:
{{"summary": "3-5 sentence plain-English state of the server and what changed",
  "judgments": ["short judgments, e.g. 'storage looks healthy', each tied to the data"],
  "suggestions": [{{"title": "short", "rationale": "why", "evidence": "an EXACT quote copied from the reports or facts above",
                   "proposed_change": "concrete change; include the exact command or config line when possible",
                   "risk": "low|medium|high"}}]}}
Rules: at most 5 suggestions, none if nothing is wrong. Every evidence quote must be copied verbatim. Never invent numbers, hostnames or container names. Prefer fewer, better suggestions."""
    data = llm(prompt)
    new, dropped = [], 0
    for s in data.get("suggestions", [])[:5]:
        ev = str(s.get("evidence", "")).strip()
        if len(ev) < 8 or ev not in corpus or norm(s.get("title", "")) in known or not s.get("title"):
            dropped += 1
            continue
        new.append({"id": f"S{int(time.time())}{len(new)}", "created": datetime.now().isoformat(timespec="minutes"),
                    "title": s["title"], "rationale": s.get("rationale", ""), "evidence": ev,
                    "proposed_change": s.get("proposed_change", ""),
                    "risk": s.get("risk", "medium"), "status": "pending"})
    save_sug(existing + new)
    ADIR.mkdir(parents=True, exist_ok=True)
    day = datetime.now().strftime("%Y-%m-%d")
    md = [f"# CrateOS review {day}  (model {MODEL})", "", data.get("summary", ""), "", "## Judgments"]
    md += [f"- {j}" for j in data.get("judgments", [])]
    md += ["", "## Facts used", fx, "", f"## New suggestions ({len(new)}, {dropped} dropped for unsupported evidence)"]
    for s in new:
        md += [f"### {s['id']}: {s['title']}  [risk: {s['risk']}]", s["rationale"], f"Evidence: `{s['evidence']}`",
               f"Proposed: {s['proposed_change']}", ""]
    (ADIR / f"review-{day}.md").write_text("\n".join(md))
    (ADIR / "latest-review.md").write_text("\n".join(md))
    print(f"Review written: {len(new)} new suggestion(s), {dropped} dropped")


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "run"
    if cmd == "run":
        try:
            review()
        except Exception as e:
            print(f"review failed: {e}")
            sys.exit(1)
        return
    sug = load_sug()
    if cmd == "list":
        for s in sug:
            if s["status"] == "pending":
                print(f"{s['id']}  [{s['risk']}] {s['title']}")
    elif cmd in ("show", "accept", "reject") and len(sys.argv) > 2:
        for s in sug:
            if s["id"] == sys.argv[2]:
                if cmd == "show":
                    print(json.dumps(s, indent=2))
                else:
                    s["status"] = "accepted" if cmd == "accept" else "rejected"
                    save_sug(sug)
                    print(f"{s['id']} -> {s['status']}")
                return
        print("no such id")
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
