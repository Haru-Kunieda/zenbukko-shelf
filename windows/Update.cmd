@echo off
chcp 65001 >nul
powershell.exe -NoProfile -File "%~dp0Update.ps1"
if errorlevel 1 (
 echo Update did not complete. See the error above.
 pause
)
exit
