# CrateOS — Architecture & Project Roadmap (v4.0)

CrateOS is a self-hosted homelab, media ecosystem, and local AI server engineered for apartment-friendly acoustics, practical daily utility, and hands-on systems engineering.

## Status Legend

- `[x]` **Completed** — Deployed and running in production
- `[-]` **In Progress** — Core services live; automation, tuning, or expansion underway
- `[ ]` **Planned** — Scoped for upcoming sprints / Winter Break

## Phase 1: Media & Personal Cloud

*Self-hosted streaming, music, and photo infrastructure with automated acquisition and zero subscription lock-in.*

- [x] **1.1 Automated Video Pipeline**
  - **Stack:** Jellyfin, Seerr, Sonarr, Radarr, Bazarr, Prowlarr, FlareSolverr, qBittorrent (routed through Gluetun VPN).
  - **Features:** Custom dub-first / sub-fallback quality profiles, foreign-language filtering, and Jellyfin `Ratings` plugin integration.

- [x] **1.2 Photo & Video Vault (Immich)**
  - **Stack:** Immich with automated mobile backup, hardware-accelerated processing, and local ML indexing.

- [-] **1.3 Audiophile Engine**
  - **Stack:** Navidrome, Lidarr, and custom `smart_shuffle.py` / ListenBrainz discovery scripting.
  - **Remaining:** Refine dynamic discovery playlists and feed listening history into the local LLM recommender.

## Phase 2: Command, Telemetry & Global Access

*Centralized visibility, secure remote streaming, and clean client endpoints.*

- [-] **2.1 Dashboard & Telemetry Stack**
  - **Stack:** Homarr (central dashboard) + Grafana.
  - **Remaining:** Expand Prometheus and Node Exporter dashboards for Docker, GPU, and storage I/O visibility.

- [-] **2.2 Global Access & SSO Gatekeeper**
  - **Stack:** Cloudflare Tunnels (`crate-cloudflared`), Dallas VPS WireGuard proxy (`wg0`), and Authelia.
  - **Remaining:** Finalize friend Jellyfin routing over the Dallas VPS proxy (avoiding Cloudflare video limits) and complete Authelia SSO/2FA enforcement.

- [ ] **2.3 Custom TV Endpoint**
  - **Stack:** Fire Stick / Onn 4K Pro running a custom web-wrapped Jellyfin client and Moonlight for game streaming.

## Phase 3: Local AI & Voice Assistant

*Private, locally hosted intelligence running on dedicated GPU compute.*

- [x] **3.1 Local LLM Core**
  - **Stack:** Ollama (`qwen3:30b-a3b` on Tesla P40) + Open-WebUI.

- [-] **3.2 Daily Automation & Media Recommender**
### Morning Briefing & Recommendations Pipeline (Paused — v2 Baseline Ready)
- **Done:** `crate-morning-briefing.sh` generates quick log output (`briefing.log`) and phone Markdown newsletter (`latest_newsletter.md`, `newsletters/YYYY-MM-DD.md`) via `qwen3:30b-a3b`; `jellyfin_recs.py` authenticates with `MediaBrowser` token header and pulls recommendations.
- **Remaining:** Populate `scripts/daily_context.txt`, add live download/arr counts, and integrate Home Assistant notifications/voice.

- [-] **3.3 Local Voice Assistant (Home Assistant Pipeline)**
  - **Stack:** Home Assistant Assist + `faster-whisper` (STT) + Ollama + reverse-engineered Echo Dot hardware.
  - **Scope:** Conversational, two-way local voice assistant capable of natural back-and-forth dialogue—supporting hands-free study sessions, ranting, and bouncing project ideas around while working—alongside Canvas deadlines, class schedules, exams, weather, news, and server status.

- [ ] **3.4 Engineering RAG & AI Study Tool**
  - **Stack:** Open-WebUI knowledge bases / local RAG pipeline.
  - **Scope:** Ingest aerospace/engineering PDFs, lecture notes, and textbooks for citation-backed Q&A, note synthesis, and spaced-repetition exam prep.

## Phase 4: Storage, Networking & Workstation Synergy

*Fast local storage, automated backups, and direct high-speed workstation integration.*

- [x] **4.1 Storage Pool & Backups**
  - **Stack:** Dedicated NVMe boot/config drive, 24 TB MergerFS storage pool, and Kopia automated backups.

- [ ] **4.2 10GbE Direct Workstation Link**
  - **Hardware:** Dual Mellanox ConnectX-3 SFP+ NICs connected via a direct-attach copper (DAC) cable between CrateOS and the main workstation (no noisy 10GbE switch required).

- [ ] **4.3 DaVinci Resolve Collaboration Server**
  - **Stack:** Containerized PostgreSQL project server + automated proxy watch folder for seamless desktop/laptop video editing.

## Future Hardware & Infrastructure Upgrades

*Planned upgrades gated by budget and hardware lifecycle.*

- **SnapRAID Parity Drive:** Add a dedicated parity drive (sized $\ge$ largest data drive in the 24 TB MergerFS pool) to provide single-drive failure recovery.
- **Storage Expansion:** Additional high-capacity HDDs as library and AI dataset footprints grow.
- **Platform Upgrade:** Newer motherboard/CPU platform to replace the X99-E base with better PCIe lane allocation and power efficiency.
- **LLM GPU Upgrade:** Higher-bandwidth / newer-architecture GPUs to replace or supplement the Tesla P40 for faster local inference and larger context windows.

## Future R&D / Maybe Ideas

*High-interest engineering projects intentionally kept out of the core production path until time and hardware allow.*

- **Sandboxed AI Ops Agent (Human-in-the-Loop):** A local agent that drafts scripts or `docker-compose.yml` changes, validates them against an isolated sandbox mirror of CrateOS, and opens a Git PR / requests manual approval before anything is deployed to production.
- **T-Pot Cloud Honeypot:** Deploy T-Pot on an isolated, throwaway cloud VPS (completely air-gapped from CrateOS and the apartment network) to collect live threat intelligence, attack maps, and security telemetry.
- **Custom Homelab Rack ("The Crate"):** Standard 19" short-depth rack or custom enclosure using quiet fans (Arctic/Noctua) and a single ESP32 or tablet status display.
- **UAV Tracking & Trajectory Prediction (Standalone Repo):** ROS 2, Gazebo, YOLOv8 computer vision, and Kalman filter (`filterpy`) trajectory prediction—maintained as its own dedicated engineering repository.
- **Multi-Modal Vision & ComfyUI:** Local vision models for CAD/breadboard inspection and ComfyUI for creative asset generation.
- **Self-Hosted Game Servers (Back-Pocket Expansion):** Containerized or dedicated game server instances on `crateos` (expanding beyond your existing Minecraft server for multiplayer sessions with friends as needed), gated behind Tailscale or strict port/auth rules rather than exposed publicly.
