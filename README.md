<p align="center">
  <img src="assets/CrateOS%20Logo.png" alt="CrateOS Crest" width="220" />
</p>

<p align="center">
  <img src="assets/Crate%20Jellyfin%20Logo.jpg" alt="CrateOS Logo" width="180" />
</p>

# CrateOS — Self-Hosted Dual-GPU AI & Autonomous Homelab Infrastructure

![Guard](https://github.com/awarebosanko/CrateOS/actions/workflows/guard.yml/badge.svg)
![Host](https://img.shields.io/badge/Host-Ubuntu%2024.04%20LTS-E95420?logo=ubuntu&logoColor=white)
![GPU](https://img.shields.io/badge/GPU%201-Tesla%20P40%2024GB-76B900?logo=nvidia&logoColor=white)
![LLM](https://img.shields.io/badge/LLM-Dumbledore%2030.5B-111827)

Production containerized Ubuntu 24.04 server engineered for **hardware-isolated dual-GPU workloads**, **local LLM inference**, **zero-trust remote access**, and **self-sustaining host automation** (continuous telemetry, SMART storage diagnostics, daily security auditing, activity-aware power management, and AI-assisted infrastructure reviews).

* **Deep Dive:** [System Architecture & Handoff](docs/ARCHITECTURE.md) | [Automation & Cron Pipeline](docs/AUTOMATION.md) | [Architecture Roadmap](crateos_architecture_roadmap.md)

---

## Local LLM Stack ("Dumbledore")

Ollama inference is isolated strictly to the **NVIDIA Tesla P40 (24 GB)** via permanent NVIDIA UUID pinning, keeping the RTX 3070 dedicated to hardware media transcoding:

* **Dumbledore (`qwen3:30b-a3b`):** Primary daily driver and tool-calling model (~65 tok/s, 100% VRAM offload).
* **Dumbledore Lite (`gemma3:27b`):** Multimodal/vision model for image analysis.
* **Dumbledore Dev (`qwen2.5-coder:32b`):** Dedicated coding, scripting, and systems debugging model.
* **Read-Only AI Ops Boundary:** Open WebUI mounts `CrateOS/` read-only at `/mnt/crateos` and queries live host telemetry, storage health, security audits, and `*arr`/qBittorrent queues via `crate_manager_tool.py`—giving the AI full operational visibility without Docker socket or root access.

---

## Autonomous Operations, Security & Power Pipeline

CrateOS runs a 12-job host automation suite that monitors hardware, enforces security baselines, reduces idle power draw, and feeds deterministic reports to local AI agents:

| Subsystem | Scripts | Cadence | What It Does |
| :--- | :--- | :--- | :--- |
| **Live Telemetry & Stack Health** | `crate-telemetry.sh`, `crate-collect.sh` (`sample`, `stack`, `trends`) | 5m / 10m / 15m / Weekly | Logs CPU, dual-GPU temps/wattage, `drivetemp`/`nvme` thermals, RAM, and pool usage to a 90-day rolling CSV (`vitals.csv`). Snapshots all containers every 10 min, flagging `restarting`/`unhealthy` as `[FAIL]` and unexpected exits as `[WARN]`. Computes 7-day vs. 30-day thermal/usage anomalies weekly. |
| **Activity-Aware Power Management** | `crate-power-mode.sh auto` | Every 15 min | Checks active SSH sessions (ignoring sessions idle >1h), CPU load, GPU utilization, and active Jellyfin streams. During overnight idle (`00:00–07:00`), drops CPU to `powersave`, unloads Ollama models (P40 idles ~10W in `P8`), and pauses non-essential containers—auto-waking at `07:00` or on activity. Applies weekday midday `eco` mode (`11:00–14:00`). |
| **Daily Security & VPN Kill-Switch Audit** | `crate-sec-audit.sh` | Daily `03:00` | Audits SSH auth/fail2ban, WireGuard & Tailscale tunnels, Gluetun VPN exit IP & qBittorrent/Prowlarr kill-switch isolation, DNS resolvers, listening-port and account/sudoers drift against accepted baselines, public endpoint HTTP status, and TLS certificate expiry. |
| **Storage & HBA Diagnostics** | `crate-storage-deep.sh` | Sun `02:00` (`short`), 1st `02:30` (`long`) | Runs scheduled SAS/SATA SMART self-tests, tracks drive temperatures and defect growth (`smart.csv`), verifies mergerfs `/mnt/storage` branches, and scans kernel logs for LSI `mpt3sas`, disk I/O, and NVIDIA Xid errors. |
| **AI Overseer & Weekly Advisor** | `crate-overseer.py`, `crate-advisor.py`, `crate-morning-briefing.sh` | Daily `06:45` & `07:00`, Sun `08:00` | Deterministically grades host state (`GREEN`/`WARN`/`CRITICAL`) from `[FAIL]`/`[WARN]` tags, generates concise local-LLM summaries (`keep_alive: 2m`), dispatches `CRITICAL` webhook alerts, and produces weekly disk/thermal forecasts and infrastructure reviews. |
| **GitOps & Secret Hygiene** | `git-sync.sh`, `.github/workflows/guard.yml` | Hourly (`:00`) | Automatically pulls, commits, and pushes clean tracked changes while pre-commit guards and `.gitignore` keep `config/crate.conf`, `.env`, and `monitoring/` strictly local. |

---

## Containerized Service Stack

| Layer | Services | Purpose |
| :--- | :--- | :--- |
| **Local AI & Voice** | `crate-ollama`, `open-webui`, `crate-whisper`, `crate-piper` | Dual-GPU isolated LLM inference, tool-calling web UI, and local STT/TTS voice pipeline. |
| **Media & Automation** | `crate-jellyfin`, `crate-seerr`, `sonarr`, `radarr`, `lidarr`, `prowlarr`, `navidrome`, `immich` | Hardware-transcoded media streaming (RTX 3070), request management, automated acquisition, music streaming, and self-hosted photo archive. |
| **Networking & Security** | `crate-gluetun`, `qbittorrent`, `adguard`, `tailscale`, `crate-wg-vps-tunnel`, Nginx Proxy Manager | VPN kill-switch container networking for downloads, local DNS ad-blocking, zero-trust mesh access, and TLS reverse proxying. |
| **Custom Apps & Ops** | `crateos-ui`, `dashboard`, `brain` (`crateos-brain`) | Custom Next.js telemetry interfaces and ListenBrainz smart-shuffle engine. |

---

## Hardware Architecture

| Component | Specification | Assigned Workload |
| :--- | :--- | :--- |
| **Host OS** | Ubuntu 24.04.4 LTS | Docker Engine, NVIDIA Container Toolkit, host cron suite |
| **CPU** | Intel Xeon E5-2697 v4 (18C / 36T @ 2.30 GHz) | Container orchestration, background automation, virtualization |
| **Motherboard** | ASUS X99-E | Above 4G Decoding enabled for 24 GB BAR addressing |
| **Memory** | 48 GB DDR4 (46 GiB usable) | Docker stack & Linux page cache |
| **GPU 0** | NVIDIA RTX 3070 (8 GB) | Hardware media transcoding (NVENC) & auxiliary GPU tasks |
| **GPU 1** | NVIDIA Tesla P40 (24 GB) | Dedicated local LLM inference (`crate-ollama`) |
| **OS / AI Storage** | 1 TB Silicon Power SATA SSD (`sde`) | Ubuntu OS, Docker configs, low-latency LLM model weights |
| **Bulk Storage** | 24 TB MergerFS Pool (2x 6 TB Seagate + 1x 8 TB HGST SAS via LSI SAS2308) | Media archive, backups, cold storage |
| **Networking** | Tailscale / WireGuard + Reverse Proxy | Zero-trust admin access & encrypted public ingress |

---

## Repository Structure

```text
CrateOS/
├── .github/workflows/          # CI secret-scanning & repo hygiene guards
├── assets/                     # Custom branding and hardware preview media
├── brain/                      # Python smart-shuffle & recommendation engine
├── compose/                    # Modular Docker Compose stacks (ai-stack.yml, etc.)
├── crateos-ui/ & dashboard/    # Custom Next.js web dashboards & telemetry UIs
├── docs/
│   ├── ARCHITECTURE.md         # Full hardware specs, GPU UUID pinning & network topology
│   └── AUTOMATION.md           # Complete cron schedule, script roles & log maintenance
├── immich/                     # Self-hosted photo/video management stack
├── scripts/
│   ├── crate-collect.sh        # 15m vitals CSV, 10m stack snapshot, weekly trend anomalies
│   ├── crate-power-mode.sh     # Activity-aware night/eco/day CPU, GPU & container manager
│   ├── crate-sec-audit.sh      # Daily SSH, VPN kill-switch, DNS, port/auth & TLS audit
│   ├── crate-storage-deep.sh   # SMART self-tests, mergerfs checks & mpt3sas/Xid log scan
│   ├── crate-overseer.py       # Daily deterministic health grader & local-LLM summarizer
│   ├── crate-advisor.py        # Weekly read-only infrastructure & capacity advisor
│   ├── crate-telemetry.sh      # 5m fast host telemetry collector
│   ├── crate-morning-briefing.sh # Daily 07:00 briefing generator
│   └── git-sync.sh             # Hourly automated GitOps sync
├── crateos_architecture_roadmap.md # Long-term infrastructure & R&D roadmap
└── docker-compose.override.yml # Local service overrides

<p align="center">
  <img src="assets/Crate%20Jellyfin%20Logo.jpg" alt="CrateOS Logo" width="160" />
</p>

# CrateOS — Dual-GPU Local AI & Autonomous Homelab

![Guard](https://github.com/awarebosanko/CrateOS/actions/workflows/guard.yml/badge.svg)
![Host](https://img.shields.io/badge/Host-Ubuntu%2024.04%20LTS-E95420?logo=ubuntu&logoColor=white)
![GPU](https://img.shields.io/badge/AI%20GPU-Tesla%20P40%2024GB-76B900?logo=nvidia&logoColor=white)
![Media](https://img.shields.io/badge/Media%20GPU-RTX%203070%208GB-76B900?logo=nvidia&logoColor=white)
![LLM](https://img.shields.io/badge/LLM-Dumbledore%2030.5B-111827)

Self-hosted Ubuntu 24.04 infrastructure engineered for **hardware-isolated dual-GPU workloads**, **local LLM inference**, **zero-trust remote access**, and **12-job autonomous host operations** (telemetry, SMART diagnostics, daily security audits, activity-aware power management, and AI-assisted reviews).

> **Docs:** [System Architecture](docs/ARCHITECTURE.md) · [Automation & Cron Pipeline](docs/AUTOMATION.md) · [Roadmap](crateos_architecture_roadmap.md)

---

## System Architecture

```mermaid
flowchart LR
    subgraph Ingress["Remote Access & Ingress"]
        CF["Cloudflare / Reverse Proxy"]
        TS["Tailscale Zero-Trust Admin"]
    end

    subgraph Compute["CrateOS Host (Xeon E5-2697 v4 · 48GB DDR4)"]
        direction TB
        GPU1["Tesla P40 (24GB VRAM)<br/>Ollama: Dumbledore 30.5B"]
        GPU0["RTX 3070 (8GB VRAM)<br/>Jellyfin NVENC Transcoding"]
        OPS["12-Job Cron Suite<br/>Telemetry · Security · Power · SMART"]
        OWUI["Open WebUI (Dumbledore)<br/>Read-Only /mnt/crateos"]
    end

    subgraph Storage["Storage & Downloads"]
        VPN["Gluetun VPN Kill-Switch<br/>qBittorrent · Prowlarr"]
        POOL["24 TB MergerFS Pool<br/>LSI SAS2308 HBA"]
    end

    CF --> GPU0
    CF --> OWUI
    TS --> Compute
    OPS -- "Flat Reports & CSVs" --> OWUI
    OWUI --> GPU1
    VPN --> POOL
    GPU0 --> POOL
