# CrateOS Automation, Monitoring & Power Pipeline

Read-only monitoring, storage health, security auditing, activity-aware power management, and AI reporting for `crateos` (RTX 3070 + Tesla P40, LSI SAS2308 `mpt3sas`, mergerfs `/mnt/storage`, Gluetun, and Open WebUI).

## Architecture Boundary
Host cron scripts write flat reports and CSV history into `monitoring/` (gitignored). Open WebUI ("Dumbledore") mounts `CrateOS/` at `/mnt/crateos` and reads those reports via `crate_manager_tool.py`—giving the AI live system visibility without Docker socket or root access. All API keys and webhooks live exclusively in `config/crate.conf` (`chmod 600`, gitignored) or Open WebUI Valves.

## Script Reference

| Script | Schedule | Role |
| :--- | :--- | :--- |
| `scripts/crate-collect.sh sample` | Every 15 min (user) | Logs CPU, GPU0/GPU1 temps & power, `drivetemp` max, load, RAM, `/`, and `/mnt/storage` (`pool_pct`) to `monitoring/history/vitals.csv` (~90-day rolling cap). |
| `scripts/crate-collect.sh stack` | Every 10 min (user) | Snapshots power mode, GPUs, loaded Ollama models, and all Docker containers into `monitoring/latest-stack.txt`, flagging `restarting`/`unhealthy` containers as `[FAIL]`. |
| `scripts/crate-collect.sh trends` | Sun 06:00 (user) | Computes 7-day min/avg/max vs. prior 30-day baseline and flags thermal/usage anomalies in `monitoring/latest-trends.txt`. |
| `scripts/crate-storage-deep.sh` | Sun 02:00 (`short`), 1st 02:00 (`long`) (root) | Audits SAS/SATA SMART health, temps, and defect growth (`monitoring/history/smart.csv`), verifies `/mnt/storage` mergerfs branches, and scans kernel logs for `mpt3sas`, disk I/O, and NVIDIA Xid errors. |
| `scripts/crate-sec-audit.sh` | Daily 03:00 (root) | Audits SSH auth, WireGuard/Tailscale, Gluetun exit IP & qBittorrent/Prowlarr kill-switch isolation, DNS, listening-port & auth drift baselines (`--accept`), public endpoints, and TLS cert expiry. |
| `scripts/crate-power-mode.sh auto` | Every 15 min (root) | Activity-aware power manager. Overnight (`00:00-07:00`) when idle: sets CPU `powersave`, unloads Ollama models (P40 idles ~10W in `P8`), and pauses non-essential `NIGHT_STOP` containers (`immich_machine_learning`, `crate-whisper`, `crate-piper`, `audiomuse-worker`), auto-restarting them at `07:00` or on activity. Midday (`11:00-14:00` Mon-Fri): applies `eco` mode (`balance_power` + idle model unload). |
| `scripts/crate-overseer.py` | Daily 06:45 (root) | Deterministically computes `GREEN`/`WARN`/`CRITICAL` from `[FAIL]`/`[WARN]` tags, generates phone/spoken summaries via local Ollama (`keep_alive: 2m`), and sends `CRITICAL` push alerts if `ALERT_WEBHOOK` is set. |
| `scripts/crate-advisor.py` | Sun 08:00 (user) | Weekly read-only infrastructure review using deterministic disk/temp forecasts and verbatim log evidence (`monitoring/advisor/suggestions.json`). Never modifies the host. |

## Config & Log Maintenance
- **Config:** `config/crate.conf` (mode `600`, gitignored; template in bundle `crate.conf.example`).
- **Log Rotation:** `/etc/logrotate.d/crateos` (weekly, 8 compressed rotations, `copytruncate`).
- **Backups:** Replaced script versions are archived in `~/crate-backups/`.
