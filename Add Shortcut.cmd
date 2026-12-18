@echo off
rem Double-click to add a Control Room shortcut to your Desktop and Start menu.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\Install-Shortcut.ps1"
echo.
echo Done. You can close this window.
pause
