# ZERO OS — Command Safety Register (Phase 1 tools, v0.3)

Every command the Phase 1 tools run on the phone, with its effect. Owner safeguards (2026-11-28):
no settings changes, app disabling, package removal, data clearing, rooting or firmware changes.
Anything that reboots, force-stops or changes runtime state is identified and explained first.

## Classes

| Class | Meaning | Allowed in Phase 1? |
|---|---|---|
| **R — Read** | Only reads information | Yes |
| **RT — Runtime** | Changes temporary runtime state (opens/closes an app, ends a background process, presses a key). Nothing is saved; a reboot returns everything to normal | Only in `zero_benchmark.bat`, explained, after the Y/N prompt |
| **TMP — Scratch write** | Writes a temporary file in the ADB scratch folder `/data/local/tmp`, deleted afterwards | Only the benchmark script file |
| **RB — Reboot / special mode** | Reboots, fastboot, download mode | **Not in any script.** Separate step, separate approval |
| **W — Persistent write** | Settings, packages, data, partitions, firmware | **Never in Phase 1** |

## Commands used

| Command | Class | Effect / notes | Used by |
|---|---|---|---|
| `adb get-state`, `adb devices` | R | Checks connection | all |
| `getprop` | R | Reads system properties | baseline, common |
| `cat /proc/...`, `cat /sys/...`, `ls`, `df`, `mount`, `uname`, `ps`, `top -b -n 1` | R | Reads kernel/memory/CPU/storage information | baseline, audit, bench |
| `dumpsys <service>` (meminfo, activity, procstats, cpuinfo, gfxinfo, SurfaceFlinger, dropbox, batterystats `--charged`, power, alarm, jobscheduler, netstats, deviceidle, usagestats, diskstats, battery, package, window, telephony.registry) | R | Reads service state. **We never use** the variants that modify: `batterystats --reset`, `gfxinfo ... reset`, `SurfaceFlinger --latency-clear`, `procstats --clear` | baseline, audit, bench, common |
| `dumpsys activity exit-info [pkg]` | R | Android's stored record of why processes ended | baseline, audit |
| `pm list packages ...`, `pm path` | R | Lists packages | baseline, audit, bench |
| `device_config list ...` | R | Lists runtime config. **Never** `device_config put` | baseline |
| `cmd appops get ...` | R | Reads app permissions/ops. **Never** `set` | audit |
| `am get-standby-bucket` | R | Reads the app standby bucket. **Never** `set-standby-bucket` | audit |
| `cmd package resolve-activity` | R | Looks up which app handles an intent | bench |
| `logcat -d ...` | R | Dumps existing logs. **Never** `logcat -c` (clear) | baseline, audit, bench |
| `adb bugreport <file>` | R | Full diagnostic report. Phone works harder for 2–5 min. Keeps a copy in its bugreport folder, as the on-phone option does | baseline |
| `am start -W -n <system app>` | RT | Opens a **system** test app | bench |
| `input keyevent KEYCODE_HOME` / `KEYCODE_WAKEUP` | RT | Presses Home / wakes the screen | bench |
| `am kill <system app>` | RT | Ends a *background* process of a system test app, exactly as Android's memory killer would. **Not** force-stop: the app is not put in the stopped state, alarms/jobs/notifications are kept | bench |
| `adb push zero_bench.sh /data/local/tmp/`, `rm -f /data/local/tmp/zero_bench.sh` | TMP | Copies the benchmark script to the scratch folder, deletes it afterwards | bench |

## Deliberately not used anywhere

`am force-stop`, `am start -S`, `pm clear`, `pm disable*`, `pm uninstall`, `pm hide`, `cmd package install-existing`,
`settings put`, `device_config put`, `setprop`, `cmd appops set`, `am set-standby-bucket`, `dumpsys deviceidle whitelist +/-`,
`logcat -c`, `batterystats --reset`, `reboot`, `adb reboot *`, `fastboot *`, `svc *`, `wm *`, `su`.

## Benchmark data-safety design (safeguard 4)

- Test apps are **system apps only**, chosen by intent category: Settings, Calculator, Contacts, Files, Camera.
- A deny list stops the benchmark from touching anything matching
  `whatsapp|telegram|dialer|telecom|incall|messag|mms|sms|clock|alarm|browser|chrome|mail|bank|wallet|pay`,
  even if an intent resolves to it (e.g. if Contacts is provided by the dialer app).
- Opening Contacts/Files/Camera only displays them. Nothing is created, edited or recorded.
- Stops immediately if a call is active, or if the phone is locked/off.
- **Consequence:** messenger behaviour is measured *passively* (exit-info, event log) by the audit script, not by launching them.

## Separate approvals (not scripted)

| Step | Class | When |
|---|---|---|
| Perfetto trace (`perfetto -c ... -o /data/misc/perfetto-traces/...`) | RT + TMP | Session 3. Turns tracing on for 30 s and writes a trace file in the trace folder |
| `adb reboot bootloader`, `fastboot getvar all`, `fastboot oem get_identifier_token`, `fastboot reboot` | RB (query only) | Session 4c, after explanation and approval |
| Download-mode connection / calibration partition read | RB + tool that can write | **Not before** the exact firmware and the recovery procedure are verified (D-011) |
