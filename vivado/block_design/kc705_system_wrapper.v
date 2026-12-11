//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2024 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Tool Version: Vivado v.2024.1 (win64) Build 5076996 Wed May 22 18:37:14 MDT 2024
//Date        : Mon Oct 26 10:47:18 2026
//Host        : <build-host> running 64-bit major release  (build 9200)
//Command     : generate_target kc705_system_wrapper.bd
//Design      : kc705_system_wrapper
//Purpose     : IP block netlist
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module kc705_system_wrapper
   (CPU_RESET,
    GPIO_LED_0_LS,
    GPIO_SW,
    HDMI_R_CLK,
    HDMI_R_D,
    HDMI_R_DE,
    HDMI_R_HSYNC,
    HDMI_R_VSYNC,
    IIC_MUX_RESET_B,
    USB_RX,
    USB_TX,
    ddr3_sdram_addr,
    ddr3_sdram_ba,
    ddr3_sdram_cas_n,
    ddr3_sdram_ck_n,
    ddr3_sdram_ck_p,
    ddr3_sdram_cke,
    ddr3_sdram_cs_n,
    ddr3_sdram_dm,
    ddr3_sdram_dq,
    ddr3_sdram_dqs_n,
    ddr3_sdram_dqs_p,
    ddr3_sdram_odt,
    ddr3_sdram_ras_n,
    ddr3_sdram_reset_n,
    ddr3_sdram_we_n,
    iic_main_scl_io,
    iic_main_sda_io,
    sys_diff_clock_clk_n,
    sys_diff_clock_clk_p);
  input CPU_RESET;
  output [0:0]GPIO_LED_0_LS;
  input [4:0]GPIO_SW;
  output HDMI_R_CLK;
  output [15:0]HDMI_R_D;
  output HDMI_R_DE;
  output HDMI_R_HSYNC;
  output HDMI_R_VSYNC;
  output [0:0]IIC_MUX_RESET_B;
  output USB_RX;
  input USB_TX;
  output [13:0]ddr3_sdram_addr;
  output [2:0]ddr3_sdram_ba;
  output ddr3_sdram_cas_n;
  output [0:0]ddr3_sdram_ck_n;
  output [0:0]ddr3_sdram_ck_p;
  output [0:0]ddr3_sdram_cke;
  output [0:0]ddr3_sdram_cs_n;
  output [7:0]ddr3_sdram_dm;
  inout [63:0]ddr3_sdram_dq;
  inout [7:0]ddr3_sdram_dqs_n;
  inout [7:0]ddr3_sdram_dqs_p;
  output [0:0]ddr3_sdram_odt;
  output ddr3_sdram_ras_n;
  output ddr3_sdram_reset_n;
  output ddr3_sdram_we_n;
  inout iic_main_scl_io;
  inout iic_main_sda_io;
  input sys_diff_clock_clk_n;
  input sys_diff_clock_clk_p;

  wire CPU_RESET;
  wire [0:0]GPIO_LED_0_LS;
  wire [4:0]GPIO_SW;
  wire HDMI_R_CLK;
  wire [15:0]HDMI_R_D;
  wire HDMI_R_DE;
  wire HDMI_R_HSYNC;
  wire HDMI_R_VSYNC;
  wire [0:0]IIC_MUX_RESET_B;
  wire USB_RX;
  wire USB_TX;
  wire [13:0]ddr3_sdram_addr;
  wire [2:0]ddr3_sdram_ba;
  wire ddr3_sdram_cas_n;
  wire [0:0]ddr3_sdram_ck_n;
  wire [0:0]ddr3_sdram_ck_p;
  wire [0:0]ddr3_sdram_cke;
  wire [0:0]ddr3_sdram_cs_n;
  wire [7:0]ddr3_sdram_dm;
  wire [63:0]ddr3_sdram_dq;
  wire [7:0]ddr3_sdram_dqs_n;
  wire [7:0]ddr3_sdram_dqs_p;
  wire [0:0]ddr3_sdram_odt;
  wire ddr3_sdram_ras_n;
  wire ddr3_sdram_reset_n;
  wire ddr3_sdram_we_n;
  wire iic_main_scl_i;
  wire iic_main_scl_io;
  wire iic_main_scl_o;
  wire iic_main_scl_t;
  wire iic_main_sda_i;
  wire iic_main_sda_io;
  wire iic_main_sda_o;
  wire iic_main_sda_t;
  wire sys_diff_clock_clk_n;
  wire sys_diff_clock_clk_p;

  IOBUF iic_main_scl_iobuf
       (.I(iic_main_scl_o),
        .IO(iic_main_scl_io),
        .O(iic_main_scl_i),
        .T(iic_main_scl_t));
  IOBUF iic_main_sda_iobuf
       (.I(iic_main_sda_o),
        .IO(iic_main_sda_io),
        .O(iic_main_sda_i),
        .T(iic_main_sda_t));
  kc705_system kc705_system_i
       (.CPU_RESET(CPU_RESET),
        .GPIO_LED_0_LS(GPIO_LED_0_LS),
        .GPIO_SW(GPIO_SW),
        .HDMI_R_CLK(HDMI_R_CLK),
        .HDMI_R_D(HDMI_R_D),
        .HDMI_R_DE(HDMI_R_DE),
        .HDMI_R_HSYNC(HDMI_R_HSYNC),
        .HDMI_R_VSYNC(HDMI_R_VSYNC),
        .IIC_MUX_RESET_B(IIC_MUX_RESET_B),
        .USB_RX(USB_RX),
        .USB_TX(USB_TX),
        .ddr3_sdram_addr(ddr3_sdram_addr),
        .ddr3_sdram_ba(ddr3_sdram_ba),
        .ddr3_sdram_cas_n(ddr3_sdram_cas_n),
        .ddr3_sdram_ck_n(ddr3_sdram_ck_n),
        .ddr3_sdram_ck_p(ddr3_sdram_ck_p),
        .ddr3_sdram_cke(ddr3_sdram_cke),
        .ddr3_sdram_cs_n(ddr3_sdram_cs_n),
        .ddr3_sdram_dm(ddr3_sdram_dm),
        .ddr3_sdram_dq(ddr3_sdram_dq),
        .ddr3_sdram_dqs_n(ddr3_sdram_dqs_n),
        .ddr3_sdram_dqs_p(ddr3_sdram_dqs_p),
        .ddr3_sdram_odt(ddr3_sdram_odt),
        .ddr3_sdram_ras_n(ddr3_sdram_ras_n),
        .ddr3_sdram_reset_n(ddr3_sdram_reset_n),
        .ddr3_sdram_we_n(ddr3_sdram_we_n),
        .iic_main_scl_i(iic_main_scl_i),
        .iic_main_scl_o(iic_main_scl_o),
        .iic_main_scl_t(iic_main_scl_t),
        .iic_main_sda_i(iic_main_sda_i),
        .iic_main_sda_o(iic_main_sda_o),
        .iic_main_sda_t(iic_main_sda_t),
        .sys_diff_clock_clk_n(sys_diff_clock_clk_n),
        .sys_diff_clock_clk_p(sys_diff_clock_clk_p));
endmodule
