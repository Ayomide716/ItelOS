@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 baseline collection            tools version 0.3
REM
REM  SAFETY: READ-ONLY. Every command below only reads (getprop, cat of
REM  /proc and /sys, dumpsys, pm list, cmd ... list, logcat -d, bugreport).
REM  It does NOT: change settings, disable/remove/stop apps, clear data or
REM  logs, reset statistics, reboot, root or touch firmware.
REM  Side effects: the phone briefly works harder while bugreport runs
REM  (2-5 min); bugreport also keeps a copy of the zip in the phone's
REM  bugreport folder, as when you take one from Developer options.
REM
REM  Usage:   zero_collect_baseline.bat <label> [nobugreport]
REM  Example: zero_collect_baseline.bat idle_after_boot
REM           zero_collect_baseline.bat after_sysui_anr
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_baseline_<label>\  (summary.txt first)
REM  PRIVACY: output contains personal data and the IMEI. Do not publish it.
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=snapshot"
call "%~dp0_zero_common.bat" baseline "%LABEL%" || exit /b 1
if not defined OUT exit /b 1
echo Collecting into: %OUT%
echo.

echo [1/10] Summary (RAM, swap, ZRAM, CPU load, System UI memory, ANRs, storage, battery)
adb shell "echo '##### PHYSICAL RAM / AVAILABLE MEMORY (/proc/meminfo, kB)'; grep -E '^(MemTotal|MemFree|MemAvailable|Buffers|Cached|SwapCached|Active|Inactive|AnonPages|Mapped|Shmem|SwapTotal|SwapFree)' /proc/meminfo; echo; echo '##### SWAP DEVICES (/proc/swaps)'; cat /proc/swaps; echo; echo '##### ZRAM'; for f in disksize comp_algorithm mm_stat backing_dev; do echo zram0/$f: $(cat /sys/block/zram0/$f 2>&1); done; echo '(mm_stat fields: orig_data compr_data mem_used mem_limit mem_used_max same_pages pages_compacted huge_pages)'; echo; echo '##### MEMORY / IO / CPU PRESSURE (PSI)'; for r in memory io cpu; do echo -- $r; cat /proc/pressure/$r 2>&1; done; echo; echo '##### CPU LOAD'; echo loadavg: $(cat /proc/loadavg); top -b -n 1 -m 15 | head -n 25; echo; echo '##### SYSTEM UI MEMORY'; dumpsys meminfo com.android.systemui | grep -E 'Java Heap:|Native Heap:|Code:|Stack:|Graphics:|Private Other:|System:|TOTAL'; echo; echo '##### ANR HISTORY (dropbox entries)'; dumpsys dropbox | grep -E 'anr|watchdog' | tail -n 40; echo; echo '##### SYSTEM UI EXITS (incl. ANR/crash reasons)'; dumpsys activity exit-info com.android.systemui | grep -E 'timestamp=|reason=|description=' | head -n 60; echo; echo '##### STORAGE'; df -h /data; echo; echo '##### BATTERY'; dumpsys battery | grep -E 'level:|status:|health:|temperature:|voltage:'" > "%OUT%\summary.txt" 2>&1

echo [2/10] Device identity and kernel
adb shell getprop > "%OUT%\getprop.txt" 2>&1
adb shell "uname -a; cat /proc/version; cat /proc/cmdline" > "%OUT%\kernel.txt" 2>&1
adb shell cat /proc/cpuinfo > "%OUT%\cpuinfo.txt" 2>&1
adb shell "for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $p; cat $p/related_cpus $p/cpuinfo_min_freq $p/cpuinfo_max_freq $p/scaling_governor; done" > "%OUT%\cpufreq.txt" 2>&1

echo [3/10] Memory detail
adb shell cat /proc/meminfo > "%OUT%\meminfo.txt" 2>&1
adb shell cat /proc/vmstat > "%OUT%\vmstat.txt" 2>&1
adb shell "echo === swaps; cat /proc/swaps; for f in disksize comp_algorithm mm_stat io_stat bd_stat backing_dev max_comp_streams; do echo === zram0/$f; cat /sys/block/zram0/$f; done; echo === swappiness; cat /proc/sys/vm/swappiness; echo === lru_gen; cat /sys/kernel/mm/lru_gen/enabled" > "%OUT%\zram_swap.txt" 2>&1
adb shell "for r in memory io cpu; do echo === $r; cat /proc/pressure/$r; done" > "%OUT%\psi.txt" 2>&1

echo [4/10] Storage, partitions, I/O settings
adb shell "df -h; echo; mount" > "%OUT%\storage.txt" 2>&1
adb shell "ls -l /dev/block/by-name/ 2>&1; ls -l /dev/block/platform/*/by-name/ 2>&1" > "%OUT%\partitions.txt" 2>&1
adb shell "for q in scheduler read_ahead_kb nr_requests; do echo === mmcblk0/$q; cat /sys/block/mmcblk0/queue/$q; done" > "%OUT%\io_queue.txt" 2>&1
adb shell dumpsys diskstats > "%OUT%\diskstats.txt" 2>&1

echo [5/10] CPU scheduling groups
adb shell "for c in /dev/cpuset/*/; do echo $c; cat ${c}cpus; done" > "%OUT%\cpusets.txt" 2>&1

echo [6/10] Packages (lists only)
adb shell pm list packages -f -s -U > "%OUT%\packages_system.txt" 2>&1
adb shell pm list packages -f -3 -U > "%OUT%\packages_user.txt" 2>&1
adb shell pm list packages -d > "%OUT%\packages_disabled.txt" 2>&1

echo [7/10] Processes, per-process memory, CPU use
adb shell ps -A -o PID,PPID,USER,RSS,NAME > "%OUT%\ps.txt" 2>&1
adb shell top -b -n 1 -m 40 > "%OUT%\top.txt" 2>&1
adb shell dumpsys meminfo > "%OUT%\dumpsys_meminfo.txt" 2>&1
adb shell dumpsys meminfo com.android.systemui > "%OUT%\meminfo_systemui.txt" 2>&1
adb shell dumpsys activity lru > "%OUT%\activity_lru.txt" 2>&1
adb shell dumpsys activity settings > "%OUT%\activity_settings.txt" 2>&1
adb shell dumpsys procstats --hours 24 > "%OUT%\procstats_24h.txt" 2>&1
adb shell dumpsys cpuinfo > "%OUT%\cpuinfo_load.txt" 2>&1
adb shell "device_config list activity_manager; echo; device_config list lmkd_native" > "%OUT%\device_config.txt" 2>&1

echo [8/10] Graphics (cumulative counters, not reset)
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui.txt" 2>&1
adb shell dumpsys SurfaceFlinger > "%OUT%\surfaceflinger.txt" 2>&1

echo [9/10] Logs, ANR/crash history, process exits, battery
adb logcat -d -b all > "%OUT%\logcat_all.txt" 2>&1
adb logcat -d -b events > "%OUT%\logcat_events.txt" 2>&1
adb shell dumpsys dropbox > "%OUT%\dropbox_list.txt" 2>&1
adb shell dumpsys dropbox --print system_app_anr > "%OUT%\dropbox_system_app_anr.txt" 2>&1
adb shell dumpsys dropbox --print system_server_watchdog > "%OUT%\dropbox_watchdog.txt" 2>&1
adb shell dumpsys dropbox --print system_app_crash > "%OUT%\dropbox_system_app_crash.txt" 2>&1
adb shell dumpsys activity exit-info com.android.systemui > "%OUT%\exit_info_systemui.txt" 2>&1
adb shell dumpsys batterystats --charged > "%OUT%\batterystats_since_charge.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1

if /i "%~2"=="nobugreport" (
  echo [10/10] Bugreport skipped
) else (
  echo [10/10] Full bugreport - takes 2-5 minutes, keep the phone connected
  adb bugreport "%OUT%\bugreport.zip"
)

echo.
echo Done. Start with: %OUT%\summary.txt
echo Reminder: this folder contains personal data. Share only the files requested.
endlocal
