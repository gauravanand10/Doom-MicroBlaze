@echo off
rem Interactive serial console + keyboard for DOOM (115200 8N1).
rem Usage: scripts\open_uart.bat COM3
setlocal
set "PORT=%~1"
if "%PORT%"=="" set "PORT=COM3"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0open_uart.ps1" -Port "%PORT%"
