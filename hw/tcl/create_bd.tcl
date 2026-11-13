# KC705 MicroBlaze, DDR3, peripherals and the integrated original video path.
set root [file normalize [file join [file dirname [file normalize [info script]]] .. ..]]
create_bd_design kc705_system

# Official KC705 Rev 1.6 DDR3 and differential system clock board interfaces.
create_bd_cell -type ip -vlnv xilinx.com:ip:mig_7series:4.2 mig_7series_0
set migprj [file join $root hw board_files kc705 1.6 mig.prj]
set_property -dict [list CONFIG.XML_INPUT_FILE $migprj] [get_bd_cells mig_7series_0]
apply_board_connection -board_interface ddr3_sdram -ip_intf mig_7series_0/DDR3 -diagram kc705_system
set_property CONFIG.FREQ_HZ 200000000 [get_bd_intf_ports sys_diff_clock]

# MicroBlaze tuned for DOOM: 128 KiB LMB BRAM (draw buffer, stack, hot code),
# 5-stage pipeline, 32 KiB I-cache + 64 KiB write-back D-cache with 8-word
# lines, branch target cache, 64-bit multiplier (mulh), hardware divider,
# barrel shifter, pattern compare and reorder (swapb/swaph) instructions.
# sw/Makefile CPUFLAGS must match these.
# Illegal-opcode exceptions are enabled so a CPU/compiler mismatch is reported
# on the UART instead of silently misbehaving. The FPU stays off: DOOM is
# fixed-point.
create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze:11.0 microblaze_0
apply_bd_automation -rule xilinx.com:bd_rule:microblaze -config { axi_intc {1} axi_periph {Enabled} cache {16KB} clk {/mig_7series_0/ui_addn_clk_0 (100 MHz)} debug_module {Debug Only} ecc {None} local_mem {128KB} preset {Real-time}} [get_bd_cells microblaze_0]
set_property -dict [list CONFIG.C_AREA_OPTIMIZED {0} CONFIG.C_USE_HW_MUL {2} CONFIG.C_USE_BARREL {1} \
    CONFIG.C_USE_DIV {1} CONFIG.C_USE_PCMP_INSTR {1} CONFIG.C_USE_MSR_INSTR {1} CONFIG.C_USE_REORDER_INSTR {1} \
    CONFIG.C_USE_BRANCH_TARGET_CACHE {1} CONFIG.C_USE_ICACHE {1} CONFIG.C_USE_DCACHE {1} \
    CONFIG.C_CACHE_BYTE_SIZE {32768} CONFIG.C_DCACHE_BYTE_SIZE {65536} \
    CONFIG.C_ICACHE_LINE_LEN {8} CONFIG.C_DCACHE_LINE_LEN {8} CONFIG.C_DCACHE_USE_WRITEBACK {1} \
    CONFIG.C_ILL_OPCODE_EXCEPTION {1} CONFIG.C_USE_FPU {0}] [get_bd_cells microblaze_0]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {/mig_7series_0/ui_clk (200 MHz)} Clk_xbar {Auto} Master {/microblaze_0 (Cached)} Slave {/mig_7series_0/S_AXI} ddr_seg {Auto} intc_ip {New AXI SmartConnect} master_apm {0}} [get_bd_intf_pins mig_7series_0/S_AXI]

# AXI timer, UART, I2C and GPIO share the MicroBlaze peripheral fabric.
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_timer:2.0 axi_timer_0
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_timer_0/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_timer_0/S_AXI]
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_uartlite:2.0 axi_uartlite_0
set_property -dict [list CONFIG.C_BAUDRATE {115200} CONFIG.C_DATA_BITS {8}] [get_bd_cells axi_uartlite_0]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_uartlite_0/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_uartlite_0/S_AXI]
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_iic:2.1 axi_iic_0
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_iic_0/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_iic_0/S_AXI]
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_buttons
set_property -dict [list CONFIG.C_GPIO_WIDTH {5} CONFIG.C_ALL_INPUTS {1}] [get_bd_cells axi_gpio_buttons]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_gpio_buttons/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_gpio_buttons/S_AXI]
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_led
set_property -dict [list CONFIG.C_GPIO_WIDTH {1} CONFIG.C_ALL_OUTPUTS {1} CONFIG.C_DOUT_DEFAULT {0x00000000}] [get_bd_cells axi_gpio_led]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_gpio_led/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_gpio_led/S_AXI]
create_bd_cell -type ip -vlnv kc705doom:user:axi_blit_accel:1.0 axi_blit_accel_0
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_blit_accel_0/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_blit_accel_0/S_AXI]
assign_bd_address -offset 0x44A00000 -range 0x1000 -target_address_space [get_bd_addr_spaces microblaze_0/Data] [get_bd_addr_segs axi_blit_accel_0/S_AXI/reg0]

# Human-facing reset is active high per the official board.xml. MIG reset and
# each processor reset synchronizer consume the same reset event.
create_bd_port -dir I -type rst CPU_RESET
set_property CONFIG.POLARITY ACTIVE_HIGH [get_bd_ports CPU_RESET]
# The MicroBlaze automation initially shares MIG sys_rst with the 200 MHz
# reset synchronizer. Split that net so the physical active-high button can
# reset MIG directly while synchronized reset inputs receive its inversion.
set reset200_net [get_bd_nets -of_objects [get_bd_pins rst_mig_7series_0_200M/ext_reset_in]]
disconnect_bd_net $reset200_net [get_bd_pins rst_mig_7series_0_200M/ext_reset_in]
connect_bd_net [get_bd_ports CPU_RESET] [get_bd_pins mig_7series_0/sys_rst]
create_bd_cell -type ip -vlnv xilinx.com:ip:util_vector_logic:2.0 reset_button_invert
set_property -dict [list CONFIG.C_OPERATION {not} CONFIG.C_SIZE {1}] [get_bd_cells reset_button_invert]
connect_bd_net [get_bd_ports CPU_RESET] [get_bd_pins reset_button_invert/Op1]
connect_bd_net [get_bd_pins reset_button_invert/Res] [get_bd_pins rst_mig_7series_0_100M/ext_reset_in]
connect_bd_net [get_bd_pins reset_button_invert/Res] [get_bd_pins rst_mig_7series_0_200M/ext_reset_in]
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 inactive_reset_tie
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] [get_bd_cells inactive_reset_tie]
connect_bd_net [get_bd_pins inactive_reset_tie/dout] [get_bd_pins rst_mig_7series_0_100M/aux_reset_in]
connect_bd_net [get_bd_pins inactive_reset_tie/dout] [get_bd_pins rst_mig_7series_0_200M/aux_reset_in]

# UART XDC names are from the CP2103 bridge perspective: bridge TX enters the
# FPGA at M19, FPGA TX reaches bridge RX at K24 (UG810 plus master XDC).
make_bd_pins_external -name USB_TX [get_bd_pins axi_uartlite_0/rx]
make_bd_pins_external -name USB_RX [get_bd_pins axi_uartlite_0/tx]

# Button GPIO bit order is documented and pinned in the top-level XDC.
make_bd_pins_external -name GPIO_SW [get_bd_pins axi_gpio_buttons/gpio_io_i]
make_bd_pins_external -name GPIO_LED_0_LS [get_bd_pins axi_gpio_led/gpio_io_o]

# I2C open-drain interface reaches the board PCA9548 mux and ADV7511.
make_bd_intf_pins_external -name iic_main [get_bd_intf_pins axi_iic_0/IIC]
create_bd_port -dir O IIC_MUX_RESET_B
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 iic_mux_reset_release
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] [get_bd_cells iic_mux_reset_release]
connect_bd_net [get_bd_pins iic_mux_reset_release/dout] [get_bd_ports IIC_MUX_RESET_B]

# Video pixel clock is generated from the MIG's 100 MHz auxiliary clock. This
# keeps all display generation independent of the MicroBlaze render cadence.
create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz:6.0 clk_wiz_hdmi
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {74.250} CONFIG.USE_LOCKED {true} CONFIG.USE_RESET {true} CONFIG.RESET_TYPE {ACTIVE_HIGH} CONFIG.CLKIN1_JITTER_PS {100.0}] [get_bd_cells clk_wiz_hdmi]
connect_bd_net [get_bd_pins mig_7series_0/ui_addn_clk_0] [get_bd_pins clk_wiz_hdmi/clk_in1]
# Hold the pixel MMCM in reset until the MIG MMCM that sources its input clock
# has locked, so it never trains on an unstable ui_addn_clk_0.
create_bd_cell -type ip -vlnv xilinx.com:ip:util_vector_logic:2.0 mig_mmcm_unlocked
set_property -dict [list CONFIG.C_OPERATION {not} CONFIG.C_SIZE {1}] [get_bd_cells mig_mmcm_unlocked]
connect_bd_net [get_bd_pins mig_7series_0/mmcm_locked] [get_bd_pins mig_mmcm_unlocked/Op1]
connect_bd_net [get_bd_pins mig_mmcm_unlocked/Res] [get_bd_pins clk_wiz_hdmi/reset]

# Video resets: the pixel domain waits for the pixel MMCM lock, the scanout
# memory domain for the MIG MMCM lock, and both stay asserted until MIG
# reports init_calib_complete. Calibration enters through aux_reset_in
# (active low) so each controller synchronizes it into its own clock domain.
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_video
connect_bd_net [get_bd_pins reset_button_invert/Res] [get_bd_pins rst_video/ext_reset_in]
connect_bd_net [get_bd_pins clk_wiz_hdmi/locked] [get_bd_pins rst_video/dcm_locked]
connect_bd_net [get_bd_pins clk_wiz_hdmi/clk_out1] [get_bd_pins rst_video/slowest_sync_clk]
connect_bd_net [get_bd_pins mig_7series_0/init_calib_complete] [get_bd_pins rst_video/aux_reset_in]
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_video_mem
connect_bd_net [get_bd_pins reset_button_invert/Res] [get_bd_pins rst_video_mem/ext_reset_in]
connect_bd_net [get_bd_pins mig_7series_0/mmcm_locked] [get_bd_pins rst_video_mem/dcm_locked]
connect_bd_net [get_bd_pins mig_7series_0/ui_addn_clk_0] [get_bd_pins rst_video_mem/slowest_sync_clk]
connect_bd_net [get_bd_pins mig_7series_0/init_calib_complete] [get_bd_pins rst_video_mem/aux_reset_in]

# Every reset controller sees the inverted (released = 1) button on ext_reset_in
# and either the inactive-high tie or init_calib_complete on aux_reset_in, so
# both inputs are active low. Set this explicitly instead of relying on
# defaults or polarity propagation through util_vector_logic.
foreach rst {rst_mig_7series_0_100M rst_mig_7series_0_200M rst_video rst_video_mem} {
    set_property -dict [list CONFIG.C_EXT_RESET_HIGH {0} CONFIG.C_AUX_RESET_HIGH {0}] [get_bd_cells $rst]
}

# Original integrated frame reader/FIFO/line-buffer/scaler/ADV7511 datapath.
create_bd_cell -type module -reference kc705_video_system video_out_0
connect_bd_net [get_bd_pins mig_7series_0/ui_addn_clk_0] [get_bd_pins video_out_0/mem_clk]
connect_bd_net [get_bd_pins rst_video_mem/peripheral_reset] [get_bd_pins video_out_0/mem_reset]
connect_bd_net [get_bd_pins clk_wiz_hdmi/clk_out1] [get_bd_pins video_out_0/pix_clk]
connect_bd_net [get_bd_pins rst_video/peripheral_reset] [get_bd_pins video_out_0/pix_reset]
create_bd_cell -type module -reference axi_video_ctrl axi_video_ctrl_0
connect_bd_net [get_bd_pins mig_7series_0/ui_addn_clk_0] [get_bd_pins axi_video_ctrl_0/aclk]
connect_bd_net [get_bd_pins rst_mig_7series_0_100M/peripheral_aresetn] [get_bd_pins axi_video_ctrl_0/aresetn]
connect_bd_net [get_bd_pins axi_video_ctrl_0/swap_request] [get_bd_pins video_out_0/frame_swap_request]
connect_bd_net [get_bd_pins video_out_0/frame_swap_busy] [get_bd_pins axi_video_ctrl_0/swap_busy]
connect_bd_net [get_bd_pins video_out_0/display_bank] [get_bd_pins axi_video_ctrl_0/display_bank]
connect_bd_net [get_bd_pins video_out_0/render_base_addr] [get_bd_pins axi_video_ctrl_0/render_base_addr]
connect_bd_net [get_bd_pins axi_video_ctrl_0/palette_enable] [get_bd_pins video_out_0/palette_enable]
connect_bd_net [get_bd_pins axi_video_ctrl_0/palette_we] [get_bd_pins video_out_0/palette_we]
connect_bd_net [get_bd_pins axi_video_ctrl_0/palette_addr] [get_bd_pins video_out_0/palette_addr]
connect_bd_net [get_bd_pins axi_video_ctrl_0/palette_rgb] [get_bd_pins video_out_0/palette_rgb]
connect_bd_net [get_bd_pins axi_video_ctrl_0/palette_commit] [get_bd_pins video_out_0/palette_commit]
connect_bd_net [get_bd_pins video_out_0/palette_busy] [get_bd_pins axi_video_ctrl_0/palette_busy]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { Clk_master {/microblaze_0 (Periph)} Clk_slave {/mig_7series_0/ui_addn_clk_0 (100 MHz)} Clk_xbar {Auto} Master {/microblaze_0 (Periph)} Slave {/axi_video_ctrl_0/S_AXI} ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}} [get_bd_intf_pins axi_video_ctrl_0/S_AXI]
assign_bd_address -offset 0x44A10000 -range 0x1000 -target_address_space [get_bd_addr_spaces microblaze_0/Data] [get_bd_addr_segs axi_video_ctrl_0/S_AXI/reg0]
make_bd_pins_external -name HDMI_R_D [get_bd_pins video_out_0/HDMI_R_D]
make_bd_pins_external -name HDMI_R_CLK [get_bd_pins video_out_0/HDMI_R_CLK]
make_bd_pins_external -name HDMI_R_HSYNC [get_bd_pins video_out_0/HDMI_R_HSYNC]
make_bd_pins_external -name HDMI_R_VSYNC [get_bd_pins video_out_0/HDMI_R_VSYNC]
make_bd_pins_external -name HDMI_R_DE [get_bd_pins video_out_0/HDMI_R_DE]
# Software turns on framebuffer scanout (CTRL bit 2) once a frame is ready;
# until then the HDMI output shows the hardware color bars.
connect_bd_net [get_bd_pins axi_video_ctrl_0/scanout_enable] [get_bd_pins video_out_0/framebuffer_enable]

# Add the scanout read master to the DDR SmartConnect; software and scanout
# both address the same 1 GiB MIG window.
set_property CONFIG.NUM_SI {3} [get_bd_cells axi_smc]
connect_bd_intf_net [get_bd_intf_pins video_out_0/M_AXI] [get_bd_intf_pins axi_smc/S02_AXI]
assign_bd_address -target_address_space [get_bd_addr_spaces video_out_0/M_AXI] [get_bd_addr_segs mig_7series_0/memmap/memaddr] -offset 0x80000000 -range 0x40000000
set_property CONFIG.NUM_SI {4} [get_bd_cells axi_smc]
connect_bd_intf_net [get_bd_intf_pins axi_blit_accel_0/M_AXI] [get_bd_intf_pins axi_smc/S03_AXI]
assign_bd_address -target_address_space [get_bd_addr_spaces axi_blit_accel_0/M_AXI] [get_bd_addr_segs mig_7series_0/memmap/memaddr] -offset 0x80000000 -range 0x40000000
if {[llength [get_bd_nets -quiet -of_objects [get_bd_pins axi_blit_accel_0/aclk]]] == 0} {
    connect_bd_net [get_bd_pins mig_7series_0/ui_addn_clk_0] [get_bd_pins axi_blit_accel_0/aclk]
}
if {[llength [get_bd_nets -quiet -of_objects [get_bd_pins axi_blit_accel_0/aresetn]]] == 0} {
    connect_bd_net [get_bd_pins rst_mig_7series_0_100M/peripheral_aresetn] [get_bd_pins axi_blit_accel_0/aresetn]
}

# MicroBlaze automation creates a 2-input AXI interrupt controller and a
# 2-input concat. Keep the timer separate; OR remaining sources into slot 1.
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat:2.1 irq_concat
set_property CONFIG.NUM_PORTS {4} [get_bd_cells irq_concat]
connect_bd_net [get_bd_pins axi_iic_0/iic2intc_irpt] [get_bd_pins irq_concat/In0]
connect_bd_net [get_bd_pins video_out_0/dma_error] [get_bd_pins irq_concat/In1]
connect_bd_net [get_bd_pins video_out_0/fifo_error] [get_bd_pins irq_concat/In2]
connect_bd_net [get_bd_pins axi_blit_accel_0/irq] [get_bd_pins irq_concat/In3]
create_bd_cell -type module -reference irq_or4 irq_any
connect_bd_net [get_bd_pins irq_concat/dout] [get_bd_pins irq_any/irq_i]
connect_bd_net [get_bd_pins axi_timer_0/interrupt] [get_bd_pins microblaze_0_xlconcat/In0]
connect_bd_net [get_bd_pins irq_any/irq_o] [get_bd_pins microblaze_0_xlconcat/In1]

puts "KC705 top BD ports: [get_bd_ports]"
puts "MB config: HW_MUL=[get_property CONFIG.C_USE_HW_MUL [get_bd_cells microblaze_0]], BARREL=[get_property CONFIG.C_USE_BARREL [get_bd_cells microblaze_0]], I_CACHE=[get_property CONFIG.C_USE_ICACHE [get_bd_cells microblaze_0]]/[get_property CONFIG.C_CACHE_BYTE_SIZE [get_bd_cells microblaze_0]], D_CACHE=[get_property CONFIG.C_USE_DCACHE [get_bd_cells microblaze_0]]/[get_property CONFIG.C_DCACHE_BYTE_SIZE [get_bd_cells microblaze_0]]"
validate_bd_design
foreach rst {rst_mig_7series_0_100M rst_mig_7series_0_200M rst_video rst_video_mem} {
    set cell [get_bd_cells $rst]
    puts "$rst: EXT_RESET_HIGH=[get_property CONFIG.C_EXT_RESET_HIGH $cell] AUX_RESET_HIGH=[get_property CONFIG.C_AUX_RESET_HIGH $cell] dcm_locked<-[get_bd_nets -quiet -of_objects [get_bd_pins $rst/dcm_locked]]"
    if {[get_property CONFIG.C_EXT_RESET_HIGH $cell] != 0 || [get_property CONFIG.C_AUX_RESET_HIGH $cell] != 0} {
        error "$rst reset polarity does not match the inverted button / active-low aux wiring"
    }
}
assign_bd_address

# Pin the peripheral map that sw/platform/board.h hard-codes (the port uses no
# generated BSP), then verify it, so a different auto-assignment cannot
# silently break the software.
set expected_map {
    axi_gpio_buttons 0x40000000 axi_gpio_led 0x40010000 axi_uartlite_0 0x40600000
    axi_iic_0 0x40800000 microblaze_0_axi_intc 0x41200000 axi_timer_0 0x41C00000
    axi_blit_accel_0 0x44A00000 axi_video_ctrl_0 0x44A10000 mig_7series_0 0x80000000
}
set seen {}
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces microblaze_0/Data]] {
    set slave [get_bd_addr_segs -of_objects $seg]
    set cell [lindex [split [string trimleft $slave /] /] 0]
    if {[dict exists $expected_map $cell]} {
        set want [dict get $expected_map $cell]
        if {[get_property OFFSET $seg] != $want} {
            puts "Pinning $cell from [get_property OFFSET $seg] to $want"
            set_property OFFSET $want $seg
        }
        lappend seen $cell
    }
}
foreach cell [dict keys $expected_map] {
    if {[lsearch $seen $cell] < 0} { error "Address segment for $cell not found in microblaze_0/Data" }
}
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces microblaze_0/Data]] {
    puts [format "ADDR %-40s 0x%08X  %s" [get_bd_addr_segs -of_objects $seg] [get_property OFFSET $seg] [get_property RANGE $seg]]
}
foreach {cfg want} {C_USE_DIV 1 C_USE_PCMP_INSTR 1 C_USE_BARREL 1 C_USE_HW_MUL 2 C_DCACHE_USE_WRITEBACK 1 C_USE_MSR_INSTR 1 C_USE_REORDER_INSTR 1} {
    set got [get_property CONFIG.$cfg [get_bd_cells microblaze_0]]
    if {$got != $want} { error "microblaze_0 $cfg is $got, sw/Makefile CPUFLAGS assume $want" }
}
validate_bd_design
save_bd_design

