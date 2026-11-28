@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1: background services & messenger-kill investigation
REM
REM  READ-ONLY. Covers Phase 1 priorities P2 (itel services and their cost)
REM  and P3 (why WhatsApp/Telegram get killed). It only runs dumpsys, cmd ...
REM  get/list queries and a logcat dump. It changes no setting, permission,
REM  app or battery state.
REM
REM  Usage:   zero_audit_background.bat <label>
REM  Best:    run it after the phone has been in normal use for several hours,
REM           ideally right after you notice WhatsApp/Telegram messages arriving late.
REM  Output:  .\zero_output\<timestamp>_audit_<label>\   (contains personal data - do not publish)
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=snapshot"

where adb >nul 2>&1 || (echo [ERROR] adb not found in PATH. & exit /b 1)
for /f "usebackq delims=" %%s in (`adb get-state 2^>nul`) do set "STATE=%%s"
if not "%STATE%"=="device" (echo [ERROR] No authorised device. & exit /b 1)

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "TS=%%i"
set "OUT=%~dp0zero_output\%TS%_audit_%LABEL%"
mkdir "%OUT%" 2>nul
echo Collecting into: %OUT%

echo [1/6] Who is resident and what does it cost (memory over time)
adb shell dumpsys procstats --hours 24 > "%OUT%\procstats_24h.txt" 2>&1
adb shell dumpsys procstats --hours 3 > "%OUT%\procstats_3h.txt" 2>&1
adb shell dumpsys meminfo > "%OUT%\meminfo.txt" 2>&1
adb shell dumpsys activity services > "%OUT%\activity_services.txt" 2>&1
adb shell dumpsys activity processes > "%OUT%\activity_processes.txt" 2>&1
adb shell dumpsys activity lru > "%OUT%\activity_lru.txt" 2>&1

echo [2/6] CPU, wakeups, wakelocks, jobs, alarms, network per app
adb shell dumpsys cpuinfo > "%OUT%\cpuinfo.txt" 2>&1
adb shell dumpsys batterystats --charged > "%OUT%\batterystats_since_charge.txt" 2>&1
adb shell dumpsys power > "%OUT%\power_wakelocks.txt" 2>&1
adb shell dumpsys alarm > "%OUT%\alarms.txt" 2>&1
adb shell dumpsys jobscheduler > "%OUT%\jobscheduler.txt" 2>&1
adb shell dumpsys netstats detail > "%OUT%\netstats.txt" 2>&1

echo [3/6] Package inventory (to map processes to packages and partitions)
adb shell pm list packages -f -s -U > "%OUT%\packages_system.txt" 2>&1
adb shell pm list packages -f -3 -U > "%OUT%\packages_user.txt" 2>&1
adb shell pm list packages -d > "%OUT%\packages_disabled.txt" 2>&1
adb shell "pm list packages | grep -iE 'transsion|itel|tecno|infinix|hios|xos|palm|athena|phoenix|carlcare|boomplay|ahagames|scooper' " > "%OUT%\packages_oem_candidates.txt" 2>&1
adb shell dumpsys package preferred-activities > "%OUT%\preferred_activities.txt" 2>&1

echo [4/6] Messenger state: standby bucket, background permissions, battery exemptions
(for %%P in (com.whatsapp com.whatsapp.w4b org.telegram.messenger) do (
  echo ===== %%P
  adb shell am get-standby-bucket %%P
  adb shell cmd appops get %%P RUN_IN_BACKGROUND
  adb shell cmd appops get %%P RUN_ANY_IN_BACKGROUND
  adb shell cmd appops get %%P WAKE_LOCK
  adb shell "dumpsys package %%P | grep -iE 'versionName|firstInstallTime|enabled=|stopped='"
  adb shell "dumpsys activity processes %%P | grep -iE 'ProcessRecord|oom|curAdj|setAdj|procState'"
)) > "%OUT%\messenger_state.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1
adb shell dumpsys usagestats > "%OUT%\usagestats.txt" 2>&1

echo [5/6] Kill evidence: lmkd kills, ActivityManager kills, force-stops (and who asked)
adb logcat -d -b events > "%OUT%\events.txt" 2>&1
adb logcat -d -b main,system,crash > "%OUT%\logcat_main_system.txt" 2>&1
adb shell "logcat -d -b events | grep -E 'am_kill|am_proc_died|am_proc_start|killinfo|am_anr|am_low_memory' " > "%OUT%\events_kills_starts.txt" 2>&1
adb shell "logcat -d -b main,system | grep -iE 'force.?stop|forceStopPackage|lowmemorykiller|lmkd|Killing |kill.*(whatsapp|telegram)' " > "%OUT%\logcat_kill_lines.txt" 2>&1

echo [6/6] Memory pressure at this moment
adb shell "cat /proc/meminfo; echo; for r in memory io cpu; do echo === psi $r; cat /proc/pressure/$r; done; echo; cat /proc/swaps" > "%OUT%\pressure_now.txt" 2>&1

echo.
echo Done: %OUT%
echo This folder contains personal data (app list, usage). Share only what is requested.
endlocal
