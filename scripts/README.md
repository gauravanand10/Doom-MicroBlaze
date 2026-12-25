# Windows scripts (board day)

They use Vivado/Vitis 2024.1 under `C:\Xilinx`; set `XILINX_ROOT` if yours is elsewhere. Run them from the repository root.

| Script | Purpose |
|---|---|
| `build_hw.bat` | full hardware build: project → synthesis → implementation → bitstream → XSA |
| `resume_hw.bat` | re-run top-level synthesis + implementation in the existing project (after a fix or an interrupted build) |
| `run_vivado_script.bat` | helper: runs a Tcl script in Vivado batch mode with logs in `results\logs\` |
| `program_fpga.bat` | program the bitstream only |
| `run_doom.bat` / `run_doom.tcl` | program the FPGA, reset the MicroBlaze, download an ELF, run (`-noprogram` to keep the current configuration) |
| `open_uart.bat` / `open_uart.ps1` | interactive console + keyboard on the USB-UART; logs to `results\uart_log.txt` |
| `load_wad.bat` / `load_wad.tcl` | load a WAD into DDR at `0xB000_0000` (for `WAD_EMBED=0` builds) |
| `export_vivado.bat` | export block design, routed checkpoint and reports of a built project into `vivado\` (optionally an `archive_project` zip) |
| `build_sw.bat` | best-effort firmware build with Vitis' `mb-gcc` and `make` |
