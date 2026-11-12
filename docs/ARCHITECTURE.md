# Architecture

This document describes how DOOM runs on the KC705: the hardware system, the clocks and resets, the memory map, and the path a frame takes from DOOM's renderer to the HDMI connector. The module-level RTL is described in [HARDWARE.md](HARDWARE.md) and the firmware in [FIRMWARE.md](FIRMWARE.md).

![System architecture](diagrams/system_architecture.png)

## 1. Design goals

| Goal | How it is met |
|---|---|
| Playable frame rate on a soft CPU | The CPU only renders. Scaling, palette lookup, colour conversion and HDMI formatting are done in RTL. Hot code and data live in single-cycle BRAM. |
| Tear-free output | Double-buffered scanout; the bank and palette flip atomically at vblank. |
| Reproducible build | Every Vivado artefact is generated from Tcl (`hw/tcl/`); nothing is checked in as a binary project. |
| No BSP dependency | The firmware uses fixed, pinned peripheral addresses and its own drivers; the Vivado build aborts if the address map changes. |
| Verifiable without the board | The same firmware source builds for the KC705, for QEMU's MicroBlaze and for x86. RTL benches cover every custom block. |

## 2. Device and board

| Item | Value |
|---|---|
| Board | Xilinx KC705 (board files `xilinx.com:kc705:part0:1.6`, in `hw/board_files/`) |
| FPGA | Kintex-7 **XC7K325T-2FFG900C** |
| Memory | DDR3 SODIMM **MT8JTF12864HZ-1G6**, 1 GiB, 64-bit, DDR3-1600 |
| Video | Analog Devices **ADV7511** HDMI transmitter, I2C via **PCA9548** mux (channel 5) |
| Console | Silicon Labs **CP2103** USB-UART, 115200 8N1 |
| Clock | 200 MHz LVDS oscillator (SYSCLK, pins AD12/AD11) |

## 3. Processor subsystem

MicroBlaze v11 is configured in `hw/tcl/create_bd.tcl` for this workload:

| Parameter | Value | Why |
|---|---|---|
| `C_AREA_OPTIMIZED` | 0 (5-stage) | throughput |
| `C_CACHE_BYTE_SIZE` / `C_DCACHE_BYTE_SIZE` | 32 KiB / 64 KiB | hold the WAD textures and engine working set |
| `C_DCACHE_USE_WRITEBACK` | 1 | rendering is write-heavy |
| `C_ICACHE_LINE_LEN` / `C_DCACHE_LINE_LEN` | 8 words | fewer, longer DDR bursts |
| `C_USE_BRANCH_TARGET_CACHE` | 1 | tight render loops |
| `C_USE_HW_MUL` | 2 (MUL64) | `FixedMul` becomes one `mulh` |
| `C_USE_DIV` | 1 | `FixedDiv`, angle maths |
| `C_USE_BARREL`, `C_USE_PCMP_INSTR`, `C_USE_REORDER_INSTR` | 1 | shifts, `clz`, `swapb/swaph` emitted by GCC |
| `C_USE_MSR_INSTR` | 1 | cache enable/disable in start-up |
| `C_ILL_OPCODE_EXCEPTION` | 1 | CPU/compiler mismatches are reported on the UART |
| `C_USE_FPU` | 0 | DOOM is fixed-point |
| Local memory | 128 KiB LMB BRAM | draw buffer, renderer, stack |

The compiler flags in `sw/Makefile` mirror this configuration (`-mcpu=v9.6 -mxl-barrel-shift -mxl-pattern-compare -mno-xl-soft-mul -mxl-multiply-high -mno-xl-soft-div`). `create_bd.tcl` checks the generated CPU parameters and aborts the build if they ever drift from these.

## 4. Interconnect

```text
MicroBlaze M_AXI_DC ─┐
MicroBlaze M_AXI_IC ─┼─► AXI SmartConnect (100 → 200 MHz, 32 → 512-bit) ─► MIG S_AXI ─► DDR3
video scanout M_AXI ─┤
blitter M_AXI ───────┘
MicroBlaze M_AXI_DP ───► AXI4-Lite interconnect ─► UART, IIC, Timer, GPIO×2, INTC, video ctrl, blitter regs
```

The scanout DMA reads 16,000 words per frame, about 3.8 MB/s at 60 Hz. That's a negligible share of DDR3-1600 bandwidth, so the CPU's cache refills see almost no contention.

## 5. Clocks and resets

![Clocks and resets](diagrams/clocking_resets.png)

| Clock | Frequency | Source | Used by |
|---|---|---|---|
| SYSCLK | 200 MHz | board oscillator | MIG input and reference clock |
| `clk_pll_i` (`ui_clk`) | 200 MHz | MIG | MIG user interface, SmartConnect manager side |
| `mmcm_clkout0` (`ui_addn_clk_0`) | 100 MHz | MIG MMCM | MicroBlaze, AXI-Lite peripherals, scanout DMA, blitter |
| `clk_out1_…_clk_wiz_hdmi` | 74.25 MHz | Clocking Wizard (MMCM) | pixel pipeline, `HDMI_R_CLK` |

The reset sequence was built so the video path can never run on an uncalibrated memory or an unlocked clock:

1. The pixel MMCM is held in reset until the MIG MMCM locks.
2. `rst_video_mem` (100 MHz scanout side) releases only after the MIG MMCM has locked **and** `init_calib_complete` is high.
3. `rst_video` (pixel side) releases only after the pixel MMCM has locked **and** `init_calib_complete` is high.
4. All four `proc_sys_reset` blocks have their input polarities pinned (`C_EXT_RESET_HIGH = C_AUX_RESET_HIGH = 0`), and the build checks the values.

Clock-domain crossings between 100 MHz and 74.25 MHz are all synchronised in RTL: an async FIFO, toggle handshakes, and 2-flop synchronisers. They're constrained with `set_max_delay -datapath_only 10` in `hw/constraints/kc705_top.xdc`. Post-route timing: **WNS +0.177 ns, WHS +0.041 ns, all constraints met.**

## 6. Memory map

![Memory map](diagrams/memory_map.png)

| Region | Address | Size | Contents |
|---|---|---|---|
| LMB BRAM | `0x0000_0000` | 128 KiB | vectors, `r_draw.o` + `m_fixed.o` code (4.6 KiB), renderer data, `I_VideoBuffer` (64,000 B), stack (24 KiB) |
| DDR3 scanout bank 0 / 1 | `0x8010_0000` / `0x8014_0000` | 64,000 B each | 8-bit indexed frames read by the video DMA |
| DDR3 program | `0x8020_0000` | ≤ 14 MiB | `.text`, `.rodata` (incl. 4.2 MiB WAD), `.data`, `.bss` |
| DDR3 heap | `0x8100_0000` | 128 MiB | DOOM zone (32 MiB), RAM file system |
| External WAD (optional) | `0xB000_0000` | ≤ 96 MiB | `doom.wad` / `doom2.wad` loaded by `scripts\load_wad.bat` |

Peripheral addresses are listed in [REGISTER_MAP.md](REGISTER_MAP.md).

## 7. Video pipeline

![Frame pipeline](diagrams/frame_pipeline.png)

| Stage | Detail |
|---|---|
| Frame format | 320×200, 8-bit palette index per pixel, 4 pixels per little-endian 32-bit word (pixel *x* in byte *x* mod 4), 16,000 words per frame |
| DMA | `axi_frame_reader`: INCR bursts of up to 16 beats, split at 4 KiB, back-pressured by the FIFO |
| Clock crossing | `async_fifo`: 2048 × 32, gray-coded pointers |
| Line store | two 80-word line buffers (ping-pong), filled in the pixel domain |
| Scaling | `nearest_neighbor_map`: 3× in both axes, 960×600 centred in 1280×720 (160 px left/right, 60 px top/bottom borders) |
| Palette | `palette_lut`: 256 × 24-bit, two banks; the CPU writes the inactive bank, and a commit swaps banks at `vblank_start` |
| Colour space | `rgb_to_ycbcr422`: BT.601 studio range, integer coefficients; outputs `{Cb,Y0}`, `{Cr,Y1}` |
| Timing | `video_timing`: CEA-861 1280×720p60, H 1280+110+40+220 = 1650, V 720+5+5+20 = 750, 74.25 MHz → 60.00 Hz |
| Transmitter | ADV7511: 16-bit YCbCr 4:2:2, separate syncs; its CSC outputs full-range RGB in HDMI mode |
| Start-up | colour bars until the firmware sets `scanout_enable` (CTRL bit 2) |

## 8. Firmware structure (summary)

```text
start.S  →  mb_runtime_init (BSS, caches, MSR.EE)  →  main
  ├─ console (UART Lite), timer (AXI Timer), wad (embedded/external, memory-mapped)
  ├─ video_init (clear banks), input_init, adv7511_init (PCA9548 → ADV7511, 38 registers)
  └─ doomgeneric_Create → loop doomgeneric_Tick
        DG_DrawFrame → video_present: copy LMB → DDR bank, flush, palette, swap request
        DG_GetKey    → input_poll: buttons + UART keyboard with auto-release
        DG_GetTicksMs→ AXI Timer
```

The details are in [FIRMWARE.md](FIRMWARE.md).
