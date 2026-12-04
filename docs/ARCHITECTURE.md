# CrateOS — System Architecture & Engineering Handoff

Single source of truth for CrateOS hardware, GPU isolation, networking, AI stack, and automation scripts.

## 1. Host Hardware & Firmware
- **CPU:** Intel Xeon E5-2697 v4 (18 cores / 36 threads @ 2.30 GHz)
- **RAM:** 48 GB DDR4 (46 GiB usable)
- **Motherboard:** ASUS X99-E
- **Host OS:** Ubuntu 24.04.4 LTS
- **OS / AI Drive:** 1 TB Silicon Power SATA SSD (`/dev/sde`)
- **Bulk Storage:** 24 TB MergerFS pool (`/mnt/storage`) across 4x SAS HDDs (3x 6 TB Seagate + 1x 8 TB HGST)
- **BIOS / Boot Configuration:**
  - `Above 4G Decoding`: Enabled (required for Tesla P40 24 GB BAR addressing)
  - `Restore AC Power Loss`: Power On (automatic recovery after outages)
  - `Wait for 'F1' If Error`: Disabled (headless boot safety)
  - **GRUB:** `GRUB_RECORDFAIL_TIMEOUT=5` to prevent indefinite boot hangs after unclean power loss

## 2. Dual-GPU Isolation (Permanent UUID Pinning)
Workloads are strictly separated using immutable NVIDIA UUIDs in Docker Compose rather than volatile PCI index numbers (`0`/`1`):

| GPU | Model | VRAM | Permanent UUID | Assigned Workload |
|---|---|---|---|---|
| **GPU 0** | NVIDIA RTX 3070 | 8 GB | `GPU-329d7dba-5c39-348d-5e35-a593a16e2cfa` | Hardware transcoding & auxiliary GPU tasks |
| **GPU 1** | NVIDIA Tesla P40 | 24 GB | `GPU-edfb61d9-1d11-65bb-3806-f7fb1f2d3ded` | Dedicated local LLM inference (`crate-ollama`) |

## 3. Local AI Stack ("Dumbledore" / CrateOS)
- **Inference Engine:** `crate-ollama` (`ollama/ollama:latest`, port `11434`, pinned to Tesla P40)
  - `OLLAMA_KEEP_ALIVE=1h` (holds model warm in VRAM, then drops P40 to `P8` idle)
  - Custom DNS (`1.1.1.1`, `8.8.8.8`) for reliable container-level registry pulls
- **Web Interface:** `crate-open-webui` (`ghcr.io/open-webui/open-webui:main`, port `3000`)
- **Active Models:**
  - `qwen3:30b-a3b` — Primary daily driver & tool-calling model (~66 tok/s, 100% VRAM offload)
  - `gemma3:27b` — Vision/multimodal fallback

## 4. Networking & Remote Access
- **Zero-Trust Mesh:** Tailscale (primary remote SSH and service access)
- **VPN & Tunnels:** WireGuard (`wg0`) + Cloudflare Tunnel (`cloudflared`) for encrypted ingress
- **Security Posture:** `.env`, `config/`, `backups/`, and local overrides are strictly gitignored; GitHub Actions (`Guard / secret-scan` + `Guard / compose-lint`) validate every push.

## 5. Automation & Repository Modules
- `compose/ai-stack.yml` — Public, modular Docker Compose stack for Ollama + Open WebUI
- `scripts/git-sync.sh` — **Protocol Vault Manager**: 15-minute cron job that pulls remote changes (`--rebase`) and auto-commits/pushes tracked server updates
- `crateos-ui/` & `dashboard/` — Custom Next.js telemetry and control interfaces
- `assets/` — Custom 16-bit gothic pixel-art branding (CrateOS crest, Dumbledore avatar, service icons)

## 6. Local AI Pipeline & Telemetry (Completed)
- **Model Storage:** Migrated 53 GB of Ollama weights from the 24 TB MergerFS SAS pool to the 1 TB Silicon Power SATA SSD (`~/CrateOS/ai_models/ollama`, ~351 MB/s sequential read, <1 ms warm load in VRAM).
- **Dumbledore Model Trio (Open WebUI):**
  - `Dumbledore` (`qwen3:30b-a3b`) — Primary overseer and reasoning model.
  - `Dumbledore Lite` (`gemma3:27b`) — Fast multimodal/vision variant.
  - `Dumbledore Dev` (`qwen2.5-coder:32b`) — Dedicated coding and systems engineering variant.
- **Telemetry (`scripts/crate-telemetry.sh`):** Runs via `crate-stats` alias and a 5-minute cron job writing read-only host snapshots (GPU thermals/VRAM, container states, RAM, storage) to `monitoring/latest-telemetry.txt` (gitignored).
- **GitOps (`scripts/git-sync.sh`):** Protocol Vault Manager runs hourly via cron, on SSH logout (`~/.bash_logout`), and on demand via `vault-sync` with `--autostash`.

## 7. Automated Monitoring, Security & Power Management
See [docs/AUTOMATION.md](AUTOMATION.md) for the full host cron pipeline (`crate-collect.sh`, `crate-storage-deep.sh`, `crate-sec-audit.sh`, `crate-power-mode.sh`, `crate-overseer.py`, `crate-advisor.py`), `config/crate.conf` layout, and read-only Open WebUI reporting boundary.
