# KC705 Rev 1.6 board files

These files belong to the Xilinx KC705 board package. They cover different parts of the board definition; they are not duplicate copies.

| File | Role |
|---|---|
| board.xml | Board components, interfaces, preset link, and board image reference |
| part0_pins.xml | FPGA package-pin mapping for board interfaces |
| preset.xml | Vivado IP presets; references the MIG configuration |
| mig.prj | DDR3 MIG settings used by hw/tcl/create_bd.tcl |
| kc705_board.jpeg | Board image referenced by board.xml and xitem.json for Vivado display |
| xitem.json | Xilinx board-store metadata; its logo field references the board image |
| changelog.txt | Vendor change history for the board package |
| LICENSE | License supplied with the vendor board files |

Keep the board XML, pin map, preset, MIG file, and license together for the documented Vivado build. The image and board-store metadata preserve the complete vendor package.
