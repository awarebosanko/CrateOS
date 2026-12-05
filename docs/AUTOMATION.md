# CrateOS Automation, Monitoring & Power Pipeline

Read-only monitoring, storage health, security auditing, activity-aware power management, and AI reporting for `crateos` (RTX 3070 + Tesla P40, LSI SAS2308, mergerfs `/mnt/storage`, Gluetun, and Open WebUI).

## Architecture Boundary
Host cron scripts write flat reports and CSV history into `monitoring/` (gitignored). Open WebUI ("Dumbledore") mounts `CrateOS/` at `/mnt/crateos` and reads those reports via `crate_manager_tool.py` without Docker socket or root access. Secrets live only in `config/crate.conf` (`chmod 600`, gitignored) or Open WebUI Valves.

## Active Cron Schedule
| Script | Schedule | User | Role |
| :--- | :--- | :--- | :--- |
| `crate-telemetry.sh` | Every 5 min | `serverman` | Fast live host telemetry (`monitoring/latest-telemetry.txt`). |
| `crate-collect.sh stack` | Every 10 min | `serverman` | Snapshots GPUs, power mode, Ollama models, and containers (`[FAIL]` unhealthy/restarting, `[WARN]` unexpected exits). |
| `crate-collect.sh sample` | Every 15 min | `serverman` | Logs CPU, GPU0/1, `drivetemp`/`nvme`, RAM, and pool % to `monitoring/history/vitals.csv` (90-day cap). |
| `crate-power-mode.sh auto` | Every 15 min | `root` | Overnight (`00:00-07:00`) idle savings (ignores SSH idle >1h, unloads Ollama, pauses `NIGHT_STOP`) & weekday eco (`11:00-14:00`). |
| `git-sync.sh` | Hourly (`:00`) | `serverman` | Auto-pulls, commits, and pushes clean tracked changes to GitHub. |
| `crate-sec-audit.sh` | Daily `03:00` | `root` | Audits SSH, WireGuard/Tailscale, Gluetun kill-switch, DNS, port/auth drift baselines, public endpoints, and TLS expiry. |
| `crate-overseer.py` | Daily `06:45` | `root` | Deterministic `GREEN`/`WARN`/`CRITICAL` status, local Ollama summary (`keep_alive: 2m`), and `CRITICAL` webhook alerts. |
| `crate-morning-briefing.sh` | Daily `07:00` | `serverman` | Generates daily morning briefing from overnight reports. |
| `crate-storage-deep.sh` | Sun `02:00` / 1st `02:30` | `root` | Weekly short / monthly long SMART tests (`smart.csv`), mergerfs branch checks, and `mpt3sas`/Xid kernel log scans. |
| `crate-collect.sh trends` | Sun `06:00` | `serverman` | 7-day min/avg/max vs. prior 30-day baseline anomaly detection (`latest-trends.txt`). |
| `crate-advisor.py` | Sun `08:00` | `serverman` | Weekly read-only infrastructure review and forecasts (`monitoring/advisor/suggestions.json`). |

## Config & Maintenance
- **Config:** `config/crate.conf` (mode `600`, gitignored; holds webhooks, `JELLYFIN_API_KEY`, `NIGHT_STOP`, `IGNORE_STOPPED`, power windows).
- **Persistence:** `/etc/modules-load.d/drivetemp.conf` loads `drivetemp` on boot; `/etc/logrotate.d/crateos` rotates logs weekly.
