@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 background services and messenger-exit audit   v0.4
REM
REM  SAFETY: READ-ONLY on the phone. Only dumpsys (read variants),
REM  "cmd appops get", "am get-standby-bucket", pm list/path, cat of /proc and
REM  logcat -d. Never changes settings, permissions, battery optimisation, app
REM  state or statistics. Never opens, stops or kills any app.
REM
REM  Evidence for WhatsApp/Telegram, in order of strength:
REM    1. ApplicationExitInfo (dumpsys activity exit-info): Android's stored
REM       record of why each process ended (low memory, force-stop by whom,
REM       crash, ANR, freezer, ...). Kept across reboots.
REM    2. Event log: am_kill (ActivityManager kill + reason), killinfo (lmkd),
REM       am_proc_died / am_proc_start.
REM    3. "Force stopping ... from pid N" lines: who requested a stop.
REM  An app merely absent from memory is NOT treated as killed by itel.
REM  Where a source is unavailable, warnings.txt says so.
REM
REM  Usage:   zero_audit_background.bat <label>
REM  Best:    after several hours of normal use, or right after late messages.
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_audit_<label>\   send only share\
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
adb shell "pm list packages | grep -iE 'transsion|itel|tecno|infinix|hios|xos|palm|athena|phoenix|carlcare|boomplay|ahagames|scooper|uxdetector|batterylab' || echo NONE_MATCHED" > "%OUT%\packages_oem_candidates.txt" 2>&1

echo [4/6] Messenger state (standby bucket, background permissions - read only)
(for %%P in (com.whatsapp com.whatsapp.w4b org.telegram.messenger) do (
  echo ===== %%P
  adb shell "if pm path %%P >/dev/null 2>&1; then echo installed; am get-standby-bucket %%P; cmd appops get %%P RUN_IN_BACKGROUND; cmd appops get %%P RUN_ANY_IN_BACKGROUND; cmd appops get %%P WAKE_LOCK; dumpsys package %%P | grep -E 'versionName|stopped=|enabled='; dumpsys activity processes %%P | grep -E 'ProcessRecord|curAdj|setAdj|procState' || echo no running process now - this alone does NOT mean it was killed; else echo not installed; fi"
)) > "%OUT%\messenger_state.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1
adb shell dumpsys usagestats > "%OUT%\usagestats.txt" 2>&1

echo [5/6] Process-exit evidence (why processes ended, and who asked)
(for %%P in (com.whatsapp com.whatsapp.w4b org.telegram.messenger com.android.systemui) do (
  echo ===== %%P
  adb shell "if pm path %%P >/dev/null 2>&1; then dumpsys activity exit-info %%P; else echo not installed; fi"
)) > "%OUT%\exit_info_messengers_systemui.txt" 2>&1
adb shell dumpsys activity exit-info > "%OUT%\exit_info_all.txt" 2>&1
adb logcat -d -b events > "%OUT%\events.txt" 2>&1
adb logcat -d -b main,system,crash > "%OUT%\logcat_main_system.txt" 2>&1
adb shell "logcat -d -b events | grep -E 'am_kill|am_proc_died|am_proc_start|killinfo|am_anr|am_low_memory|am_freeze|am_unfreeze' || echo NO_MATCHING_EVENTS - the event log may have rotated" > "%OUT%\kill_events.txt" 2>&1
adb shell "logcat -d -b main,system | grep -iE 'Force stopping|forceStopPackage|lowmemorykiller|lmkd|Killing |appDiedLocked' || echo NO_MATCHING_LINES - the log may have rotated" > "%OUT%\stop_kill_lines.txt" 2>&1

echo [6/6] Memory pressure at this moment
adb shell "cat /proc/meminfo; echo; for r in memory io cpu; do echo === psi $r; if [ -r /proc/pressure/$r ]; then cat /proc/pressure/$r; else echo UNAVAILABLE; fi; done; echo; cat /proc/swaps 2>&1" > "%OUT%\pressure_now.txt" 2>&1

call "%~dp0_zero_finish.bat" "%OUT%" manifest.txt procstats_24h.txt procstats_3h.txt meminfo.txt activity_services.txt activity_processes.txt activity_lru.txt ps.txt cpuinfo.txt power.txt alarms.txt jobscheduler.txt packages_system.txt packages_disabled.txt packages_oem_candidates.txt messenger_state.txt deviceidle.txt exit_info_messengers_systemui.txt exit_info_all.txt kill_events.txt stop_kill_lines.txt pressure_now.txt
echo.
echo Done: %OUT%
echo   Warnings:     %OUT%\warnings.txt
echo   Send only:    %OUT%\share\   (redacted; contains package names, no messages/accounts)
echo   Keep private: batterystats, netstats, usagestats, events and logcat files.
endlocal
