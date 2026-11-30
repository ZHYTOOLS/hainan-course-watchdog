@echo off
start "Hainan Course Watchdog Hidden" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hainan-course-watchdog-portable.ps1" %*
exit /b 0
