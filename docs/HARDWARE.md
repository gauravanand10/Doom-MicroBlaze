# Hardware Design

This document covers the custom RTL in [`hw/rtl/`](../hw/rtl/), the block design built by [`hw/tcl/create_bd.tcl`](../hw/tcl/create_bd.tcl), and the board constraints. The system-level picture is in [ARCHITECTURE.md](ARCHITECTURE.md).

## Top level

`kc705_top.v` is a thin wrapper that connects the KC705 pins to the generated block design `kc705_system`:

| Port group | KC705 pins | Standard |
|---|---|---|
| `SYSCLK_P/N` | AD12 / AD11 | LVDS, 200 MHz |
| `HDMI_R_D[15:0]`, `HDMI_R_CLK/HSYNC/VSYNC/DE` | ADV7511 parallel bus (B23 … L18, K18, J18, H20, H17) | LVCMOS25 |
| `IIC_SDA_MAIN`, `IIC_SCL_MAIN`, `IIC_MUX_RESET_B` | L21, K21, P23 | LVCMOS25 |
| `USB_TX` → FPGA, `USB_RX` ← FPGA | M19, K24 | LVCMOS25 |
| `GPIO_SW_C/N/S/W/E`, `CPU_RESET`, `GPIO_LED_0_LS` | G12, AA12, AB12, AC6, AG5, AB7, AB8 | LVCMOS25/15 |
| `ddr3_sdram_*` | from the KC705 1.6 MIG preset (`hw/board_files/kc705/1.6/mig.prj`) | SSTL15 |

All 34 explicit pin assignments were cross-checked against the official KC705 master XDC (XTP132), and all 114 DDR pins against the MIG preset.

## Custom RTL modules

| File | Module | Purpose | Key parameters |
|---|---|---|---|
| `kc705_video_system.sv` | `kc705_video_system` | complete scanout pipeline: DMA, CDC FIFO, line buffers, scaler, palette, colour bars, YCbCr, HDMI timing | `FRAME_BASE=0x8010_0000`, `FRAMEBUFFER_SPACING=0x4_0000`, `INDEXED=1`, `SOURCE_WIDTH=320`, `SOURCE_HEIGHT=200`, `SCALE=3`, `OUT_W=1280`, `OUT_H=720`, `H_FRONT=110`, `H_SYNC=40`, `H_BACK=220`, `V_FRONT=5`, `V_SYNC=5`, `V_BACK=20` |
| `axi_frame_reader.sv` | `axi_frame_reader` | AXI4 read DMA: aligned INCR bursts, split at 4 KiB, back-pressured by the FIFO | `MAX_BURST_WORDS=16` |
| `async_fifo.sv` | `async_fifo` | dual-clock FIFO with gray-coded pointers and sticky overflow/underflow flags | `DATA_W=32`, `ADDR_W=11` (2048 entries) |
| `nearest_neighbor_map.sv` | `nearest_neighbor_map` | output (x,y) → source (x,y) for integer scaling, centred | `SRC_W`, `SRC_H`, `SCALE`, `OUT_W`, `OUT_H` |
| `palette_lut.sv` | `palette_lut` | 2-bank 256 × 24-bit palette; writes go to the inactive bank, banks swap at vblank | — |
| `rgb_to_ycbcr422.sv` | `rgb_to_ycbcr422` | RGB888 → BT.601 studio-range YCbCr 4:2:2, one pixel of latency; `{Cb,Y0}`, `{Cr,Y1}` | — |
| `video_timing.sv` | `video_timing` | sync, data-enable, active x/y, frame start, vblank start | `H_ACTIVE=1280`, `V_ACTIVE=720`, porches as above |
| `framebuffer_swap.sv` | `framebuffer_swap` | CPU-domain swap request → pixel-domain bank flip at `vblank_start` → busy cleared | — |
| `colorbar_rgb.sv` | `colorbar_rgb` | 7-bar test pattern shown until software enables scanout | `H_ACTIVE` |
| `axi_video_ctrl.sv` | `axi_video_ctrl` | AXI4-Lite registers: swap, scanout enable, palette staging/write/commit, status | — |
| `axi_blit_accel.sv` | `axi_blit_accel` | AXI4-Lite-programmed 2D copy DMA for 32-bit pixels (packaged as IP) | — |
| `irq_or4.v` | `irq_or4` | ORs four level interrupts into one INTC input | — |
| `kc705_top.v` | `kc705_top` | board wrapper | — |

### `kc705_video_system` in detail

```text
 mem_clk 100 MHz                                │ pix_clk 74.25 MHz
                                                │
 base = display_bank ? FRAME_BASE+SPACING :     │   video_timing ──► x, y, de, hsync, vsync, vblank_start
        FRAME_BASE                              │        │
 axi_frame_reader ──► async_fifo (2048×32) ─────┼─► line0/line1 (80 words each, ping-pong fill)
   16-beat bursts      gray pointers            │        │  nearest_neighbor_map: src_x = (x-160)/3, src_y = (y-60)/3
                                                │        ▼
 framebuffer_swap ◄── frame_swap_request        │   word = line[src_x >> 2]; index = word >> (8 * src_x[1:0])
 palette_lut cfg ◄── palette_we/addr/rgb/commit │        ▼
                                                │   palette_lut (registered read) ──► RGB888
                                                │        ▼                       colorbar_rgb (when scanout off)
                                                │   rgb_to_ycbcr422 ──► HDMI_R_D[15:0], HSYNC, VSYNC, DE; HDMI_R_CLK = pix_clk
```

Design points:
- **Indexed format.** With `INDEXED=1` a frame is 16,000 words instead of 64,000. The CPU copies 64 KB instead of converting and copying 256 KB, and DDR traffic drops 4×.
- **Line buffering.** One line is shown three times (3× vertical scaling) while the other buffer fills, so the DMA only needs 80 words per source line.
- **Tear-free updates.** The bank and palette are applied only at `vblank_start`, and the status register lets software wait for the swap to complete.
- **Diagnostics.** `dma_error` (AXI error or burst-length mismatch) and `fifo_error` (sticky overflow/underflow) go to the interrupt controller.
- **`INDEXED=0`** keeps the original 32-bit `0x00RRGGBB` mode, still covered by `tb_kc705_video_system`.

## Block design (`hw/tcl/create_bd.tcl`)

<p align="center"><a href="../vivado/block_design/kc705_system.png"><img src="../vivado/block_design/kc705_system.png" alt="Vivado block design" width="100%"/></a></p>

| Instance | IP | Notes |
|---|---|---|
| `mig_7series_0` | MIG 7-series 4.2 | KC705 preset `mig.prj`, 1 extra UI clock (100 MHz) |
| `microblaze_0` | MicroBlaze 11.0 | configuration in [ARCHITECTURE.md §3](ARCHITECTURE.md#3-processor-subsystem) |
| `axi_smc` | SmartConnect | 4 managers (CPU D/I, scanout, blitter) → MIG |
| `microblaze_0_axi_periph` | AXI Interconnect | AXI4-Lite peripherals |
| `axi_uartlite_0`, `axi_iic_0`, `axi_timer_0`, `axi_gpio_buttons`, `axi_gpio_led`, `microblaze_0_axi_intc` | Xilinx AXI IP | standard peripherals |
| `video_out_0` | module reference `kc705_video_system` | scanout pipeline |
| `axi_video_ctrl_0` | module reference `axi_video_ctrl` | video registers |
| `axi_blit_accel_0` | packaged IP `kc705doom:user:axi_blit_accel:1.0` | blitter |
| `clk_wiz_hdmi` | Clocking Wizard 6.0 | 100 → 74.25 MHz, reset while the MIG MMCM is unlocked |
| `rst_mig_7series_0_100M/200M`, `rst_video`, `rst_video_mem` | Processor System Reset | see [ARCHITECTURE.md §5](ARCHITECTURE.md#5-clocks-and-resets) |

Checks built into the Tcl (the build aborts on failure):
- peripheral base addresses equal the ones the firmware uses;
- MicroBlaze options equal the ones the compiler flags assume;
- reset-controller input polarities are active low.

## Constraints (`hw/constraints/kc705_top.xdc`)

- pin locations and I/O standards for every top-level port;
- the forwarded pixel clock `hdmi_pix_clk` on `HDMI_R_CLK`, generated 1:1 from the Clocking Wizard output;
- ADV7511 input timing: `set_output_delay -max 1.8 / -min -1.3` on the video bus;
- asynchronous 100 MHz ↔ 74.25 MHz paths: `set_max_delay -datapath_only 10`;
- the 200 MHz input clock itself is created by the MIG IP constraints, not redefined here.

## Implementation results

Reports: [`vivado/reports/`](../vivado/reports/) (Vivado 2024.1, routed design).

### Timing

| Check | Result |
|---|---|
| Setup | WNS **+0.177 ns**, TNS 0, 0 failing of 134,670 endpoints |
| Hold | WHS **+0.041 ns**, THS 0 |
| Pulse width | WPWS +0.062 ns |
| Verdict | **All user specified timing constraints are met** |
| DRC | only MIG's standard `PLCK-23` clock-placement warning |
| Clock-domain crossings | reviewed in [`vivado/README.md`](../vivado/README.md#clock-domain-crossing-review-reportscdcrpt) |

<p align="center"><img src="../vivado/images/04_implemented_device_timing.png" alt="Implemented design and timing summary" width="100%"/></p>

### Device utilization (XC7K325T)

| Resource | Used | Available | % |
|---|---:|---:|---:|
| LUTs (total) | 26,463 | 203,800 | 13.0 |
| · LUT as logic | 20,003 | 203,800 | 9.8 |
| · LUT as distributed RAM | 5,442 | 64,000 | 8.5 |
| · LUT as shift register | 1,018 | 64,000 | 1.6 |
| Flip-flops | 28,179 | 407,600 | 6.9 |
| Block RAM (RAMB36) | 62 | 445 | 13.9 |
| DSP48E1 | 4 | 840 | 0.5 |
| MMCM / PLL | 3 / 1 | 10 / 10 | 30 / 10 |
| I/O | 148 | 500 | 29.6 |

### Utilization by block

| Block | LUTs | FFs | RAMB36 | DSP | Notes |
|---|---:|---:|---:|---:|---|
| `mig_7series_0` | 11,386 | 8,990 | 0 | 0 | DDR3 controller + PHY |
| `axi_smc` | 9,128 | 14,332 | 0 | 0 | SmartConnect: 4 managers, 100→200 MHz, 32→512-bit |
| `microblaze_0` | 2,534 | 2,357 | 28 | 4 | CPU + 32 KiB I-cache + 64 KiB D-cache |
| `microblaze_0_local_memory` | 31 | 14 | 32 | 0 | 128 KiB LMB BRAM |
| **`video_out_0`** (kc705_video_system) | **1,410** | **406** | **2** | 0 | custom scanout pipeline |
| **`axi_blit_accel_0`** | **516** | **529** | 0 | 0 | custom blitter |
| **`axi_video_ctrl_0`** | **87** | **155** | 0 | 0 | custom video registers |
| `axi_iic_0` | 380 | 374 | 0 | 0 | |
| `axi_timer_0` | 289 | 241 | 0 | 0 | |
| `microblaze_0_axi_periph` | 243 | 130 | 0 | 0 | AXI-Lite interconnect |
| `microblaze_0_axi_intc` | 135 | 184 | 0 | 0 | |
| `mdm_1` | 93 | 110 | 0 | 0 | debug module |
| `axi_uartlite_0` | 90 | 107 | 0 | 0 | |
| GPIO, resets, glue | 145 | 250 | 0 | 0 | |

The whole custom video path (DMA, FIFO, line buffers, scaler, palette, colour conversion, timing, registers) uses about **1,500 LUTs and 2 BRAMs**. The DDR3 controller and the interconnect make up 77 % of the design. The XC7K325T is 87 % free, which leaves plenty of room for future hardware acceleration.

### Power (vectorless estimate)

| Component | W |
|---|---:|
| I/O (DDR3 + HDMI bus) | 1.054 |
| PHASER (DDR3 PHY) | 0.661 |
| MMCM ×3 | 0.332 |
| Clocks | 0.235 |
| Signals | 0.160 |
| PLL | 0.133 |
| Block RAM | 0.129 |
| Slice logic | 0.098 |
| Static | 0.182 |
| **Total on-chip** | **2.991** (junction 30.3 °C) |

### Outputs

`release/kc705_doom.bit` (11.4 MB) and `release/kc705_doom.xsa`. Rebuild with `scripts\build_hw.bat`.
