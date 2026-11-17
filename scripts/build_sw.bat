@echo off
rem Best-effort Windows build of the DOOM ELF with the Vitis 2024.1 toolchain.
rem The tested build path is Linux/WSL: cd sw && make   (see README.md).
rem Usage: scripts\build_sw.bat [extra make arguments, e.g. BENCH=1]
setlocal
if not defined XILINX_ROOT set "XILINX_ROOT=C:\Xilinx"
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"
set "PATH=%XILINX_ROOT%\Vitis\2024.1\gnu\microblaze\nt\bin;%XILINX_ROOT%\Vitis\2024.1\gnuwin\bin;%PATH%"
pushd "%ROOT%\sw"
"%XILINX_ROOT%\Vitis\2024.1\gnuwin\bin\make.exe" CROSS=microblaze-xilinx-elf- %*
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
