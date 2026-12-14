@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0RageType.ps1" -Action Start -Cpu
if errorlevel 1 pause
