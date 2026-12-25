# Vivado Tcl scripts

Run them through the wrappers in `scripts/` (`build_hw.bat`, `resume_hw.bat`, `program_fpga.bat`), which set up the Vivado 2024.1 environment.

| Script | Purpose |
|---|---|
| `create_project.tcl` | creates `hw/vivado_proj/kc705_doom` for `xc7k325tffg900-2` with the KC705 board files; adds RTL and constraints; builds the block design; makes the HDL wrapper |
| `package_accel.tcl` | packages `rtl/axi_blit_accel.sv` as IP `kc705doom:user:axi_blit_accel:1.0` into `hw/ip_repo/` |
| `create_bd.tcl` | block design `kc705_system`: MIG, MicroBlaze (performance configuration), SmartConnect, peripherals, video system, clocking, resets. It pins addresses and checks CPU options and reset polarities, aborting on any mismatch. |
| `build.tcl` | synthesis → reports → implementation → bitstream → reports → XSA. Its waits survive interrupts, it retries on licence failures, and `KC705_RESUME=1` reuses finished IP runs. |
| `program_fpga.tcl` | programs `results/release/kc705_doom.bit` over JTAG |
| `export_vivado_artifacts.tcl` | exports `.bd`, block-design diagram, BD recreate Tcl, wrapper, routed checkpoint and extra reports into `vivado/`; optional `archive_project` |
| `report_address_map.tcl` | writes the block design's address map to `results/address_map_vivado.rpt` |
