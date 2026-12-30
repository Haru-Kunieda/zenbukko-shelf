@echo off
chcp 65001 >nul
powershell.exe -NoProfile -File "%~dp0Setup.ps1"
if errorlevel 1 echo Setup did not complete. See the error above.
pause
