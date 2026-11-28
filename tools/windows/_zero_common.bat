@echo off
REM ==========================================================================
REM  ZERO OS - shared helper (called by the other scripts; not run directly) v0.4
REM
REM  Phone: READ-ONLY. Checks the ADB connection and records the phone's state.
REM  PC:    creates the output folder. The first time, it restricts the
REM         zero_output folder so only your Windows account (and SYSTEM) can
REM         open it (icacls), and writes README_PRIVATE.txt.
REM
REM  Layout:  zero_output\YYYY-MM-DD\HHMMSS_<type>_<label>\
REM             manifest.txt    phone state at session start
REM             warnings.txt    unavailable interfaces/commands (written at the end)
REM             share\          redacted copies of the files to send for analysis
REM           zero_output\index.csv   one line per session
REM  Sets for the caller: OUT
REM ==========================================================================
set "ZERO_TOOLS_VERSION=0.4"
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
if exist "%ZROOT%\" goto :zroot_ready
mkdir "%ZROOT%" || (echo [ERROR] Could not create %ZROOT% & exit /b 1)
icacls "%ZROOT%" /inheritance:r /grant:r "%USERDOMAIN%\%USERNAME%:(OI)(CI)F" /grant:r "*S-1-5-18:(OI)(CI)F" >nul 2>&1 || echo [WARN] Could not restrict folder permissions on %ZROOT%
> "%ZROOT%\README_PRIVATE.txt" echo ZERO OS diagnostic output. Contains personal data: installed apps, logs, usage, device identifiers.
>> "%ZROOT%\README_PRIVATE.txt" echo Only the share subfolders are redacted for sending. Never upload the rest publicly or commit it to git.
>> "%ZROOT%\README_PRIVATE.txt" echo Recommended: keep this on a BitLocker-encrypted drive. Delete sessions you no longer need.
:zroot_ready

set "ZREL=%ZDAY%\%ZTIME%_%ZTYPE%_%ZLABEL%"
set "OUT=%ZROOT%\%ZREL%"
mkdir "%OUT%\share" 2>nul
if not exist "%OUT%\share\" (echo [ERROR] Could not create %OUT% & set "OUT=" & exit /b 1)

> "%OUT%\manifest.txt" echo ZERO OS diagnostic session
>> "%OUT%\manifest.txt" echo type=%ZTYPE%
>> "%OUT%\manifest.txt" echo label=%ZLABEL%
>> "%OUT%\manifest.txt" echo pc_date=%ZDAY%
>> "%OUT%\manifest.txt" echo pc_time=%ZTIME%
>> "%OUT%\manifest.txt" echo tools_version=%ZERO_TOOLS_VERSION%
adb shell "echo device_time=$(date '+%%Y-%%m-%%d %%H:%%M:%%S'); echo build=$(getprop ro.build.display.id); echo fingerprint=$(getprop ro.build.fingerprint); echo uptime_seconds=$(cut -d' ' -f1 /proc/uptime); dumpsys battery | grep -E 'level:|status:|temperature:|AC powered:|USB powered:'; dumpsys power | grep -E 'mWakefulness='" >> "%OUT%\manifest.txt" 2>&1

if not exist "%ZROOT%\index.csv" (echo date,time,type,label,tools_version,folder> "%ZROOT%\index.csv")
echo %ZDAY%,%ZTIME%,%ZTYPE%,%ZLABEL%,%ZERO_TOOLS_VERSION%,%ZREL%>> "%ZROOT%\index.csv"
exit /b 0
