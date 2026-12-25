# Vivado

Everything you'd want to inspect from the Vivado build, without the gigabyte project folder.

| Path | Contents |
|---|---|
| [reports/](reports/) | timing, utilization, power, DRC and clock reports of the release bitstream |
| [block_design/](block_design/) | `kc705_system.bd`, `kc705_system_recreate.tcl` (`write_bd_tcl`), the generated HDL wrapper, and the diagram (PNG, plus Vivado's SVG/PDF export) |
| [images/](images/) | Vivado GUI screenshots: elaborated and synthesized schematics, package and I/O view, implemented floorplan with timing |
| [checkpoints/](checkpoints/) | `kc705_top_routed.dcp` (25 MB): the placed-and-routed design |
| `open_project_gui.bat` | opens the real project (`hw\vivado_proj\kc705_doom\kc705_doom.xpr`) in the Vivado GUI |

## Block design

[![Block design](block_design/kc705_system.png)](block_design/kc705_system.png)

## Screenshots

| | |
|:-:|:-:|
| [![Elaborated](images/01_elaborated_schematic.png)](images/01_elaborated_schematic.png)<br/>Elaborated design | [![Synthesized](images/02_synthesized_schematic.png)](images/02_synthesized_schematic.png)<br/>Synthesized schematic |
| [![Package](images/03_synthesized_package_io_ports.png)](images/03_synthesized_package_io_ports.png)<br/>Package and I/O ports | [![Implemented](images/04_implemented_device_timing.png)](images/04_implemented_device_timing.png)<br/>Implemented design and timing |

Descriptions are in [images/README.md](images/README.md).

## Why the `.xpr` project folder isn't in git

A Vivado project folder (`.xpr` + `.srcs` + `.gen` + `.runs` + `.cache` + `.ip_user_files`) is hundreds of MB to over a GB. It's full of absolute paths and tool caches, and it's fully generated. Instead, the project is **recreated from source** by Tcl:

```powershell
scripts\build_hw.bat                 # creates hw\vivado_proj\kc705_doom\kc705_doom.xpr and builds it
vivado\open_project_gui.bat          # open it in the GUI
```

## Look at the routed design without building

```tcl
# Vivado Tcl console (or: vivado vivado\checkpoints\kc705_top_routed.dcp)
open_checkpoint vivado/checkpoints/kc705_top_routed.dcp
report_timing_summary
start_gui      ;# Device view: placement and routing on the XC7K325T
```

## Refreshing this folder

After a build, run:

```powershell
scripts\export_vivado.bat                          # uses hw\vivado_proj\kc705_doom\kc705_doom.xpr
scripts\export_vivado.bat path\to\kc705_doom.xpr   # another project location
scripts\export_vivado.bat "" archive               # also results\kc705_doom_project.xpr.zip
```

The `archive` option runs Vivado's `archive_project`, which packs the whole project into one zip. It's usually too big for the repository, so attach it to a GitHub Release instead.

## Methodology review (`reports/methodology.rpt`)

Vivado's `report_methodology` checks design practice on top of timing. None of its findings affects function or the met timing:

| Rule | Finding | Assessment |
|---|---|---|
| TIMING-4, TIMING-27 (critical warning) | the Clocking Wizard's IP constraints create a primary clock on its `clk_in1`, which is already driven by MIG's MMCM (`mmcm_clkout0`) | Cascaded clock wizards produce this. The waveform is identical (100 MHz) and every path between the domains is constrained as asynchronous, so only the modelled insertion delay of that input is simplified. |
| TIMING-9, TIMING-10 | static control bits (`scanout_enable`, `palette_enable`) cross into the pixel domain without a 2-flop synchroniser; one synchroniser lacks `ASYNC_REG` | The bits change once at start-up. Frame data crosses through the gray-coded async FIFO, and swap/palette through toggle handshakes. |
| TIMING-28 | the XDC names the auto-derived pixel clock instead of using `get_clocks -of_objects [get_pins …/mmcm_adv_inst/CLKOUT0]` | style |
| TIMING-18 | no input/output delay on `CPU_RESET` and `ddr3_sdram_reset_n` | asynchronous by design |
| LUTAR-1 | LUT-driven asynchronous resets | inside the Xilinx MDM and MIG IP |
| XDCB-5, REQP-1959 | constraint lookup efficiency; MIG SERDES reset driver | informational / Xilinx IP |

Possible clean-ups for a future revision: pin-based clock references in the XDC, `xpm_cdc_single` on the two static control bits, and `ASYNC_REG` on every synchroniser stage.

## Clock-domain crossing review (`reports/cdc.rpt`)

| ID | Count | Where | Assessment |
|---|---:|---|---|
| CDC-1 (critical) | 24 | `video_out_0/u_palette`: the palette LUTRAM is written in the 100 MHz CPU domain and read into `rd_rgb_reg[23:0]` in the 74.25 MHz pixel domain | Safe by design. Software writes only the **inactive** bank, and the bank select flips at `vblank_start` through the `palette_commit` handshake, so the RAM being read never changes while it's read. The tool can't see that protocol, so it reports "unknown circuitry". |
| CDC-2 | 2 | `u_frame_swap` `req_sync1`/`ack_sync1` toggle synchronisers | Correct 2-flop synchronisers that lack the `ASYNC_REG` attribute (the same finding as TIMING-10 above). |
| CDC-6 | 2 | `u_crossing_fifo` gray-coded write/read pointers | Expected for an async FIFO: gray code changes one bit at a time, and the synchronisers carry `ASYNC_REG`. |
| CDC-8 | 1 | `CPU_RESET` into MIG's IODELAY reset synchroniser | inside the Xilinx MIG IP |
| CDC-15 | 48 | clock-enable controlled crossings | inside Xilinx IP (MIG, MDM, SmartConnect) |
| CDC-3 | 34 | properly synchronised single bits | info only |

The one change worth making in a future revision is `(* ASYNC_REG = "TRUE" *)` on the `framebuffer_swap` synchroniser registers. The released bitstream was built without it, so it's documented here rather than changed in the RTL.
