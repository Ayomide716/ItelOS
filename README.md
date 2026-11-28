# ZERO OS

**Maximum performance. Minimum overhead. Zero unnecessary bloat.**

A lightweight, AOSP-based Android operating system designed around low-memory devices.
First target: **itel A50 (A667L), Unisoc T603, 2 GB RAM, Android 14 Go.**

## Status

**Phase: M0 → M1 (feasibility complete, awaiting device data).** No code has run on the device,
and nothing has been flashed.

| Document | Purpose |
|---|---|
| [docs/01-feasibility-study-and-roadmap.md](docs/01-feasibility-study-and-roadmap.md) | Phases 1–8: research, feasibility, architecture, environment, System UI, performance, roadmap, first tasks |
| [docs/02-where-we-stand.md](docs/02-where-we-stand.md) | Short status briefing: conclusions, paths, limitations, expected problems |
| [docs/decisions.md](docs/decisions.md) | Technical decision log |
| [docs/project-log.md](docs/project-log.md) | Completed tasks, next tasks, open questions |

## Tools

| Tool | Purpose |
|---|---|
| `tools/windows/zero_collect_baseline.bat` | Read-only device data collection (Windows, ADB) |
| `tools/perfetto/zero_sysui.pbtxt` | Perfetto trace config for System UI responsiveness analysis |

## Safety rule

No write to the device (unlock, flash, erase, partition write) happens without a written plan,
a verified way back and explicit approval from the project owner.
