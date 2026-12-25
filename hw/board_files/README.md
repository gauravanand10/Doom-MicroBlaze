# Board files

`kc705/1.6/` is the Xilinx KC705 Rev 1.6 board definition (`board.xml`, `part0_pins.xml`, `preset.xml`), as distributed by Xilinx under its licence (`LICENSE`).

`mig.prj` is the board's MIG preset: DDR3 SODIMM MT8JTF12864HZ-1G6, 64-bit, 1250 ps (DDR3-1600), PHY ratio 4:1, one extra 100 MHz UI clock, 512-bit AXI. `create_bd.tcl` feeds it to the MIG IP.
