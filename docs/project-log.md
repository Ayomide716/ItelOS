# ZERO OS — Project Log

## Completed

| Date | Milestone | Item |
|---|---|---|
| 2026-11-28 | M0 | Repository set up; feasibility study & roadmap v0.1 (`docs/01-feasibility-study-and-roadmap.md`) |
| 2026-11-28 | M0 | Decision log started (`docs/decisions.md`) |
| 2026-11-28 | M0 | Read-only collection script (`tools/windows/zero_collect_baseline.bat`) and Perfetto config (`tools/perfetto/zero_sysui.pbtxt`) written. **Not yet run on the device** |

## In progress / next (owner: you, unless noted)

| ID | Task | Milestone |
|---|---|---|
| T-01 | Install Platform-Tools, enable USB debugging, confirm `adb devices` | M1 |
| T-02 | Run collection script: idle after boot (Run A) | M1 |
| T-03 | Run collection script right after a System UI ANR (Run B) | M1/M2 |
| T-04 | Screenshot Developer options → OEM unlocking row (look only) | M4 prep |
| T-05 | Record exact build number and box/sticker model (A667L vs A667LP) | M1 |
| T-06 | Send Transsion a GPL kernel source request | M4 prep |
| T-07 | (Claude) Analyse Run A/B data; fill the hardware table and baseline | M1/M2 |

## Open questions (unknowns)

| ID | Question | How we resolve it |
|---|---|---|
| Q-01 | Exact variant: A667L or A667LP? | getprop + sticker |
| Q-02 | T603 internal platform name (`ro.board.platform`) | getprop |
| Q-03 | Kernel version; is it GKI? Which KMI branch? | `uname -r` |
| Q-04 | Real CPU cluster layout | `/proc/cpuinfo`, cpufreq policies |
| Q-05 | Partition layout; Virtual A/B? | props + PAC XML |
| Q-06 | Is OEM unlocking offered? Is unlock possible at all? | Dev options screenshot; M4 investigation |
| Q-07 | Stock zram size/algorithm, swappiness, lmkd props, MGLRU, PSI | collection script |
| Q-08 | Root cause of System UI ANRs | Run B bugreport + Perfetto |
| Q-09 | Is a PAC matching your exact build available from a trustworthy source? | M4 |

## Problems / risks register

See §2.5 in the feasibility study.
