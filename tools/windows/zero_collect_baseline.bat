@echo off
REM ==========================================================================
REM  ZERO OS - read-only device data collection (Phase 8 / Milestone M1)
REM
REM  Runs ONLY read commands over ADB: getprop, dumpsys, /proc and /sys reads,
REM  package lists, logcat dump and a bugreport. It does NOT change any setting,
REM  install, uninstall, flash or reboot anything.
REM
REM  Usage:   zero_collect_baseline.bat <label>
REM  Example: zero_collect_baseline.bat idle_after_boot
REM           zero_collect_baseline.bat after_sysui_anr
REM
REM  Output:  .\zero_output\<timestamp>_<label>\
REM  PRIVACY: the output (especially bugreport.zip) contains personal data and
REM           your IMEI. Do not upload it publicly or commit it to git.
REM ==========================================================================
setlocal EnableExtensions

set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=snapshot"

where adb >nul 2>&1
if errorlevel 1 (
  echo [ERROR] adb not found in PATH. Install Android Platform-Tools first.
  exit /b 1
)

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "TS=%%i"
set "OUT=%~dp0zero_output\%TS%_%LABEL%"
mkdir "%OUT%" 2>nul

for /f "usebackq delims=" %%s in (`adb get-state 2^>nul`) do set "STATE=%%s"
if not "%STATE%"=="device" (
  echo [ERROR] No authorised device. Run "adb devices" and accept the prompt on the phone.
  exit /b 1
)

echo Collecting into: %OUT%
echo.

echo [1/9] Device identity and properties
adb shell getprop > "%OUT%\getprop.txt"
adb shell uname -a > "%OUT%\kernel.txt" 2>&1
adb shell cat /proc/version >> "%OUT%\kernel.txt" 2>&1
adb shell cat /proc/cmdline >> "%OUT%\kernel.txt" 2>&1
adb shell cat /proc/cpuinfo > "%OUT%\cpuinfo.txt" 2>&1
adb shell "for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $p; cat $p/related_cpus $p/cpuinfo_max_freq $p/scaling_governor; done" > "%OUT%\cpufreq.txt" 2>&1

echo [2/9] Memory, swap, zram, pressure
adb shell cat /proc/meminfo > "%OUT%\meminfo.txt" 2>&1
adb shell cat /proc/vmstat > "%OUT%\vmstat.txt" 2>&1
adb shell "echo === swaps; cat /proc/swaps; for f in disksize comp_algorithm mm_stat io_stat bd_stat backing_dev max_comp_streams; do echo === zram0/$f; cat /sys/block/zram0/$f; done; echo === swappiness; cat /proc/sys/vm/swappiness; echo === lru_gen; ls /sys/kernel/mm/lru_gen; cat /sys/kernel/mm/lru_gen/enabled" > "%OUT%\zram.txt" 2>&1
adb shell "for r in memory io cpu; do echo === $r; cat /proc/pressure/$r; done" > "%OUT%\psi.txt" 2>&1

echo [3/9] Storage and partitions
adb shell df -h > "%OUT%\storage.txt" 2>&1
adb shell mount >> "%OUT%\storage.txt" 2>&1
adb shell "ls -l /dev/block/by-name/ 2>&1; ls -l /dev/block/platform/*/by-name/ 2>&1" > "%OUT%\partitions.txt" 2>&1
adb shell "for q in scheduler read_ahead_kb nr_requests; do echo === mmcblk0/$q; cat /sys/block/mmcblk0/queue/$q; done" > "%OUT%\io_queue.txt" 2>&1
adb shell dumpsys diskstats > "%OUT%\dumpsys_diskstats.txt" 2>&1

echo [4/9] Scheduling groups (cpusets)
adb shell "for c in /dev/cpuset/*/; do echo $c; cat ${c}cpus; done" > "%OUT%\cpusets.txt" 2>&1

echo [5/9] Packages
adb shell pm list packages -f -s -U > "%OUT%\packages_system.txt" 2>&1
adb shell pm list packages -f -3 -U > "%OUT%\packages_user.txt" 2>&1
adb shell pm list packages -d > "%OUT%\packages_disabled.txt" 2>&1

echo [6/9] Processes and memory per process
adb shell ps -A -o PID,PPID,USER,RSS,NAME > "%OUT%\ps.txt" 2>&1
adb shell top -b -n 1 -m 40 > "%OUT%\top.txt" 2>&1
adb shell dumpsys meminfo > "%OUT%\dumpsys_meminfo.txt" 2>&1
adb shell dumpsys meminfo com.android.systemui > "%OUT%\meminfo_systemui.txt" 2>&1
adb shell dumpsys activity lru > "%OUT%\activity_lru.txt" 2>&1
adb shell dumpsys activity settings > "%OUT%\activity_settings.txt" 2>&1
adb shell dumpsys procstats --hours 24 > "%OUT%\procstats_24h.txt" 2>&1
adb shell dumpsys cpuinfo > "%OUT%\cpuinfo_load.txt" 2>&1
adb shell device_config list activity_manager > "%OUT%\device_config_am.txt" 2>&1
adb shell device_config list lmkd_native >> "%OUT%\device_config_am.txt" 2>&1

echo [7/9] Graphics
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui.txt" 2>&1
adb shell dumpsys SurfaceFlinger > "%OUT%\surfaceflinger.txt" 2>&1

echo [8/9] Logs, ANR history, battery
adb logcat -d -b all > "%OUT%\logcat_all.txt" 2>&1
adb logcat -d -b events > "%OUT%\logcat_events.txt" 2>&1
adb shell dumpsys dropbox > "%OUT%\dropbox_list.txt" 2>&1
adb shell dumpsys dropbox --print system_app_anr > "%OUT%\dropbox_system_app_anr.txt" 2>&1
adb shell dumpsys dropbox --print system_server_watchdog > "%OUT%\dropbox_watchdog.txt" 2>&1
adb shell dumpsys dropbox --print system_app_crash > "%OUT%\dropbox_system_app_crash.txt" 2>&1
adb shell dumpsys batterystats --charged > "%OUT%\batterystats.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1

echo [9/9] Full bugreport (takes 2-5 minutes, keep the phone connected)
adb bugreport "%OUT%\bugreport.zip"

echo.
echo Done. Output folder:
echo   %OUT%
echo Reminder: this folder contains personal data. Share only the files requested.
endlocal
