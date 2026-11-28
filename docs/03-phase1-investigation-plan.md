# ZERO OS — Phase 1: Read-Only Investigation

**Goal:** understand exactly what is wrong with the stock phone, measure it, and build the safety net.
Nothing is modified. At the end of Phase 1 we have the evidence for ZERO OS Lite (Phase 2) and the
unlock decision (later gate).

**Rules for Phase 1** (decision D-008):
- Only read commands. No setting, app, permission, partition or bootloader change.
- Anything that *reboots* the phone or puts it in a special mode (fastboot, download mode) is
  listed separately and explained, and only happens after you say "go" for that step.
- Raw outputs stay on your laptop, organised as `zero_output\YYYY-MM-DD\HHMMSS_<type>_<label>\` with a
  `manifest.txt` (phone state at the start) and a running `zero_output\index.csv`. You send me the specific files I ask for.
- The exact commands each tool may run are listed in `docs/04-command-safety-register.md`.
- No firmware restoration or calibration-partition operation until the firmware and recovery procedure are verified (D-011).

**Long-term vision unchanged:** Phase 1 and ZERO OS Lite are the first steps toward the full
custom ZERO OS for the A667L (D-001). Everything we measure here becomes the baseline that ZERO OS
has to beat.

---

## Your 8 priorities → how Phase 1 answers them

| # | Priority | Method | Tool | Session |
|---|---|---|---|---|
| P1 | Causes of System UI ANRs / freezing | ANR bug reports + Perfetto trace during a freeze + kernel/memory/IO stats | Phone bug report, `zero_collect_baseline.bat`, `zero_sysui.pbtxt` | 1 & 3 |
| P2 | Unnecessary itel services and their cost | Memory over 24 h (procstats), CPU, wakelocks, alarms, jobs, network per app | `zero_audit_background.bat` | 2 |
| P3 | Why WhatsApp/Telegram get killed | Kill events (lmkd vs ActivityManager vs itel force-stop), standby bucket, background permissions, battery exemptions | `zero_audit_background.bat` + phone settings check | 2 |
| P4 | Baseline RAM, CPU, battery, storage | Idle snapshot, launch times, app-switch survival, overnight battery drain, storage I/O settings | `zero_collect_baseline.bat`, `zero_benchmark.bat`, battery procedure | 1, 2, overnight |
| P5 | Reversible ZERO OS Lite improvements | Designed *from* P1–P4 evidence. Each change written up with risk + undo, then your approval | Phase 2 document | after Phase 1 |
| P6 | Locate & verify exact V1477 firmware | Search sources. Check the package's internal build fingerprint against your phone's | WSL2 analysis | 4 |
| P7 | Recovery & backup procedure | Research and write the full procedure. Dry-run the parts that only read | Document + download-mode connection test (approval) | 4 |
| P8 | Bootloader unlock investigation (no unlock) | Read boot/AVB properties. Optional fastboot *read-only* queries | `getprop`, `fastboot getvar` (approval) | 4 |

---

## Session 0 — Laptop setup (≈20 min, once)

1. Install **Android SDK Platform-Tools** to `C:\platform-tools` and add it to PATH (feasibility doc §4.2).
2. Get this repo onto the laptop: GitHub → `ayomide716/itelos` → branch `ccr-6860be62-nxpbfw` → *Code → Download ZIP*, then extract. (Or `git clone` if you have Git.)
3. Phone: USB debugging on (Developer options). Connect, accept the prompt, run `adb devices` → must say `device`.

## Session 1 — Idle baseline (≈30 min, mostly waiting)

1. Restart the phone. Unlock it, wait **3 minutes** without touching it.
2. `tools\windows\zero_collect_baseline.bat idle_after_boot`
3. Send me: `summary.txt`, `manifest.txt`, `getprop.txt`, `kernel.txt`, `cpuinfo.txt`, `cpufreq.txt`, `meminfo.txt`, `zram_swap.txt`,
   `psi.txt`, `storage.txt`, `io_queue.txt`, `cpusets.txt`, `ps.txt`, `dumpsys_meminfo.txt`,
   `activity_settings.txt`, `device_config.txt`, `exit_info_systemui.txt`, `packages_system.txt`.
   (Keep the bug report from this run on the laptop. Or skip it: `zero_collect_baseline.bat idle_after_boot nobugreport`.)

**This answers:** real chip/platform name, kernel version & GKI status, CPU layout, how much RAM
Android really gets, zram size/algorithm, swap type (confirms the memory extension is really off),
lmkd and ART settings, whether PSI/MGLRU/freezer exist, the partition list, and every installed system package.

## Session 2 — Normal-use audit + benchmark (≈45 min)

Do this on a day you have used the phone normally for several hours.

1. `tools\windows\zero_audit_background.bat after_normal_use`
   → services, memory over 24 h, CPU, wakelocks, alarms, network per app, messenger kill evidence.
2. Unlock the phone and plug in the charger. Then:
   `tools\windows\zero_benchmark.bat stock_1 5`
   → cold/warm launch times, app-switch survival (how many apps had to reload), memory pressure.
   **What it does to the phone:** opens and closes **system apps only** (Settings, Calculator, Contacts,
   Files, Camera) for ~10–15 min and ends their background processes with `am kill` (not force-stop).
   It never opens WhatsApp, Telegram, calls, SMS, clock or browser, and changes no settings.
   It stops on its own if a call comes in or the phone locks. Full detail: `docs/04-command-safety-register.md`.
3. Run the benchmark **two more times** on different days (`stock_2`, `stock_3`) so we get a reliable median.

## Session 3 — Freeze capture (whenever a freeze happens)

- **Without laptop:** Developer options → *Take bug report* → *Interactive* right after the dialog.
  Write down what you were doing.
- **With laptop connected:** run `zero_collect_baseline.bat after_sysui_anr` immediately (includes a full bug report).
- **If you can reproduce it** (e.g. it often happens when opening the shade after using WhatsApp),
  record a 30-second Perfetto trace while reproducing (feasibility doc §5.2, `tools/perfetto/zero_sysui.pbtxt`).
  This is the strongest evidence we can get on a locked phone.

Aim: **at least 2 freeze captures** before we draw conclusions on P1.

## Overnight — Battery baseline (no tools needed)

1. Charge to 100 %, unplug at night, note battery % and time. Normal state (Wi-Fi/data as you usually have them).
2. In the morning note battery % and time, then (laptop) run `zero_audit_background.bat overnight`.
   It reads battery stats *since the last full charge* without resetting anything.

## Session 4 — Firmware, recovery & bootloader (read-only research, some steps need your OK)

**4a. Firmware (P6) — no phone needed**
- I search for packages matching `A667L-SQ373FGIJ-UGo-OP-240829V1477` and report sources.
- You download only the one we agree on, into its own folder.
- In WSL2 we unpack it and **verify**: the build fingerprint/version inside the system image matches
  your phone's `ro.build.fingerprint` and `ro.build.display.id` from Session 1; the partition list
  matches; the package contains the device-unique partitions only as *templates* (we will never write them).
- Result: "verified match", "close match (same variant, different build)" or "no trustworthy match".

**4b. Recovery procedure (P7) — written now, executed in steps**
The document will cover, for each failure (boot loop, lost IMEI/signal, dead touch, won't power on):
what you see, the exact recovery path, and which backup it needs. The *backup* itself (reading
the phone's calibration partitions through the Unisoc download tool) is a separate step:
- **Risk:** reading is harmless, but the same tool can also write. A wrong click in the tool could
  overwrite something. I will give a click-by-click guide that only uses read functions, and ask for
  your approval first.

**4c. Bootloader (P8) — no unlock**
- Read-only properties from Session 1: `ro.oem_unlock_supported`, `ro.boot.flash.locked`,
  `ro.boot.verifiedbootstate`, `ro.boot.vbmeta.device_state`, `sys.oem_unlock_allowed`.
- **Optional, needs your OK:** reboot into fastboot (`adb reboot bootloader`) and run *query-only*
  commands: `fastboot getvar all` and `fastboot oem get_identifier_token` (only prints a token, changes nothing),
  then `fastboot reboot`.
  - **Risk:** low. The phone reboots twice. Some itel bootloaders show a warning screen. If fastboot
    mode isn't reachable this way, we stop. We do **not** run `flashing unlock`, `oem unlock` or any
    flash/erase command.
  - **What it tells us:** whether fastboot works on this phone, the unlock method it expects, and
    whether a signed token is required. That's the main input for the unlock decision.
- I also check whether the T603 is supported by the known Unisoc BootROM tools (research only).

---

## Phase 1 deliverables (what you get from me)

1. **Device fact sheet:** all hardware/kernel/partition unknowns resolved.
2. **Baseline report:** idle RAM, process count, launch times, app-switch survival, battery drain,
   SystemUI jank, freeze frequency.
3. **Freeze root-cause report:** evidence-based, mapped to hypotheses H1–H8.
4. **itel services report:** every OEM package with what it does, its RAM/CPU/battery/network cost,
   and a recommendation: keep / safe to remove / needs testing.
5. **Messenger-kill report:** who kills them (memory killer, Android, or itel's manager) and why.
6. **Firmware verification result** and the **recovery & backup procedure**.
7. **Bootloader assessment:** what the unlock would require, risks, recommendation.
8. **ZERO OS Lite proposal:** each change with purpose, expected effect, risk, how to undo, waiting for your approval.

## Guardrails for ZERO OS Lite (decided now, D-009)

- No aggressive process killing. No lowering of the cached-app limit "to free RAM".
- No "RAM booster" or task-killer apps.
- Never remove anything needed for calls, SMS, mobile data, notifications, Settings, the keyboard,
  Play services/Play Store (if used), or the system updater, until it has been tested and an undo is ready.
- Messaging apps get *more* protection, not less.
- Every removal uses the reversible method (uninstall for the current user only, restorable with
  `cmd package install-existing <package>`), never deleting from the system partition (impossible without unlock anyway).
- One change group at a time, measured against the baseline before the next.

## While you're away from the laptop (phone-only, read-only)

1. Keep the freeze diary and take bug reports after freezes (Session 3).
2. **Look** (don't change) in itel's settings for anything that limits background apps. Note its name and the setting for WhatsApp and Telegram:
   - Settings → Apps → WhatsApp → *Battery* (Unrestricted / Optimised / Restricted)
   - Any itel "App launch", "Auto-start", "Background management", "Power management", "Phone Master" or "Battery lab" section
   - Screenshot what you find.
3. Do the overnight battery test once.
