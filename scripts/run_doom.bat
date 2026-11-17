@echo off
rem Program the KC705 and start DOOM in one step (JTAG via xsdb).
rem Usage: scripts\run_doom.bat [-noprogram] [path\to\doom.elf] [path\to\bitstream.bit]
rem Defaults: release\doom_kc705.elf and results\release\kc705_doom.bit (else release\kc705_doom.bit)
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
set "TEMP=%ROOT%\results\tmp\windows_temp"
set "TMP=%ROOT%\results\tmp\windows_temp"
if not exist "%TEMP%" mkdir "%TEMP%"
call "%XILINX_ROOT%\Vitis\2024.1\settings64.bat"
if errorlevel 1 exit /b %ERRORLEVEL%
pushd "%ROOT%"
"%XILINX_ROOT%\Vitis\2024.1\bin\xsdb.bat" scripts\run_doom.tcl %*
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
