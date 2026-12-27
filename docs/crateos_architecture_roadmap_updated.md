# CrateOS — Architecture & Project Roadmap (v4.1)

CrateOS is a self-hosted homelab, media ecosystem, and dual-GPU local AI server engineered for apartment-friendly acoustics, practical daily utility, and hands-on systems engineering.

## Status Legend
- `[x]` **Completed** — Deployed and running in production
- `[-]` **In Progress** — Core services live; automation, tuning, or expansion underway
- `[ ]` **Planned** — Scoped for upcoming sprints / Winter Break

---

## Phase 1: Media & Personal Cloud
Self-hosted streaming, music, and photo infrastructure with automated acquisition and zero subscription lock-in.

- `[x]` **1.1 Automated Video Pipeline**
  - **Stack:** Jellyfin (NVENC), Seerr, Sonarr, Radarr, Bazarr, Prowlarr, FlareSolverr, and qBittorrent (routed through `crate-gluetun` VPN kill-switch).
  - **Features:** Custom dub-first / sub-fallback quality profiles, foreign-language filtering, Jellyfin Ratings plugin integration, and a role-scoped private media partition with automated local NFO/cron ingestion and home-screen exclusion.
- `[x]` **1.2 Photo & Video Vault (Immich)**
  - **Stack:** Immich with automated mobile backup, hardware-accelerated processing, and local ML indexing.
- `[-]` **1.3 Audiophile Engine**
  - **Stack:** Navidrome, Lidarr, and custom `smart_shuffle.py` / ListenBrainz (`crateos-brain`) discovery scripting.
  - **Remaining:** Custom Navidrome branding/CSS (or Feishin client), dynamic discovery playlist tuning, and feeding listening history into the local LLM recommender.

---

## Phase 2: Command, Telemetry & Global Access
Centralized visibility, secure remote streaming, and clean client endpoints.

- `[x]` **2.1 Direct-Ingress, SSL & Zero-Trust Access**
  - **Stack:** Direct public routing with `crate-cloudflare-ddns`, Nginx Proxy Manager (wildcard SSL across all subdomains), Authelia SSO/2FA, and Tailscale key-only SSH administration.
  - **Features:** Interactive SSH telemetry boot banner (GPU temps, MergerFS pool, Gluetun status) with `SHLVL == 1` guards.
- `[-]` **2.2 Dashboard & Telemetry Stack**
  - **Stack:** Homarr (central dashboard) + Grafana / Prometheus / Node Exporter.
  - **Remaining:** Finish live Homarr telemetry widgets and expand Grafana dashboards for Docker, GPU, and storage I/O visibility.
- `[x]` **2.3 Custom TV & Mobile Endpoints**
  - **Stack:** Living-room TV client, Moonlight game streaming, and Android head-unit playback.

---

## Phase 3: Local AI, Living Memory & Voice Assistant
Private, locally hosted intelligence running on hardware-isolated dual-GPU compute (Tesla P40 for LLMs, RTX 3070 for visual/transcoding workloads).

- `[x]` **3.1 Local LLM & Visual Core ("Dumbledore")**
  - **Stack:** Ollama (`dumbledore-auto` router running `gemma4:26b` + `qwen3.8:27b` on the Tesla P40), Open WebUI, ComfyUI (`sd_xl_base_1.0` on the RTX 3070), `crate-open-terminal` sandbox, and `crate-searxng`.
  - **Features:** Read-only `/mnt/crateos` ops inspection and nightly SQLite memory reflection (`crate-memory-reflect.py`).
- `[-]` **3.2 Living Memory (Layered Vector Knowledge Base)**
  - **Scope:** Expand beyond nightly SQLite reflection into a multi-tier memory and semantic vector/RAG architecture—combining short-term session recall, a structured long-term user/project profile, and automated indexing of engineering notes, Vault docs, and research papers.
- `[-]` **3.3 Daily Automation, Science & Ops Pipeline**
  - **Done:** 12-job host cron suite (`vitals.csv` → trends → overseer → advisor), activity-aware power state machine, and `crate-morning-briefing.sh` baseline.
  - **Remaining:** Add content-tag exclusion filters for restricted partitions in advisor/overseer/briefing scripts, stand up `n8n` to pull daily arXiv papers (propulsion, robotics, controls, AI) into Dumbledore's RAG, populate `scripts/daily_context.txt`, and wire live `*arr` download counts.
- `[-]` **3.4 Local Voice Assistant ("Jarvis" Pipeline)**
  - **Stack:** Home Assistant Assist + `crate-whisper` (STT) + `crate-piper` / Kokoro (TTS) + reverse-engineered Echo Dot hardware.
  - **Scope:** Natural two-way local voice conversation for hands-free brainstorming, study sessions, wake-up routines, Canvas deadlines, class schedules, and spoken server telemetry.
- `[ ]` **3.5 Engineering RAG & AI Study Tool**
  - **Stack:** Local RAG pipeline + SQLite mistake log + `py-fsrs` spaced repetition hosted alongside Open WebUI.
  - **Scope:** Ingest aerospace/mechanical engineering PDFs, lecture notes, and textbooks for citation-backed Q&A and exam prep (MEEN 305, 315, 260, and 363).

---

## Phase 4: Storage, Rendering & Workstation Synergy
Fast local storage, automated backups, and direct high-speed workstation integration.

- `[x]` **4.1 Storage Pool & Backups**
  - **Stack:** Dedicated NVMe boot/weights drive, 24 TB LSI SAS2308 MergerFS pool, SMART diagnostics, and Kopia automated backups.
- `[ ]` **4.2 Headless Blender Cycles GPU Rendering**
  - **Stack:** Containerized/CLI Blender Cycles pinned to the RTX 3070 (CUDA/OptiX) for scripted CAD assembly and 3D asset renders without touching Tesla P40 VRAM.
- `[ ]` **4.3 10GbE Direct Workstation Link**
  - **Hardware:** Dual Mellanox ConnectX-3 SFP+ NICs connected via a direct-attach copper (DAC) cable between CrateOS and the main workstation.
- `[ ]` **4.4 DaVinci Resolve Collaboration Server**
  - **Stack:** Containerized PostgreSQL project server + automated proxy watch folder for seamless desktop/laptop editing.

---

## Future Hardware & Infrastructure Upgrades
- **SnapRAID Parity Drive:** Dedicated parity drive (sized ≥ largest data drive in the 24 TB pool) for single-drive failure recovery.
- **Custom Homelab Rack ("The Crate"):** Quiet airflow chassis/rack (Arctic/Noctua fans) with an ESP32 or tablet telemetry display.
- **Platform & GPU Expansion:** Newer motherboard/CPU platform for PCIe lane efficiency and next-gen 24–48 GB VRAM GPUs for larger dense models.

## Future R&D / Long-Term Lab
- **Autonomous Coding & Human-in-the-Loop AI Ops:** MCP / OpenHands / Aider for multi-hour coding loops, plus a sandboxed ops agent that drafts/tests Compose and script diffs in staging and opens a Git PR for manual approval.
- **Robotics & UAV Mission Brain:** High-level mission planning on the Tesla P40 communicating over Tailscale/MCP with an onboard Jetson/Pi MAVLink or ROS 2 bridge (keeping real-time flight stabilization strictly on the flight controller).
- **UAV Tracking & Trajectory Prediction (Standalone Repo):** ROS 2, Gazebo, YOLOv8 computer vision, and Kalman filter trajectory prediction.
- **T-Pot Cloud Honeypot:** Isolated, air-gapped cloud VPS running T-Pot for live threat intelligence and attack telemetry.
- **Self-Hosted Game Servers:** Containerized multiplayer game servers gated behind Tailscale or strict auth rules.