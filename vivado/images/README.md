# Vivado screenshots

Captured from the Vivado 2024.1 GUI with the project that produced `release/kc705_doom.bit`.

| File | View | What it shows |
|---|---|---|
| [`01_elaborated_schematic.png`](01_elaborated_schematic.png) | Elaborated design → Schematic | the RTL top level `kc705_top`: one cell (`kc705_system_wrapper`) and the 148 I/O ports to the board (HDMI bus, DDR3, I2C, UART, buttons, LED, 200 MHz clock, reset) |
| [`02_synthesized_schematic.png`](02_synthesized_schematic.png) | Synthesized design → Schematic | the same top level after synthesis, with the inserted `IBUF`/`OBUF` I/O buffers (31 cells, 178 nets) |
| [`03_synthesized_package_io_ports.png`](03_synthesized_package_io_ports.png) | Synthesized design → Package + I/O Ports | the FFG900 package with the used pins by bank, and the port table: HDMI on bank 17 (LVCMOS25), I2C on bank 15, DDR3 at 1.5 V, the 200 MHz LVDS clock on bank 33, reset on bank 34 |
| [`04_implemented_device_timing.png`](04_implemented_device_timing.png) | Implemented design → Device + Timing | placement on the XC7K325T (clock regions X0Y0–X1Y6; the logic sits next to the DDR3 banks) and the timing summary: WNS +0.177 ns, WHS +0.041 ns, WPWS +0.062 ns, 0 failing endpoints, "All user specified timing constraints are met" |

To open these views yourself, run `vivado\open_project_gui.bat`, then use **Open Elaborated Design**, **Open Synthesized Design** or **Open Implemented Design** in the Flow Navigator.
