@echo off
chcp 65001 >nul
powershell.exe -NoProfile -File "%~dp0Setup.ps1" -Cuda
if errorlevel 1 echo Setup did not complete. CPU setup can be used instead.
pause
