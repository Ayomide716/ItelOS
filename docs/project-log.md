# ZERO OS — Project Log

## Completed

| Date | Milestone | Item |
|---|---|---|
| 2026-11-28 | M0 | Repository set up; feasibility study & roadmap v0.1 (`docs/01-feasibility-study-and-roadmap.md`) |
| 2026-11-28 | M0 | Decision log started (`docs/decisions.md`) |
| 2026-11-28 | M1 | F-001: on-device screenshots analysed (`docs/findings/2026-11-28-on-device-screenshots.md`). Model A667L confirmed, build V1477, OEM unlocking toggle present, storage 32 % used, messaging apps seen killed, new hypothesis H8 (flash-backed memory extension) |
| 2026-11-28 | M1 | Assessment accepted by owner. Phase 1 plan written (`docs/03-phase1-investigation-plan.md`). Added `zero_audit_background.bat` and `zero_benchmark.bat` + `tools/device/zero_bench.sh` (not yet run on device). Decisions D-008/9/10 recorded |
| 2026-11-28 | M1 | Tools v0.3 after owner safeguards: shared helper with organised output + manifest + index; baseline `summary.txt` (RAM/swap/ZRAM/CPU/SystemUI/ANR); process-exit evidence (exit-info) for messengers; benchmark limited to system apps, `am kill` instead of force-stop, call/lock guards; command safety register (`docs/04`); D-011, D-012. Device-side commands syntax-checked; Windows scripts not yet run |
| 2026-11-28 | M1 | Tools v0.4 after owner corrections: fail-closed benchmark with check-only mode; system-package verification + protected apps; RESTART vs RESUME labelling; capability checks + warnings.txt; redacted share\ folders; output folder ACL; bugreport storage documented; D-013. Pre-check logic tested with simulated Android tools; Windows scripts not yet run |
| 2026-11-28 | M0 | Read-only collection script (`tools/windows/zero_collect_baseline.bat`) and Perfetto config (`tools/perfetto/zero_sysui.pbtxt`) written. **Not yet run on the device** |

## In progress / next (owner: you, unless noted)

| ID | Task | Milestone |
|---|---|---|
| T-01 | Install Platform-Tools, enable USB debugging, confirm `adb devices` | M1 |
| T-02 | Run collection script: idle after boot (Run A) | M1 |
| T-03 | Run collection script right after a System UI ANR (Run B) | M1/M2 |
| T-04 | ~~Screenshot Developer options → OEM unlocking row~~ ✅ toggle present, off | M4 prep |
| T-05 | ~~Record exact build number and model~~ ✅ A667L, A667L-SQ373FGIJ-UGo-OP-240829V1477 | M1 |
| T-08 | ~~Check memory extension~~ ✅ OFF (offers up to 4 GB+). H8 deprioritised | M2 |
| T-09 | Keep a freeze diary; take a bug report from Developer options right after the next System UI ANR | M2 |
| T-06 | Send Transsion a GPL kernel source request | M4 prep |
| T-10 | Phone-only: screenshot itel background/auto-start/battery settings for WhatsApp & Telegram (look only) | Phase 1 / P3 |
| T-11 | Overnight battery test (charge to 100 %, note % at night and morning) | Phase 1 / P4 |
| T-12 | Laptop Sessions 0–4 per `docs/03-phase1-investigation-plan.md` | Phase 1 |
| T-07 | (Claude) Analyse Run A/B data; fill the hardware table and baseline | M1/M2 |

## Open questions (unknowns)

| ID | Question | How we resolve it |
|---|---|---|
| Q-01 | ~~Exact variant~~ ✅ **A667L** (F-001) | — |
| Q-02 | T603 internal platform name (`ro.board.platform`) | getprop |
| Q-03 | Kernel version; is it GKI? Which KMI branch? | `uname -r` |
| Q-04 | Real CPU cluster layout | `/proc/cpuinfo`, cpufreq policies |
| Q-05 | Partition layout; Virtual A/B? | props + PAC XML |
| Q-06 | Is unlock possible at all? Toggle is offered (F-001); token requirement unknown | M4 fastboot investigation |
| Q-07 | Stock zram size/algorithm, swappiness, lmkd props, MGLRU, PSI | collection script |
| Q-08 | Root cause of System UI ANRs | Run B bugreport + Perfetto |
| Q-09 | Is a PAC matching build **V1477 (240829)** available from a trustworthy source? Only older V1390 seen so far | M4 |
| Q-10 | How is the +2 GB memory extension implemented (zram only, or flash-backed swap)? (H8) | `/proc/swaps`, zram `backing_dev` |
| Q-11 | Who killed WhatsApp/Telegram service processes: lmkd or an itelOS manager? | `am_kill`/`killinfo` events |

## Problems / risks register

See §2.5 in the feasibility study.
