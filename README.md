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

## Engineering Milestones
- [x] **M1 — Base Infrastructure & Networking:** Ubuntu 24.04 host, Docker Compose stack, encrypted remote access, and automated backups.
- [x] **M2 — Dual-GPU Isolation:** Permanent NVIDIA UUID pinning to split inference (Tesla P40) and transcoding (RTX 3070) across isolated containers.
- [x] **M3 — Local LLM Deployment:** Deployed Ollama + Open WebUI on Tesla P40; benchmarked `qwen3:30b-a3b` at 66 tok/s with 100% VRAM offload.
- [ ] **M4 — Autonomous Ops & Voice Pipeline:** SSD model migration, container/GPU telemetry tools, and Home Assistant voice assistant integration.
