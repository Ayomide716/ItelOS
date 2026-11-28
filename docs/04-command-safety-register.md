# ZERO OS — Command Safety Register (Phase 1 tools, v0.4)

Every command the Phase 1 tools run, with its effect. Owner safeguards (2026-11-28): no settings
changes, app disabling, package removal, data clearing, rooting or firmware/partition changes. Anything
that reboots, force-stops or changes runtime state is identified and explained before execution.
Standing decisions D-006, D-008, D-009, D-011, D-012 and D-013 apply.

## Classes

| Class | Meaning | Allowed in Phase 1? |
|---|---|---|
| **R** Read | Only reads information from the phone | Yes |
| **RT** Runtime | Temporary runtime change: opens/closes an app, ends a background process, presses Home. Nothing is saved; a reboot returns everything to normal | Only in `zero_benchmark.bat`, after a passing pre-check and your Y/N confirmation |
| **TMP** Scratch file | Temporary file in `/data/local/tmp`, deleted afterwards | Only the benchmark script file |
| **PC** PC-side | Changes on the Windows PC only (output folders, folder permissions, redacted copies) | Yes |
| **RB** Reboot / special mode | Reboot, fastboot, download mode | **No script does this.** Separate step and separate approval (Session 4c) |
| **W** Persistent phone write | Settings, packages, app data, partitions, firmware, bootloader | **Never in Phase 1** |

## Commands used

| Command | Class | Effect / notes | Script |
|---|---|---|---|
| `adb get-state` | R | Connection check | common |
| `getprop` | R | System properties | common, baseline, bench |
| `cat`/`ls`/`[ -r ]` on `/proc`, `/sys`, `/dev/cpuset`, `/dev/block/by-name`; `df`, `mount`, `uname`, `ps`, `top -b -n 1`, `pidof` | R | Kernel, memory, CPU, storage information. Missing interfaces are labelled `MISSING`/`UNAVAILABLE` | baseline, audit, bench |
| `dumpsys -l` | R | Lists available services (capability check) | baseline |
| `dumpsys <service>` (meminfo, activity [lru, settings, processes, services, activities, exit-info], procstats `--hours N`, cpuinfo, gfxinfo, SurfaceFlinger, dropbox [`--print`], batterystats `--charged`, power, alarm, jobscheduler, netstats detail, deviceidle, usagestats, diskstats, battery, package, window, trust, telephony.registry) | R | Read-only dumps. **Never used:** `batterystats --reset`, `gfxinfo ... reset`, `SurfaceFlinger --latency-clear`, `procstats --clear`, `deviceidle whitelist +/-` | baseline, audit, bench |
| `pm list packages ...`, `pm path` | R | Package lists / installed check | baseline, audit, bench |
| `device_config list` | R | Runtime config. **Never** `put`/`delete` | baseline |
| `cmd appops get` | R | App ops. **Never** `set` | audit |
| `am get-standby-bucket` | R | Standby bucket. **Never** `set-standby-bucket` | audit |
| `cmd package resolve-activity --brief` | R | Finds which app handles an intent | bench |
| `logcat -d ...` | R | Dumps existing logs. **Never** `logcat -c` | baseline, audit, bench |
| `adb bugreport <file>` | R | Full diagnostic report. Phone works harder for 2–5 min. **Storage:** written first on the phone in the Shell app's private folder (`/bugreports` → `/data/user_de/0/com.android.shell/files/bugreports`), unreadable by other apps (same as the Developer-options bug report), then copied to the PC. The phone copy stays until removed. The script lists it (`bugreport_phone_copies.txt`) but does not delete it | baseline (skip with `nobugreport`) |
| `am start -W -n <component>` | RT | Opens a **verified system** test app | bench |
| `input keyevent KEYCODE_HOME` | RT | Presses Home | bench |
| `am kill <package>` | RT | Ends a *background* process of a test app, as Android's memory killer would. Not force-stop: the app is not marked stopped, and alarms/jobs/notifications are kept | bench |
| `adb push zero_bench.sh /data/local/tmp/`, `rm -f /data/local/tmp/zero_bench.sh` | TMP | Benchmark script copied, then deleted (also on abort/cancel) | bench |
| `mkdir`, `icacls` on `zero_output` (first run), file writes in `zero_output` | PC | Output folder restricted to your Windows account + SYSTEM; README_PRIVATE.txt | common |
| `powershell Get-Content/-replace/Set-Content` | PC | Writes redacted copies into `share\` | finish |
| `findstr` | PC | Scans outputs for unavailable interfaces → `warnings.txt` | finish |

## Deliberately not used anywhere

`am force-stop`, `am start -S`, `am kill-all`, `pm clear`, `pm disable*`, `pm enable`, `pm uninstall`, `pm hide`, `pm grant/revoke`,
`cmd package install-existing`, `settings put/delete`, `device_config put`, `setprop`, `cmd appops set`, `am set-standby-bucket`,
`dumpsys deviceidle whitelist`, `logcat -c`, `batterystats --reset`, `input keyevent KEYCODE_WAKEUP/POWER`, `svc *`, `wm *`, `cmd lock_settings`,
`reboot`, `adb reboot *`, `adb root`, `adb remount`, `adb sideload`, `fastboot *`, `dd`, `su`, any SPD/Unisoc download tool.

## Benchmark fail-closed rules (D-013)

Before the run (pre-check) **and before every single launch**, all three must be positively confirmed:

| Check | Source | Pass only if | Otherwise |
|---|---|---|---|
| Screen awake | `dumpsys power` | `mWakefulness=Awake` is read | ABORT (the benchmark never wakes the screen itself) |
| Unlocked | `dumpsys window` + `dumpsys activity activities` (keyguard fields), `dumpsys trust` | at least one `…KeyguardShowing=false` is found **and** no source reports `…KeyguardShowing=true` or `deviceLocked=1` | ABORT, including when no field can be read |
| No SIM call | `dumpsys telephony.registry` | at least one `mCallState` is readable **and** every one is `0` (both SIMs) | ABORT |

**Known limit:** internet calls (WhatsApp/Telegram/Meet) don't appear in these sources. The benchmark
never touches those apps, so it can't end such a call, but don't start it during one.

**itelOS compatibility:** these fields are standard Android 14 fields. itelOS could rename or hide them,
so `zero_benchmark.bat check` runs only the detection and prints the raw evidence. If itelOS reports them
differently, the result is FAIL (nothing runs). We then adapt the detection after looking at the evidence.

## Test-app eligibility (all must pass)

1. Resolved from a system intent: Settings (launcher entry), `APP_CALCULATOR`, `APP_CONTACTS`, `APP_FILES`, `STILL_IMAGE_CAMERA`.
2. Exactly one handler (a chooser/resolver result is rejected).
3. Listed by `pm list packages -s` (installed as a **system** package). Not just "not on the deny list".
4. Not protected: current home/launcher app, `android`, `com.android.systemui`, `com.android.phone`, `com.android.shell`.
5. Not matching the deny list `whatsapp|telegram|dialer|telecom|incall|messag|mms|sms|clock|alarm|browser|chrome|mail|bank|wallet|pay`.

## Launch types (honest labelling)

| Label | Meaning |
|---|---|
| `RESTART … pre=process_ended` | Process confirmed gone after `am kill` (`pidof`), then launched. **Not a true cold start**: code/resources are usually still in the RAM file cache |
| `RESTART … pre=restart_failed_process_alive` | `am kill` did not end the process (e.g. it had a foreground service). Treat as a warm/hot result |
| `RESTART … pre=unverified` | `pidof` unavailable. Rely on Android's `state=` field |
| `RESUME` | Process alive. Android reports WARM/HOT |
| `state=` | Android's own LaunchState (COLD/WARM/HOT), printed as reported |
| True cold start | Needs an empty file cache (reboot or root). Not measured by this script. Will be measured separately as "first launch after boot" with your approval |

## Output protection

- `zero_output\` lives next to the repo, is excluded by `.gitignore`, and is restricted to your Windows account (+SYSTEM) on first creation.
- Each session has `share\` containing **redacted** copies of only the files needed for analysis. Serial numbers, IMEI/MEID,
  ICCID, phone numbers, MAC addresses and e-mail addresses are replaced with `<redacted>`. Send only `share\`.
- Never in `share\`: `bugreport.zip`, full logcat/event logs, batterystats, netstats, usagestats, user-app list.
- Recommended: BitLocker on the laptop drive. Delete old sessions you no longer need.

## Unavailable interfaces and commands

- Each kernel file is checked before reading. A missing one prints `UNAVAILABLE`/`MISSING_…`, never an empty or zero value.
- `capabilities.txt` lists which interfaces and dumpsys services exist.
- `warnings.txt` (also in `share\`) lists empty outputs and lines showing missing services, missing files or permission denials.
  Some are expected on a locked phone (e.g. `/dev/block/by-name` permission denied).

## Separate approvals (not scripted)

| Step | Class | Condition |
|---|---|---|
| Perfetto trace | RT + TMP | Session 3, explained first |
| Deleting the phone's bugreport copies (`/bugreports`) | W (deletes diagnostic files only) | Optional, only if you ask |
| `adb reboot bootloader`, `fastboot getvar all`, `fastboot oem get_identifier_token`, `fastboot reboot` | RB (query only) | Session 4c, explained, your approval |
| Download mode, calibration-partition read, any firmware restoration | RB + tool that can write | **Not before** exact V1477 firmware and the recovery procedure are verified (D-011) |
| Unlock, flash, root, package removal, settings changes | W | Never without a written proposal and your explicit approval (D-008) |
