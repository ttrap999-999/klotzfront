@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "Werkzeuge\Einrichten.ps1"
pause
