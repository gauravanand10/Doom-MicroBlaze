@echo off
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
set "TEMP=%ROOT%\results\tmp\windows_temp"
set "TMP=%ROOT%\results\tmp\windows_temp"
set "XILINX_LOCAL_USER_DATA=%ROOT%\results\vivado_local"
if not exist "%TEMP%" mkdir "%TEMP%"
if not exist "%XILINX_LOCAL_USER_DATA%" mkdir "%XILINX_LOCAL_USER_DATA%"
call "%XILINX_ROOT%\Vivado\2024.1\settings64.bat"
if errorlevel 1 exit /b %ERRORLEVEL%
pushd "%ROOT%"
"%XILINX_ROOT%\Vivado\2024.1\bin\vivado.bat" -mode batch -source hw\tcl\program_fpga.tcl -log results\logs\board_program.log -journal results\logs\board_program.jou
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
