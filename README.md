<p align="center">
  <img src="assets/CrateOS%20Logo.png" alt="CrateOS Crest" width="220" />
</p>

# CrateOS — Self-Hosted Dual-GPU AI & Homelab Infrastructure

[![Vault Guard](https://github.com/awarebosanko/CrateOS/actions/workflows/guard.yml/badge.svg)](https://github.com/awarebosanko/CrateOS/actions)
[![Autonomous Host](https://img.shields.io/badge/host-Ubuntu_24.04_LTS-0F0F15?style=flat&logo=ubuntu&logoColor=E95420)](https://ubuntu.com)
[![VRAM Target](https://img.shields.io/badge/GPU_1-Tesla_P40_24GB-0F0F15?style=flat&logo=nvidia&logoColor=76B900)](https://nvidia.com)
[![Primary Intelligence](https://img.shields.io/badge/LLM-Dumbledore_30.5B-0F0F15?style=flat&logo=magic&logoColor=D3D3D3)](https://github.com/awarebosanko/CrateOS/docs/ARCHITECTURE.md)

Containerized Ubuntu 24.04 infrastructure engineered for local LLM inference, hardware-isolated GPU workloads, encrypted remote access, and autonomous system monitoring.

---

## The "Dumbledore" Local Overseer Trio
Our customized `ollama` model pipeline offloads local generation strictly to the **Tesla P40**:

*   🧙‍♂️ **Dumbledore (30.5B):** `qwen3:30b-a3b` running natively with `OLLAMA_KEEP_ALIVE=1h` (VRAM cache). Our default overseer; dry, sharp, and highly conversational.
*   ⚡ **Dumbledore Lite (27.0B):** `gemma3:27b`. Multimodal/vision-capable overseer for image inputs and quick low-latency triage.
*   💻 **Dumbledore Dev (32.8B):** `qwen2.5-coder:32b`. Pure coding/systems wizard, calibrated for terminal-dense tasks, automation pipelines, and infrastructure debugging.

---

## 📷 The Preview / Server Showroom
*Proving it’s built, not rented. Below are snapshots of the bare-metal host environment and current interface telemetry:*

| The Physical Hardware | Telemetry Preview |
| :---: | :---: |
| <img src="assets/physical-hardware.jpg" alt="Tesla P40 Homelab Server Hardware" width="360" /> | <img src="assets/telemetry-dash.jpg" alt="Custom Pixelated Terminal/Grafana Telemetry Dashboard" width="360" /> |
| **"Crate" Server Chassis** (ASUS X99-E, Tesla P40 + RTX 3070 custom dual-GPU cooling array) | **Windows-95/Gothic Telemetry Interface** running Custom UI & Dashboard telemetry |

> *To update these showcase pictures: snap your hardware/OS setup, rename the images to `physical-hardware.jpg` and `telemetry-dash.jpg` and add them into the `/assets` directory.*

---

## Hardware Architecture
| Component | Specification | Assigned Workload |
|---|---|---|
| **Host OS** | Ubuntu 24.04 LTS | Docker Engine, NVIDIA Container Toolkit |
| **GPU 0** | NVIDIA RTX 3070 (8 GB) | Hardware transcoding & auxiliary GPU tasks |
| **GPU 1** | NVIDIA Tesla P40 (24 GB) | Dedicated local LLM inference (`crate-ollama`) |
| **Networking** | Tailscale / WireGuard + Cloudflare Tunnel | Zero-trust remote access & encrypted ingress |

## Repository Structure
- `compose/` — Modular Docker Compose definitions (`ai-stack.yml`)
- `scripts/` — Server automation, telemetry, and GitOps sync utilities (e.g. `git-sync.sh`)
- `docs/` — System architecture and dual-GPU handoff notes
- `monitoring/` — System health, GPU utilization, and container telemetry configs
- `crateos-ui/` & `dashboard/` — Custom Next.js web interfaces for system telemetry

## Engineering Milestones
*   [x] **M1 — Base Infrastructure & Networking:** Ubuntu 24.04 host, Docker Compose stack, encrypted remote access, and automated backups.
*   [x] **M2 — Dual-GPU Isolation:** Permanent NVIDIA UUID pinning to split inference (Tesla P40) and transcoding (RTX 3070) across isolated containers.
*   [x] **M3 — Local LLM Deployment:** Deployed Ollama + Open WebUI on Tesla P40; benchmarked `qwen3:30b-a3b` at 66 tok/s with 100% VRAM offload.
*   [ ] **M4 — Autonomous Ops & Voice Pipeline:** SSD model migration, container/GPU telemetry tools, and Home Assistant voice assistant integration.
