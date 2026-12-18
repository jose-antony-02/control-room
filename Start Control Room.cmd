@echo off
rem Double-click to start Control Room. A small compass icon appears by the clock.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app\Tray.ps1"
