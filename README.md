<p align="center">
  <img src="assets/CrateOS%20Logo.png" alt="CrateOS Crest" width="220" />
</p>

# CrateOS — Self-Hosted Dual-GPU AI & Homelab Infrastructure

Containerized Ubuntu 24.04 infrastructure engineered for local LLM inference, hardware-isolated GPU workloads, encrypted remote access, and autonomous system monitoring.

## Hardware Architecture
| Component | Specification | Assigned Workload |
|---|---|---|
| **Host OS** | Ubuntu 24.04 LTS | Docker Engine, NVIDIA Container Toolkit |
| **GPU 0** | NVIDIA RTX 3070 (8 GB) | Hardware transcoding & auxiliary GPU tasks |
| **GPU 1** | NVIDIA Tesla P40 (24 GB) | Dedicated local LLM inference (`qwen3:30b-a3b` @ 66 tok/s) |
| **Networking** | Tailscale / WireGuard + Cloudflare Tunnel | Zero-trust remote access & encrypted ingress |

## Repository Structure
- `compose/` — Modular Docker Compose definitions (`ai-stack.yml`)
- `scripts/` — Server automation, telemetry, and GitOps sync utilities
- `docs/` — Architecture notes, GPU UUID pinning, and benchmark logs
- `monitoring/` — System health, GPU utilization, and container telemetry configs
- `crateos-ui/` & `dashboard/` — Custom Next.js web interfaces for system telemetry

## Engineering Milestones
- [x] **M1 — Base Infrastructure & Networking:** Ubuntu 24.04 host, Docker Compose stack, encrypted remote access, and automated backups.
- [x] **M2 — Dual-GPU Isolation:** Permanent NVIDIA UUID pinning to split inference (Tesla P40) and transcoding (RTX 3070) across isolated containers.
- [x] **M3 — Local LLM Deployment:** Deployed Ollama + Open WebUI on Tesla P40; benchmarked `qwen3:30b-a3b` at 66 tok/s with 100% VRAM offload.
- [ ] **M4 — Autonomous Ops & Voice Pipeline:** SSD model migration, container/GPU telemetry tools, and Home Assistant voice assistant integration.
