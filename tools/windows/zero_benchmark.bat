@echo off
REM ==========================================================================
REM  ZERO OS - Phase 1 baseline benchmark wrapper (P4)
REM
REM  Changes no settings. It copies one script to the phone's scratch folder
REM  (/data/local/tmp) and runs it. The script launches and closes test apps
REM  (Settings, WhatsApp, Telegram, Camera, ...), so:
REM    * plug in the charger, keep the screen on, don't touch the phone (~20-30 min)
REM    * save any half-written WhatsApp/Telegram messages first (cold-start runs
REM      force-close the apps, like swiping them away)
REM
REM  Usage:   zero_benchmark.bat <label> [runs]
REM  Example: zero_benchmark.bat stock_baseline_1 5
REM ==========================================================================
setlocal EnableExtensions
set "LABEL=%~1"
if "%LABEL%"=="" set "LABEL=bench"
set "RUNS=%~2"
if "%RUNS%"=="" set "RUNS=5"

where adb >nul 2>&1 || (echo [ERROR] adb not found in PATH. & exit /b 1)
for /f "usebackq delims=" %%s in (`adb get-state 2^>nul`) do set "STATE=%%s"
if not "%STATE%"=="device" (echo [ERROR] No authorised device. & exit /b 1)

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "TS=%%i"
set "OUT=%~dp0zero_output\%TS%_bench_%LABEL%"
mkdir "%OUT%" 2>nul

adb push "%~dp0..\device\zero_bench.sh" /data/local/tmp/zero_bench.sh >nul || (echo [ERROR] push failed & exit /b 1)
echo Running benchmark (%RUNS% runs per app). Do not touch the phone...
adb shell sh /data/local/tmp/zero_bench.sh %RUNS% > "%OUT%\bench_result.txt" 2>&1
adb shell dumpsys gfxinfo com.android.systemui > "%OUT%\gfxinfo_systemui.txt" 2>&1
adb shell rm /data/local/tmp/zero_bench.sh
echo Done: %OUT%\bench_result.txt
endlocal
