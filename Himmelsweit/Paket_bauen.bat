@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "Werkzeuge\Paket_bauen.ps1"
pause
