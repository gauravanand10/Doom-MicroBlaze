@echo off
rem Export block design, routed checkpoint and reports of a built project to vivado\.
rem Usage: scripts\export_vivado.bat [path\to\kc705_doom.xpr] [archive]
rem   default project: hw\vivado_proj\kc705_doom\kc705_doom.xpr
rem   "archive" also writes results\kc705_doom_project.xpr.zip (for a GitHub Release)
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
set "TEMP=%ROOT%\results\tmp\windows_temp"
set "TMP=%ROOT%\results\tmp\windows_temp"
if not exist "%TEMP%" mkdir "%TEMP%"
if not exist "%ROOT%\results\logs" mkdir "%ROOT%\results\logs"
call "%XILINX_ROOT%\Vivado\2024.1\settings64.bat"
if errorlevel 1 exit /b %ERRORLEVEL%
pushd "%ROOT%"
"%XILINX_ROOT%\Vivado\2024.1\bin\vivado.bat" -mode batch -source hw\tcl\export_vivado_artifacts.tcl -log results\logs\export_vivado.log -journal results\logs\export_vivado.jou -tclargs "%~1" %2
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
