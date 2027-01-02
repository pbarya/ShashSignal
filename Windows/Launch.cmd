@echo off
powershell.exe -NoProfile -STA -File "%~dp0ShashSignal.ps1"
if errorlevel 1 pause
