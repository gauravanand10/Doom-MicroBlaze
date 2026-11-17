@echo off
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
if "%~1"=="" (
  echo Usage: scripts\load_wad.bat path\to\doom.wad   (then run an ELF built with WAD_EMBED=0)
  exit /b 2
)
set "TEMP=%ROOT%\results\tmp\windows_temp"
set "TMP=%ROOT%\results\tmp\windows_temp"
if not exist "%TEMP%" mkdir "%TEMP%"
call "%XILINX_ROOT%\Vitis\2024.1\settings64.bat"
if errorlevel 1 exit /b %ERRORLEVEL%
pushd "%ROOT%"
"%XILINX_ROOT%\Vitis\2024.1\bin\xsdb.bat" scripts\load_wad.tcl "%~f1"
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
