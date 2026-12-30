@echo off
chcp 65001 >nul
cd /d "%~dp0backend"
set "ZENBUKKO_SESSION_PATH=%~dp0data\session.json"
set "OUTPUT_DIR=%~dp0data\downloads"
if exist "%~dp0tools\node\node.exe" (set "NODE=%~dp0tools\node\node.exe") else (set "NODE=node.exe")
"%NODE%" dist/index.js auth
if errorlevel 1 echo Login failed. Please try again.
pause
