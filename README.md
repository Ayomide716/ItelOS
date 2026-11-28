# ZERO OS

**Maximum performance. Minimum overhead. Zero unnecessary bloat.**

A lightweight, AOSP-based Android operating system designed around low-memory devices.
First target: **itel A50 (A667L), Unisoc T603, 2 GB RAM, Android 14 Go.**

## Status

**Phase 1: read-only investigation (plan approved, waiting for the laptop session).** No code has run on the device,
and nothing has been flashed.

| Document | Purpose |
|---|---|
| [docs/01-feasibility-study-and-roadmap.md](docs/01-feasibility-study-and-roadmap.md) | Phases 1–8: research, feasibility, architecture, environment, System UI, performance, roadmap, first tasks |
| [docs/02-where-we-stand.md](docs/02-where-we-stand.md) | Short status briefing: conclusions, paths, limitations, expected problems |
| [docs/03-phase1-investigation-plan.md](docs/03-phase1-investigation-plan.md) | Phase 1 read-only investigation plan (sessions, commands, deliverables) |
| [docs/04-command-safety-register.md](docs/04-command-safety-register.md) | Every command the tools run, classified by effect |
| [docs/decisions.md](docs/decisions.md) | Technical decision log |
| [docs/project-log.md](docs/project-log.md) | Completed tasks, next tasks, open questions |

## Tools

| Tool | Purpose |
|---|---|
| `tools/windows/_zero_finish.bat` | Shared helper: warnings.txt and redacted share\ folder |
| `tools/windows/_zero_common.bat` | Shared helper: connection check, organised timestamped output, manifest, index |
| `tools/windows/zero_collect_baseline.bat` | Read-only device data collection (Windows, ADB) |
| `tools/windows/zero_audit_background.bat` | Read-only audit of background services and messenger kills |
| `tools/windows/zero_benchmark.bat` (+ `tools/device/zero_bench.sh`) | Launch-time and app-switch baseline benchmark (no setting changes) |
| `tools/perfetto/zero_sysui.pbtxt` | Perfetto trace config for System UI responsiveness analysis |

## Safety rule

No write to the device (unlock, flash, erase, partition write) happens without a written plan,
a verified way back and explicit approval from the project owner.
