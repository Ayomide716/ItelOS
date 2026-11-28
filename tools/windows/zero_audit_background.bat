@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 background services and messenger-exit audit   v0.3
REM
REM  SAFETY: READ-ONLY. Only dumpsys, "cmd appops get", "am get-standby-bucket",
REM  pm list, cat of /proc and logcat -d. It does NOT change settings,
REM  permissions, battery optimisation, app state or statistics. It does not
REM  open, stop or kill any app.
REM
REM  Evidence used for WhatsApp/Telegram (safeguard 3):
REM    * ApplicationExitInfo ("dumpsys activity exit-info"): Android's own
REM      record of WHY each process ended (low memory, force-stop and by whom,
REM      crash, ANR, freezer, ...), kept across reboots.
REM    * Event log: am_kill (ActivityManager kill + reason), killinfo (lmkd),
REM      am_proc_died / am_proc_start.
REM    * "Force stopping ... from pid N" log lines: identify WHO requested a stop.
REM  A messenger merely absent from memory is NOT treated as killed by itel.
REM
REM  Usage:   zero_audit_background.bat <label>
REM  Best:    after several hours of normal use, or right after messages arrived late.
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_audit_<label>\   (personal data - do not publish)
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=snapshot"
call "%~dp0_zero_common.bat" audit "%LABEL%" || exit /b 1
if not defined OUT exit /b 1
echo Collecting into: %OUT%

echo [1/6] Resident processes and memory cost over time
adb shell dumpsys procstats --hours 24 > "%OUT%\procstats_24h.txt" 2>&1
adb shell dumpsys procstats --hours 3 > "%OUT%\procstats_3h.txt" 2>&1
adb shell dumpsys meminfo > "%OUT%\meminfo.txt" 2>&1
adb shell dumpsys activity services > "%OUT%\activity_services.txt" 2>&1
adb shell dumpsys activity processes > "%OUT%\activity_processes.txt" 2>&1
adb shell dumpsys activity lru > "%OUT%\activity_lru.txt" 2>&1
adb shell ps -A -o PID,PPID,USER,RSS,NAME > "%OUT%\ps.txt" 2>&1

echo [2/6] CPU, wakelocks, alarms, jobs, network per app
adb shell dumpsys cpuinfo > "%OUT%\cpuinfo.txt" 2>&1
adb shell dumpsys batterystats --charged > "%OUT%\batterystats_since_charge.txt" 2>&1
adb shell dumpsys power > "%OUT%\power.txt" 2>&1
adb shell dumpsys alarm > "%OUT%\alarms.txt" 2>&1
adb shell dumpsys jobscheduler > "%OUT%\jobscheduler.txt" 2>&1
adb shell dumpsys netstats detail > "%OUT%\netstats.txt" 2>&1

echo [3/6] Package inventory (lists only)
adb shell pm list packages -f -s -U > "%OUT%\packages_system.txt" 2>&1
adb shell pm list packages -f -3 -U > "%OUT%\packages_user.txt" 2>&1
adb shell pm list packages -d > "%OUT%\packages_disabled.txt" 2>&1
adb shell "pm list packages | grep -iE 'transsion|itel|tecno|infinix|hios|xos|palm|athena|phoenix|carlcare|boomplay|ahagames|scooper|uxdetector|batterylab'" > "%OUT%\packages_oem_candidates.txt" 2>&1

echo [4/6] Messenger state (standby bucket, background permissions - read only)
(for %%P in (com.whatsapp com.whatsapp.w4b org.telegram.messenger) do (
  echo ===== %%P
  adb shell "pm path %%P >/dev/null 2>&1 && echo installed || echo not-installed"
  adb shell am get-standby-bucket %%P
  adb shell cmd appops get %%P RUN_IN_BACKGROUND
  adb shell cmd appops get %%P RUN_ANY_IN_BACKGROUND
  adb shell cmd appops get %%P WAKE_LOCK
  adb shell "dumpsys package %%P | grep -E 'versionName|stopped=|enabled='"
  adb shell "dumpsys activity processes %%P | grep -E 'ProcessRecord|curAdj|setAdj|procState'"
)) > "%OUT%\messenger_state.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1
adb shell dumpsys usagestats > "%OUT%\usagestats.txt" 2>&1

echo [5/6] Process-exit evidence (why processes ended, and who asked)
(for %%P in (com.whatsapp com.whatsapp.w4b org.telegram.messenger com.android.systemui) do (
  echo ===== %%P
  adb shell dumpsys activity exit-info %%P
)) > "%OUT%\exit_info_messengers_systemui.txt" 2>&1
adb shell dumpsys activity exit-info > "%OUT%\exit_info_all.txt" 2>&1
adb logcat -d -b events > "%OUT%\events.txt" 2>&1
adb logcat -d -b main,system,crash > "%OUT%\logcat_main_system.txt" 2>&1
adb shell "logcat -d -b events | grep -E 'am_kill|am_proc_died|am_proc_start|killinfo|am_anr|am_low_memory|am_freeze|am_unfreeze'" > "%OUT%\events_kills_starts.txt" 2>&1
adb shell "logcat -d -b main,system | grep -iE 'Force stopping|forceStopPackage|lowmemorykiller|lmkd|Killing |appDiedLocked'" > "%OUT%\logcat_stop_kill_lines.txt" 2>&1

echo [6/6] Memory pressure at this moment
adb shell "cat /proc/meminfo; echo; for r in memory io cpu; do echo === psi $r; cat /proc/pressure/$r; done; echo; cat /proc/swaps" > "%OUT%\pressure_now.txt" 2>&1

echo.
echo Done: %OUT%
echo This folder contains personal data (app list, usage). Share only what is requested.
endlocal
