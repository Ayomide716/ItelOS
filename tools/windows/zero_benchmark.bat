@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 launch & app-switch benchmark wrapper           v0.4
REM
REM  CHANGES RUNTIME STATE - read this before running:
REM    * Opens and closes eligible SYSTEM apps (Settings, Calculator, Contacts,
REM      Files, Camera - each verified as a system package), pressing HOME
REM      between launches. About 10-15 minutes.
REM    * Ends those apps' background processes with "am kill" before RESTART
REM      launches. Not force-stop: alarms, jobs and notifications are kept.
REM      RESTART launches are not true cold starts (file cache may be warm).
REM    * Copies zero_bench.sh to /data/local/tmp (ADB scratch folder) and
REM      deletes it afterwards. That is the only file written on the phone.
REM  FAIL-CLOSED: a pre-check must confirm screen awake + unlocked + no SIM call
REM  + eligible test apps, and the same checks run before every launch.
REM  Anything unconfirmed = ABORT. The benchmark never wakes or unlocks the phone.
REM  NEVER: force-stop, clear data, change settings, touch personal apps.
REM  Internet calls (WhatsApp/Telegram) can't be detected: don't run during one.
REM
REM  Usage:   zero_benchmark.bat check            pre-check only, opens nothing
REM           zero_benchmark.bat <label> [runs]   pre-check, confirm, then run
REM  Output:  zero_output\YYYY-MM-DD\HHMMSS_bench_<label>\   send only share\
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=bench"
set "RUNS=%~2"
if "%RUNS%"=="" set "RUNS=5"
set "CHECKONLY=0"
if /i "%LABEL%"=="check" set "CHECKONLY=1"

call "%~dp0_zero_common.bat" bench "%LABEL%" || exit /b 1
if not defined OUT exit /b 1

adb push "%~dp0..\device\zero_bench.sh" /data/local/tmp/zero_bench.sh >nul || (echo [ERROR] push failed & exit /b 1)
echo Pre-check (opens nothing)...
adb shell sh /data/local/tmp/zero_bench.sh --check > "%OUT%\precheck.txt" 2>&1
type "%OUT%\precheck.txt"
findstr /b /c:"PRECHECK: PASS" "%OUT%\precheck.txt" >nul
if errorlevel 1 (
  echo.
  echo [STOP] Pre-check did not pass. Nothing was opened. Send me share\precheck.txt.
  goto :cleanup
)
if "%CHECKONLY%"=="1" (echo Check-only mode: finished without running the benchmark. & goto :cleanup)

echo.
echo The benchmark will now open and close the system apps listed above for ~10-15 minutes.
echo It will not touch WhatsApp, Telegram, calls, messages or any settings.
choice /c YN /m "Phone unlocked, screen on, on charger, no call in progress - start now"
if errorlevel 2 (echo Cancelled. Nothing was opened. & goto :cleanup)

echo Running (%RUNS% runs per app). Do not touch the phone...
adb shell sh /data/local/tmp/zero_bench.sh %RUNS% > "%OUT%\bench_result.txt" 2>&1
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui_after.txt" 2>&1
findstr /b "ABORT" "%OUT%\bench_result.txt" && echo [WARN] The benchmark stopped early (fail-closed) - see the line above.

:cleanup
adb shell rm -f /data/local/tmp/zero_bench.sh
call "%~dp0_zero_finish.bat" "%OUT%" manifest.txt precheck.txt bench_result.txt gfxinfo_systemui_after.txt
echo Output: %OUT%   (send only share\)
endlocal
