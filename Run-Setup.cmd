@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Setup-Menu.ps1"
set "SetupExitCode=%ERRORLEVEL%"
if not "%SetupExitCode%"=="0" pause
exit /b %SetupExitCode%
