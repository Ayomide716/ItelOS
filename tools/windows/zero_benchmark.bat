@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 launch & app-switch benchmark wrapper           v0.3
REM
REM  CHANGES RUNTIME STATE (explain before running, safeguard 2):
REM    * Opens and closes SYSTEM apps only (Settings, Calculator, Contacts,
REM      Files, Camera), pressing HOME between launches. About 10-15 minutes.
REM    * Ends those apps' background processes with "am kill" before cold
REM      launches. Not force-stop: alarms, jobs and notifications are kept.
REM    * Copies one script file to /data/local/tmp (the ADB scratch folder)
REM      and deletes it afterwards. That is the only file written on the phone.
REM  NEVER: force-stop, clear data, change settings, or open WhatsApp,
REM  Telegram, dialer, SMS, clock/alarms, browser or other personal apps.
REM  The script stops on its own if a call is active or the phone locks.
REM
REM  Before running: unlock the phone, plug in the charger, put it down and
REM  don't touch it. Open camera app = the camera turns on (nothing is recorded).
REM
REM  Usage:   zero_benchmark.bat <label> [runs]
REM  Example: zero_benchmark.bat stock_1 5
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_bench_<label>\bench_result.txt
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=bench"
set "RUNS=%~2"
if "%RUNS%"=="" set "RUNS=5"

echo This benchmark opens and closes system apps on the phone for ~10-15 minutes.
echo It does not touch WhatsApp, Telegram, calls, messages or any settings.
choice /c YN /m "Phone unlocked, on charger, and you are ready to start"
if errorlevel 2 (echo Cancelled. & exit /b 0)

call "%~dp0_zero_common.bat" bench "%LABEL%" || exit /b 1
if not defined OUT exit /b 1

adb push "%~dp0..\device\zero_bench.sh" /data/local/tmp/zero_bench.sh >nul || (echo [ERROR] push failed & exit /b 1)
echo Running (%RUNS% runs per app). Do not touch the phone...
adb shell sh /data/local/tmp/zero_bench.sh %RUNS% > "%OUT%\bench_result.txt" 2>&1
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui_after.txt" 2>&1
adb shell rm -f /data/local/tmp/zero_bench.sh
findstr /b "ABORT" "%OUT%\bench_result.txt" && echo [WARN] The benchmark stopped early - see the line above.
echo Done: %OUT%\bench_result.txt
endlocal
