# Constraints

`kc705_top.xdc`:

| Section | Content |
|---|---|
| SYSCLK | pins AD12/AD11, LVDS. The 200 MHz clock itself is created by the MIG constraints. |
| Pixel clock | `hdmi_pix_clk` generated on `HDMI_R_CLK`, 1:1 from the Clocking Wizard output |
| Clock crossing | `set_max_delay -datapath_only 10` both ways between `mmcm_clkout0` (100 MHz) and the pixel clock |
| ADV7511 timing | `set_output_delay -max 1.8 -min -1.3` on `HDMI_R_D[*]`, `HSYNC`, `VSYNC`, `DE` |
| Pins | HDMI data/clock/syncs, I2C + mux reset, USB-UART, buttons, CPU reset, LED (LVCMOS25/15) |

All pin locations match the official KC705 master XDC (XTP132). The DDR3 pins come from the MIG preset in `hw/board_files/kc705/1.6/mig.prj`.
