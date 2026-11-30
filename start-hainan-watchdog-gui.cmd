@echo off
start "Hainan Course Watchdog GUI" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hainan-watchdog-gui.ps1"
exit /b 0
