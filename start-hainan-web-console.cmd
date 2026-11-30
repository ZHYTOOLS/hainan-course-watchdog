@echo off
start "Hainan Web Console" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hainan-web-console.ps1" -OpenBrowser
exit /b 0
