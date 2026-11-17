@echo off
rem Re-run top-level synthesis + implementation + bitstream + XSA in the
rem EXISTING Vivado project (keeps the ~1 hour of completed IP synthesis).
rem Use after pulling constraint/top-level fixes or after an interrupted build.
rem Falls back to a full build if the project does not exist yet.
setlocal
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
if not exist "%ROOT%\results\logs" mkdir "%ROOT%\results\logs"
set "KC705_RESUME=1"
call "%ROOT%\scripts\run_vivado_script.bat" hw\tcl\build.tcl resume_build
exit /b %ERRORLEVEL%
