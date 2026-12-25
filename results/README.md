# Results

Working output from the Vivado 2024.1 runs and the board scripts. The finished deliverables are kept elsewhere: the bitstream and firmware in [`release/`](../release/), and the timing, utilization, power and DRC reports in [`vivado/reports/`](../vivado/reports/).

## In this repository

| File | Contents |
|---|---|
| `vivado.jou` | commands from the Vivado GUI session that exported the block-design diagram and regenerated the implementation reports |
| `vivado.log` | full log of that session |
| `logs/export_vivado.jou` | command journal of the `hw/tcl/export_vivado_artifacts.tcl` run |
| `logs/export_vivado.log` | full log of that run: checkpoint, block design and report export, then the project archive |
| `.Xil/kc705_top_propImpl.xdc` | constraints file that Vivado generated for the implemented design |

The logs contain absolute paths from the machine they ran on. They are a record of the runs and are not needed to build or play.

## Generated locally

This folder is listed in `.gitignore`, so new output stays on your machine. The scripts write these files here:

| Path | Written by |
|---|---|
| `release/kc705_doom.bit`, `release/kc705_doom.xsa` | `scripts\build_hw.bat`; `scripts\run_doom.bat` uses this bitstream if it exists, otherwise the one in `release/` |
| `logs/` | the Vivado batch scripts |
| `uart_log.txt` | `scripts\open_uart.bat` (console output and captured screenshots) |
| `address_map_vivado.rpt` | `hw/tcl/report_address_map.tcl` |
| `kc705_doom_project.xpr.zip` | `scripts\export_vivado.bat "" archive` |

`kc705_doom_project.xpr.zip` is the complete archived Vivado project (184 MiB). It is over GitHub's 100 MB file limit, so it is not in the repository.
