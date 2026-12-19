@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\PC-FirstSetup.ps1" -Restore
set "SetupExitCode=%ERRORLEVEL%"
pause
exit /b %SetupExitCode%
