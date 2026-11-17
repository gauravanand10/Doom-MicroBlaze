@echo off
rem Create the Vivado project and run synthesis, implementation, bitstream and XSA.
rem Output: results\release\kc705_doom.bit (+ .xsa) and reports in results\.
setlocal
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
if not exist "%ROOT%\results\logs" mkdir "%ROOT%\results\logs"
call "%ROOT%\scripts\run_vivado_script.bat" hw\tcl\create_project.tcl create_project
if errorlevel 1 exit /b %ERRORLEVEL%
call "%ROOT%\scripts\run_vivado_script.bat" hw\tcl\build.tcl full_build
exit /b %ERRORLEVEL%
