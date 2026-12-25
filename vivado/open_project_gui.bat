@echo off
rem Open the Vivado project in the GUI (build it first with scripts\build_hw.bat).
rem Usage: vivado\open_project_gui.bat [path\to\kc705_doom.xpr]
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
set "XPR=%~1"
if "%XPR%"=="" set "XPR=%ROOT%\hw\vivado_proj\kc705_doom\kc705_doom.xpr"
if not exist "%XPR%" (
  echo Project not found: %XPR%
  echo Build it first with scripts\build_hw.bat
  exit /b 1
)
if not exist "%XILINX_ROOT%\Vivado\2024.1\bin\vivado.bat" (
  echo Vivado 2024.1 not found under %XILINX_ROOT%. Set XILINX_ROOT.
  exit /b 1
)
rem Logs, journals and .Xil go to results\ so they stay out of the repo.
if not exist "%ROOT%\results" mkdir "%ROOT%\results"
rem "cmd /c call" keeps the quotes intact (a bare "start x.bat y" mangles them).
start "Vivado" /D "%ROOT%\results" cmd /c call "%XILINX_ROOT%\Vivado\2024.1\bin\vivado.bat" "%XPR%"
