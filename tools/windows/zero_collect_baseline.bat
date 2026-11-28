@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 baseline collection                             v0.4
REM
REM  SAFETY: READ-ONLY on the phone. Only getprop, cat/ls of /proc and /sys,
REM  dumpsys (read variants), pm list, device_config list, logcat -d and
REM  bugreport. Never: settings changes, app stop/disable/removal, data or log
REM  clearing, statistics resets, reboot, root, fastboot, partitions, firmware.
REM
REM  BUGREPORT (optional; skip with "nobugreport"):
REM    * Android writes the zip on the phone first, in the Shell app's private
REM      folder (/bugreports, i.e. /data/user_de/0/com.android.shell/files/bugreports).
REM      Other apps cannot read it. It is the same place used when you tap
REM      "Take bug report" in Developer options. adb then copies it to the PC.
REM    * The phone copy stays until removed. The script only LISTS phone copies
REM      (bugreport_phone_copies.txt). It does not delete them; deleting is a
REM      separate, optional step you approve.
REM    * The PC copy goes in zero_output (restricted to your Windows account).
REM      It is NOT included in share\ and must never be uploaded publicly.
REM
REM  Usage:   zero_collect_baseline.bat <label> [nobugreport]
REM  Example: zero_collect_baseline.bat idle_after_boot
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_baseline_<label>\
REM           read summary.txt first; send the share\ folder
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=snapshot"
call "%~dp0_zero_common.bat" baseline "%LABEL%" || exit /b 1
if not defined OUT exit /b 1
echo Collecting into: %OUT%
echo.

echo [1/11] Capabilities (which kernel interfaces and services exist on this phone)
adb shell "echo '##### KERNEL INTERFACES (MISSING = not supported or not readable; related values are unavailable, not zero)'; for f in /proc/meminfo /proc/swaps /proc/pressure/memory /proc/pressure/io /proc/pressure/cpu /sys/block/zram0/disksize /sys/block/zram0/mm_stat /sys/block/zram0/backing_dev /sys/kernel/mm/lru_gen/enabled /proc/sys/vm/swappiness /dev/cpuset/top-app/cpus /sys/block/mmcblk0/queue/scheduler /dev/block/by-name; do if [ -r $f ]; then echo OK______$f; else echo MISSING_$f; fi; done; echo; echo '##### DUMPSYS SERVICES'; for s in meminfo activity procstats cpuinfo gfxinfo SurfaceFlinger dropbox batterystats deviceidle diskstats power battery telephony.registry trust window; do if dumpsys -l 2>/dev/null | grep -qw $s; then echo OK______$s; else echo MISSING_$s; fi; done" > "%OUT%\capabilities.txt" 2>&1
adb shell dumpsys -l > "%OUT%\dumpsys_services.txt" 2>&1

echo [2/11] Summary (RAM, swap, ZRAM, pressure, CPU load, System UI memory, ANRs, storage, battery)
adb shell "echo '##### PHYSICAL RAM / AVAILABLE MEMORY (/proc/meminfo, kB)'; grep -E '^(MemTotal|MemFree|MemAvailable|Buffers|Cached|SwapCached|Active|Inactive|AnonPages|Mapped|Shmem|SwapTotal|SwapFree)' /proc/meminfo; echo; echo '##### SWAP DEVICES (/proc/swaps)'; cat /proc/swaps 2>&1; echo; echo '##### ZRAM'; for f in disksize comp_algorithm mm_stat backing_dev; do if [ -r /sys/block/zram0/$f ]; then echo zram0/$f: $(cat /sys/block/zram0/$f); else echo zram0/$f: UNAVAILABLE; fi; done; echo '(mm_stat fields: orig_data compr_data mem_used mem_limit mem_used_max same_pages pages_compacted huge_pages)'; echo; echo '##### MEMORY / IO / CPU PRESSURE (PSI)'; for r in memory io cpu; do if [ -r /proc/pressure/$r ]; then echo -- $r; cat /proc/pressure/$r; else echo -- $r: UNAVAILABLE - kernel has no PSI for $r; fi; done; echo; echo '##### CPU LOAD'; echo loadavg: $(cat /proc/loadavg); top -b -n 1 -m 15 | head -n 25; echo; echo '##### SYSTEM UI MEMORY (dumpsys meminfo, kB)'; dumpsys meminfo com.android.systemui | grep -E 'Java Heap:|Native Heap:|Code:|Stack:|Graphics:|Private Other:|System:|TOTAL' || echo UNAVAILABLE - no meminfo for com.android.systemui; echo; echo '##### ANR / WATCHDOG HISTORY (dropbox entries)'; if dumpsys dropbox | grep -qE 'anr|watchdog'; then dumpsys dropbox | grep -E 'anr|watchdog' | tail -n 40; else echo none recorded, or dropbox unavailable; fi; echo; echo '##### SYSTEM UI PROCESS EXITS (reasons incl. ANR/crash)'; if dumpsys activity exit-info com.android.systemui | grep -qE 'reason='; then dumpsys activity exit-info com.android.systemui | grep -E 'timestamp=|reason=|description=' | head -n 60; else echo none recorded, or exit-info unavailable; fi; echo; echo '##### STORAGE'; df -h /data; echo; echo '##### BATTERY'; dumpsys battery | grep -E 'level:|status:|health:|temperature:|voltage:'" > "%OUT%\summary.txt" 2>&1

echo [3/11] Device identity and kernel
adb shell getprop > "%OUT%\getprop.txt" 2>&1
adb shell "uname -a; cat /proc/version; cat /proc/cmdline" > "%OUT%\kernel.txt" 2>&1
adb shell cat /proc/cpuinfo > "%OUT%\cpuinfo.txt" 2>&1
adb shell "for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $p; for f in related_cpus cpuinfo_min_freq cpuinfo_max_freq scaling_governor; do if [ -r $p/$f ]; then echo $f: $(cat $p/$f); else echo $f: UNAVAILABLE; fi; done; done" > "%OUT%\cpufreq.txt" 2>&1

echo [4/11] Memory detail
adb shell cat /proc/meminfo > "%OUT%\meminfo.txt" 2>&1
adb shell cat /proc/vmstat > "%OUT%\vmstat.txt" 2>&1
adb shell "echo === swaps; cat /proc/swaps 2>&1; for f in disksize comp_algorithm mm_stat io_stat bd_stat backing_dev max_comp_streams; do echo === zram0/$f; if [ -r /sys/block/zram0/$f ]; then cat /sys/block/zram0/$f; else echo UNAVAILABLE; fi; done; echo === swappiness; cat /proc/sys/vm/swappiness 2>&1; echo === lru_gen; if [ -r /sys/kernel/mm/lru_gen/enabled ]; then cat /sys/kernel/mm/lru_gen/enabled; else echo UNAVAILABLE - no MGLRU interface; fi" > "%OUT%\zram_swap.txt" 2>&1
adb shell "for r in memory io cpu; do echo === $r; if [ -r /proc/pressure/$r ]; then cat /proc/pressure/$r; else echo UNAVAILABLE; fi; done" > "%OUT%\psi.txt" 2>&1

echo [5/11] Storage, partitions, I/O settings
adb shell "df -h; echo; mount" > "%OUT%\storage.txt" 2>&1
adb shell "ls -l /dev/block/by-name/ 2>&1; ls -l /dev/block/platform/*/by-name/ 2>&1" > "%OUT%\partitions.txt" 2>&1
adb shell "for q in scheduler read_ahead_kb nr_requests; do echo === mmcblk0/$q; if [ -r /sys/block/mmcblk0/queue/$q ]; then cat /sys/block/mmcblk0/queue/$q; else echo UNAVAILABLE; fi; done" > "%OUT%\io_queue.txt" 2>&1
adb shell dumpsys diskstats > "%OUT%\diskstats.txt" 2>&1

echo [6/11] CPU scheduling groups
adb shell "for c in /dev/cpuset/*/; do echo $c; if [ -r ${c}cpus ]; then cat ${c}cpus; else echo UNAVAILABLE; fi; done" > "%OUT%\cpusets.txt" 2>&1

echo [7/11] Packages (lists only)
adb shell pm list packages -f -s -U > "%OUT%\packages_system.txt" 2>&1
adb shell pm list packages -f -3 -U > "%OUT%\packages_user.txt" 2>&1
adb shell pm list packages -d > "%OUT%\packages_disabled.txt" 2>&1

echo [8/11] Processes, per-process memory, CPU use
adb shell ps -A -o PID,PPID,USER,RSS,NAME > "%OUT%\ps.txt" 2>&1
adb shell top -b -n 1 -m 40 > "%OUT%\top.txt" 2>&1
adb shell dumpsys meminfo > "%OUT%\dumpsys_meminfo.txt" 2>&1
adb shell dumpsys meminfo com.android.systemui > "%OUT%\meminfo_systemui.txt" 2>&1
adb shell dumpsys activity lru > "%OUT%\activity_lru.txt" 2>&1
adb shell dumpsys activity settings > "%OUT%\activity_settings.txt" 2>&1
adb shell dumpsys procstats --hours 24 > "%OUT%\procstats_24h.txt" 2>&1
adb shell dumpsys cpuinfo > "%OUT%\cpuinfo_load.txt" 2>&1
adb shell "device_config list activity_manager; echo; device_config list lmkd_native" > "%OUT%\device_config.txt" 2>&1

echo [9/11] Graphics (cumulative counters, not reset)
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui.txt" 2>&1
adb shell dumpsys SurfaceFlinger > "%OUT%\surfaceflinger.txt" 2>&1

echo [10/11] Logs, ANR/crash history, process exits, battery
adb logcat -d -b all > "%OUT%\logcat_all.txt" 2>&1
adb logcat -d -b events > "%OUT%\logcat_events.txt" 2>&1
adb shell dumpsys dropbox > "%OUT%\dropbox_list.txt" 2>&1
adb shell dumpsys dropbox --print system_app_anr > "%OUT%\dropbox_system_app_anr.txt" 2>&1
adb shell dumpsys dropbox --print system_server_watchdog > "%OUT%\dropbox_watchdog.txt" 2>&1
adb shell dumpsys dropbox --print system_app_crash > "%OUT%\dropbox_system_app_crash.txt" 2>&1
adb shell dumpsys activity exit-info com.android.systemui > "%OUT%\exit_info_systemui.txt" 2>&1
adb shell dumpsys batterystats --charged > "%OUT%\batterystats_since_charge.txt" 2>&1
adb shell dumpsys deviceidle > "%OUT%\deviceidle.txt" 2>&1

if /i "%~2"=="nobugreport" goto :skip_bugreport
echo [11/11] Full bugreport - takes 2-5 minutes, keep the phone connected
adb bugreport "%OUT%\bugreport.zip"
adb shell "ls -l /bugreports/ 2>&1" > "%OUT%\bugreport_phone_copies.txt" 2>&1
echo        A copy also stays on the phone (Shell app private folder) - see bugreport_phone_copies.txt
goto :finish
:skip_bugreport
echo [11/11] Bugreport skipped

:finish
call "%~dp0_zero_finish.bat" "%OUT%" capabilities.txt summary.txt manifest.txt getprop.txt kernel.txt cpuinfo.txt cpufreq.txt meminfo.txt vmstat.txt zram_swap.txt psi.txt storage.txt partitions.txt io_queue.txt cpusets.txt packages_system.txt packages_disabled.txt top.txt dumpsys_meminfo.txt meminfo_systemui.txt activity_lru.txt activity_settings.txt procstats_24h.txt cpuinfo_load.txt device_config.txt gfxinfo_systemui.txt dropbox_list.txt dropbox_system_app_anr.txt dropbox_watchdog.txt exit_info_systemui.txt dumpsys_services.txt
echo.
echo Done.
echo   Read first:  %OUT%\summary.txt
echo   Warnings:    %OUT%\warnings.txt
echo   Send only:   %OUT%\share\   (redacted)
echo   Keep private: everything else, especially bugreport.zip, logcat and batterystats files.
endlocal
