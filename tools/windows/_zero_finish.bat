@echo off
REM ==========================================================================
REM  ZERO OS - session finishing helper (called by the other scripts)    v0.4
REM  PC-only; never contacts the phone.
REM
REM  1. warnings.txt: lists empty output files and lines that show an
REM     unavailable kernel interface or dumpsys service ("No such file",
REM     "Permission denied", "Can't find service", ...). Values in those places
REM     are MISSING, not zero. Log dumps are excluded from the scan because
REM     ordinary app log lines contain the same words.
REM  2. share\: redacted copies of the named files. Serial numbers, IMEI/MEID,
REM     ICCID, phone numbers, MAC addresses and e-mail addresses are replaced
REM     with <redacted>. Send only the share folder.
REM
REM  Usage: call _zero_finish.bat "<session folder>" file1.txt file2.txt ...
REM ==========================================================================
setlocal EnableExtensions
set "FOUT=%~1"
set "W=%FOUT%\warnings.txt"
> "%W%" echo ZERO OS output check. Each entry is an UNAVAILABLE interface/command:
>> "%W%" echo the related value is missing, not zero. Some (e.g. /dev/block/by-name) are expected on a locked phone.
>> "%W%" echo.
for %%F in ("%FOUT%\*.txt") do call :scan "%%~fF"

shift
:share_loop
if "%~1"=="" goto :share_done
if exist "%FOUT%\%~1" (
  set "ZIN=%FOUT%\%~1"
  set "ZOUTF=%FOUT%\share\%~1"
  powershell -NoProfile -Command "$c = Get-Content -LiteralPath $env:ZIN; $c = $c -replace '(?i)(\[[^\]]*(serial|imei|meid|iccid|icc_id|msisdn|subscriber|line1|phone_number|phonenumber|macaddr|mac_addr|wifimac|btmac|bt\.addr|wifi\.addr|bluetooth\.address)[^\]]*\]:\s*\[)[^\]]*(\])','$1<redacted>$3'; $c = $c -replace '(?i)\b(androidboot\.serialno|androidboot\.cpuid|serialno|serial|imei\d?|meid|iccid|macaddr|wifimac|btmac)=\S+','$1=<redacted>'; $c = $c -replace '[\w.+-]+@[\w-]+\.[\w.-]+','<email>'; Set-Content -LiteralPath $env:ZOUTF -Value $c"
)
shift
goto :share_loop
:share_done
if exist "%W%" copy /y "%W%" "%FOUT%\share\warnings.txt" >nul
endlocal
exit /b 0

:scan
set "ZN=%~nx1"
echo %ZN%| findstr /i /b "logcat events dropbox warnings manifest bugreport" >nul && exit /b 0
if %~z1==0 (>> "%W%" echo EMPTY   %ZN%  - command produced no output & exit /b 0)
findstr /i /c:"No such file" /c:"Permission denied" /c:"Can't find service" /c:"not found" /c:"Unknown command" /c:"Unknown option" /c:"inaccessible" /c:"UNAVAILABLE" /c:"MISSING" "%~1" >nul || exit /b 0
>> "%W%" echo ---- %ZN%
findstr /i /n /c:"No such file" /c:"Permission denied" /c:"Can't find service" /c:"not found" /c:"Unknown command" /c:"Unknown option" /c:"inaccessible" /c:"UNAVAILABLE" /c:"MISSING" "%~1" >> "%W%"
exit /b 0
