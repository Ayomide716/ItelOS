@echo off
REM ==========================================================================
REM  ZERO OS - shared helper. Called by the other scripts; do not run directly.
REM
REM  Safety: READ-ONLY on the phone. It checks the ADB connection, creates the
REM  output folder on the PC, and records the phone's state at session start.
REM
REM  Output layout (on the PC, never on the phone):
REM    zero_output\YYYY-MM-DD\HHMMSS_<type>_<label>\manifest.txt + results
REM    zero_output\index.csv   (one line per session, for comparing sessions)
REM
REM  Sets for the caller: OUT  (full path of this session's folder)
REM ==========================================================================
set "ZERO_TOOLS_VERSION=0.3"
set "ZTYPE=%~1"
set "ZLABEL=%~2"
if "%ZLABEL%"=="" set "ZLABEL=nolabel"
set "ZLABEL=%ZLABEL: =_%"
set "OUT="

where adb >nul 2>&1 || (echo [ERROR] adb not found in PATH. Install Android Platform-Tools first. & exit /b 1)
set "ZSTATE="
for /f "usebackq delims=" %%s in (`adb get-state 2^>nul`) do set "ZSTATE=%%s"
if not "%ZSTATE%"=="device" (echo [ERROR] No authorised device. Run "adb devices" and accept the prompt on the phone. & exit /b 1)

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd"`) do set "ZDAY=%%i"
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format HHmmss"`) do set "ZTIME=%%i"
set "ZROOT=%~dp0..\..\zero_output"
set "ZREL=%ZDAY%\%ZTIME%_%ZTYPE%_%ZLABEL%"
set "OUT=%ZROOT%\%ZREL%"
mkdir "%OUT%" 2>nul
if not exist "%OUT%\" (echo [ERROR] Could not create %OUT% & set "OUT=" & exit /b 1)

(
  echo ZERO OS diagnostic session
  echo type=%ZTYPE%
  echo label=%ZLABEL%
  echo pc_date=%ZDAY%
  echo pc_time=%ZTIME%
  echo tools_version=%ZERO_TOOLS_VERSION%
) > "%OUT%\manifest.txt"
adb shell "echo device_time=$(date '+%%Y-%%m-%%d %%H:%%M:%%S'); echo build=$(getprop ro.build.display.id); echo fingerprint=$(getprop ro.build.fingerprint); echo uptime_seconds=$(cut -d' ' -f1 /proc/uptime); dumpsys battery | grep -E 'level:|status:|temperature:|AC powered:|USB powered:'; dumpsys power | grep -E 'mWakefulness='" >> "%OUT%\manifest.txt" 2>&1

if not exist "%ZROOT%\index.csv" (echo date,time,type,label,tools_version,folder> "%ZROOT%\index.csv")
echo %ZDAY%,%ZTIME%,%ZTYPE%,%ZLABEL%,%ZERO_TOOLS_VERSION%,%ZREL%>> "%ZROOT%\index.csv"
exit /b 0
