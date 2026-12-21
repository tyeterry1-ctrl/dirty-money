@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0vise.ps1" %*
echo.
pause
