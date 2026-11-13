# KC705 pin constraints transcribed from the official XTP132/RDF0150 Rev 1.0 master XDC.
# Source URL and SHA-256 are recorded in docs/THIRD_PARTY.md. Do not change pin values without updating that provenance.

# SYSCLK: UG810 specifies the board oscillator as 200 MHz differential.
set_property PACKAGE_PIN AD12 [get_ports SYSCLK_P]
set_property IOSTANDARD LVDS [get_ports SYSCLK_P]
set_property PACKAGE_PIN AD11 [get_ports SYSCLK_N]
set_property IOSTANDARD LVDS [get_ports SYSCLK_N]
# The 200 MHz input clock is created by the MIG IP constraints (mig.prj
# InputClkFreq 200). A second create_clock here overrode it (Vivado reported
# sysclk200 overriding SYSCLK_P), so it is intentionally not redefined.

# 74.25 MHz HDMI pixel clock: MIG 100 MHz auxiliary output -> Clocking Wizard.
# kc705_video_system drives HDMI_R_CLK straight from the pixel clock, so the
# forwarded port clock is defined 1:1 from the Clocking Wizard output pin and
# inherits its real derived waveform and latency.
create_generated_clock -name hdmi_pix_clk -source [get_pins -hierarchical -filter {NAME =~ */clk_wiz_hdmi/clk_out1}] -multiply_by 1 [get_ports HDMI_R_CLK]

# Pixel clock <-> 100 MHz system clock (MIG ui_addn_clk_0, "mmcm_clkout0").
# Vivado sees no common clock between them and timed the crossings with a
# 0.03 ns requirement (synthesis: -12.9 ns WNS, 86 endpoints, all on this
# crossing). Every crossing is synchronised in RTL: async_fifo gray pointers,
# 2-flop synchronisers, framebuffer_swap/palette_lut toggle handshakes, and
# palette RAM banks that are only written while inactive. Treat the clocks as
# asynchronous but keep a datapath limit below the faster period (10 ns), so
# multi-bit gray-code pointers cannot skew by more than one destination cycle.
set_max_delay -datapath_only -from [get_clocks mmcm_clkout0] -to [get_clocks clk_out1_kc705_system_clk_wiz_hdmi_0] 10.000
set_max_delay -datapath_only -from [get_clocks clk_out1_kc705_system_clk_wiz_hdmi_0] -to [get_clocks mmcm_clkout0] 10.000

# ADV7511 hardware guide Rev D video-data timing: 1.8 ns setup and 1.3 ns
# hold. Negative min output delay encodes the receiver hold requirement per
# AMD UG903/UG949. PCB trace skew is not included and remains board-level risk.
set hdmi_video_outputs [get_ports {HDMI_R_D[*] HDMI_R_HSYNC HDMI_R_VSYNC HDMI_R_DE}]
set_output_delay -clock hdmi_pix_clk -max 1.8 $hdmi_video_outputs
set_output_delay -clock hdmi_pix_clk -min -1.3 $hdmi_video_outputs

# HDMI parallel output, 16-bit YCbCr 4:2:2 and separate syncs.
set_property PACKAGE_PIN B23 [get_ports {HDMI_R_D[0]}]
set_property PACKAGE_PIN A23 [get_ports {HDMI_R_D[1]}]
set_property PACKAGE_PIN E23 [get_ports {HDMI_R_D[2]}]
set_property PACKAGE_PIN D23 [get_ports {HDMI_R_D[3]}]
set_property PACKAGE_PIN F25 [get_ports {HDMI_R_D[4]}]
set_property PACKAGE_PIN E25 [get_ports {HDMI_R_D[5]}]
set_property PACKAGE_PIN E24 [get_ports {HDMI_R_D[6]}]
set_property PACKAGE_PIN D24 [get_ports {HDMI_R_D[7]}]
set_property PACKAGE_PIN F26 [get_ports {HDMI_R_D[8]}]
set_property PACKAGE_PIN E26 [get_ports {HDMI_R_D[9]}]
set_property PACKAGE_PIN G23 [get_ports {HDMI_R_D[10]}]
set_property PACKAGE_PIN G24 [get_ports {HDMI_R_D[11]}]
set_property PACKAGE_PIN J19 [get_ports {HDMI_R_D[12]}]
set_property PACKAGE_PIN H19 [get_ports {HDMI_R_D[13]}]
set_property PACKAGE_PIN L17 [get_ports {HDMI_R_D[14]}]
set_property PACKAGE_PIN L18 [get_ports {HDMI_R_D[15]}]
set_property IOSTANDARD LVCMOS25 [get_ports {HDMI_R_D[*]}]
set_property PACKAGE_PIN K18 [get_ports HDMI_R_CLK]
set_property PACKAGE_PIN J18 [get_ports HDMI_R_HSYNC]
set_property PACKAGE_PIN H20 [get_ports HDMI_R_VSYNC]
set_property PACKAGE_PIN H17 [get_ports HDMI_R_DE]
set_property IOSTANDARD LVCMOS25 [get_ports {HDMI_R_CLK HDMI_R_HSYNC HDMI_R_VSYNC HDMI_R_DE}]

# Main I2C bus and PCA9548 reset.
set_property PACKAGE_PIN L21 [get_ports IIC_SDA_MAIN]
set_property PACKAGE_PIN K21 [get_ports IIC_SCL_MAIN]
set_property IOSTANDARD LVCMOS25 [get_ports {IIC_SDA_MAIN IIC_SCL_MAIN}]
set_property PACKAGE_PIN P23 [get_ports IIC_MUX_RESET_B]
set_property IOSTANDARD LVCMOS25 [get_ports IIC_MUX_RESET_B]

# User input switches/buttons and CPU reset.
set_property PACKAGE_PIN G12 [get_ports GPIO_SW_C]
set_property IOSTANDARD LVCMOS25 [get_ports GPIO_SW_C]
set_property PACKAGE_PIN AA12 [get_ports GPIO_SW_N]
set_property IOSTANDARD LVCMOS15 [get_ports GPIO_SW_N]
set_property PACKAGE_PIN AB12 [get_ports GPIO_SW_S]
set_property IOSTANDARD LVCMOS15 [get_ports GPIO_SW_S]
set_property PACKAGE_PIN AC6 [get_ports GPIO_SW_W]
set_property IOSTANDARD LVCMOS15 [get_ports GPIO_SW_W]
set_property PACKAGE_PIN AG5 [get_ports GPIO_SW_E]
set_property IOSTANDARD LVCMOS15 [get_ports GPIO_SW_E]
set_property PACKAGE_PIN AB7 [get_ports CPU_RESET]
set_property IOSTANDARD LVCMOS15 [get_ports CPU_RESET]

# One status LED.
set_property PACKAGE_PIN AB8 [get_ports GPIO_LED_0_LS]
set_property IOSTANDARD LVCMOS15 [get_ports GPIO_LED_0_LS]

# CP2103 USB-to-UART bridge. Master-XDC labels are from the bridge perspective:
# USB_TX is the bridge TXD output into the FPGA; USB_RX is FPGA TXD to bridge RXD.
set_property PACKAGE_PIN M19 [get_ports USB_TX]
set_property IOSTANDARD LVCMOS25 [get_ports USB_TX]
set_property PACKAGE_PIN K24 [get_ports USB_RX]
set_property IOSTANDARD LVCMOS25 [get_ports USB_RX]
