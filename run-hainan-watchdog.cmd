@echo off
start "Hainan Course Watchdog" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hainan-course-watchdog-portable.ps1" -Visible %*
exit /b 0
