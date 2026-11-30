<p align="center">
  <img src="assets/CrateOS%20Logo.png" alt="CrateOS Crest" width="220" />
</p>

# CrateOS — Self-Hosted Dual-GPU AI & Homelab Infrastructure

[![Vault Guard](https://github.com/awarebosanko/CrateOS/actions/workflows/guard.yml/badge.svg)](https://github.com/awarebosanko/CrateOS/actions)
[![Host](https://img.shields.io/badge/host-Ubuntu_24.04_LTS-0F0F15?style=flat&logo=ubuntu&logoColor=E95420)](https://ubuntu.com)
[![GPU 1](https://img.shields.io/badge/GPU_1-Tesla_P40_24GB-0F0F15?style=flat&logo=nvidia&logoColor=76B900)](https://nvidia.com)
[![LLM](https://img.shields.io/badge/LLM-Dumbledore_30.5B-0F0F15?style=flat)](docs/ARCHITECTURE.md)

Containerized Ubuntu 24.04 infrastructure built for local LLM inference, hardware-isolated GPU workloads, encrypted remote access, and automated GitOps tracking.

For full hardware specs, permanent GPU UUID mappings, networking topology, and system handoff notes, see **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)**.

---

## Local LLM Stack ("Dumbledore")
Ollama inference is isolated strictly to the **Tesla P40 (24 GB)** via permanent NVIDIA UUID pinning:

- **Dumbledore (30.5B):** `qwen3:30b-a3b` — Primary daily driver and tool-calling model (~66 tok/s, 100% VRAM offload, `OLLAMA_KEEP_ALIVE=1h`).
- **Dumbledore Lite (27.0B):** `gemma3:27b` — Multimodal/vision model for image analysis.
- **Dumbledore Dev (32.8B):** `qwen2.5-coder:32b` — Dedicated coding, scripting, and systems debugging model.

---

## System Preview
| Bare-Metal Host | Telemetry & Dashboard |
| :---: | :---: |
| <img src="assets/physical-hardware.jpg" alt="CrateOS Server Hardware" width="360" /> | <img src="assets/telemetry-dash.jpg" alt="CrateOS Dashboard" width="360" /> |
| ASUS X99-E chassis with dual-GPU isolation (Tesla P40 + RTX 3070) | Custom 16-bit gothic / Windows 95 telemetry interface |

---

## Hardware Architecture
| Component | Specification | Assigned Workload |
|---|---|---|
| **Host OS** | Ubuntu 24.04.4 LTS | Docker Engine, NVIDIA Container Toolkit |
| **CPU** | Intel Xeon E5-2697 v4 (18C / 36T @ 2.30 GHz) | Container orchestration, virtualization, background jobs |
| **Motherboard** | ASUS X99-E | Above 4G Decoding enabled for 24 GB BAR addressing |
| **Memory** | 48 GB DDR4 (46 GiB usable) | Docker stack & Linux page cache |
| **GPU 0** | NVIDIA RTX 3070 (8 GB) | Hardware transcoding & auxiliary GPU tasks |
| **GPU 1** | NVIDIA Tesla P40 (24 GB) | Dedicated local LLM inference (`crate-ollama`) |
| **OS / AI Storage** | 1 TB Silicon Power SATA SSD (`sde`) | Ubuntu OS, Docker configs, low-latency LLM model storage |
| **Bulk Storage** | 24 TB MergerFS Pool (3x 6 TB Seagate + 1x 8 TB HGST SAS) | Media archive, backups, cold storage |
| **Networking** | Tailscale / WireGuard + Cloudflare Tunnel | Zero-trust remote access & encrypted ingress |

## Repository Structure
- `compose/` — Modular Docker Compose definitions (`ai-stack.yml`)
- `scripts/` — Server automation and GitOps sync (`git-sync.sh`)
- `docs/` — System architecture and engineering handoff (`ARCHITECTURE.md`)
- `monitoring/` — System health, GPU utilization, and container telemetry configs
- `assets/` — Custom 16-bit pixel-art branding and hardware preview photos
- `crateos-ui/` & `dashboard/` — Custom Next.js web interfaces

---

## Engineering Milestones

| Phase | Milestone | Status |
| :--- | :--- | :---: |
| **Media & Vault** | Jellyfin, Seerr, *arr Stack, Gluetun, FlareSolverr & Immich | ✅ Complete |
| **Storage & Backups** | NVMe Boot, 24 TB MergerFS Pool & Kopia Backups | ✅ Complete |
| **Local AI Core** | Ollama (`qwen3:30b-a3b`) & Open-WebUI on Tesla P40 | ✅ Complete |
| **Audio & Telemetry** | Navidrome/Lidarr Smart Shuffle, Homarr & Grafana | 🔄 In Progress |
| **Access & Security** | Cloudflare Tunnels, Dallas VPS WireGuard Proxy & Authelia | 🔄 In Progress |
| **Home Assistant Pipeline** | Morning Briefing, Echo Dot Voice (`faster-whisper`) & Conversational AI | 🔄 In Progress |
| **Workstation & Study** | Engineering RAG Study Tool, DaVinci PostgreSQL & 10GbE Direct Link | 📅 Planned |

<details>
<summary><strong>Future Hardware Upgrades & R&amp;D</strong></summary>

* **Storage & Hardware:** SnapRAID parity drive, motherboard/storage expansion, and GPU upgrades for larger local LLMs.
* **Sandboxed AI Ops Agent:** Human-in-the-loop agent that tests scripts/compose changes in an isolated sandbox and requests approval before pushing to Git.
* **Future Ideas:** Isolated cloud VPS T-Pot honeypot, custom quiet homelab rack, and standalone ROS 2/YOLOv8 UAV tracking.

</details>

*Full architecture breakdown and detailed checklist: **[ROADMAP.md](./ROADMAP.md)***
