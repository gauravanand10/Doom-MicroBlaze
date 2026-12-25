# RTL

| File | Module | Description |
|---|---|---|
| `kc705_top.v` | `kc705_top` | KC705 board wrapper around the block design `kc705_system` |
| `kc705_video_system.sv` | `kc705_video_system` | complete scanout pipeline: DDR DMA → async FIFO → line buffers → 3× scaler → palette → YCbCr 4:2:2 → HDMI 720p60 (`INDEXED=1`: 8-bit palette frames) |
| `axi_frame_reader.sv` | `axi_frame_reader` | AXI4 read DMA, INCR bursts ≤ 16 beats, 4 KiB boundary split |
| `async_fifo.sv` | `async_fifo` | dual-clock FIFO, gray-coded pointers, 2048 × 32 in the video path |
| `nearest_neighbor_map.sv` | `nearest_neighbor_map` | integer scaler coordinate map, centred letterbox |
| `palette_lut.sv` | `palette_lut` | 2-bank 256 × 24 palette, vblank-synchronous bank swap |
| `rgb_to_ycbcr422.sv` | `rgb_to_ycbcr422` | RGB888 → BT.601 YCbCr 4:2:2 for the ADV7511 |
| `video_timing.sv` | `video_timing` | 1280×720p60 sync/DE generator (1650 × 750 total) |
| `framebuffer_swap.sv` | `framebuffer_swap` | tear-free bank swap handshake across clock domains |
| `colorbar_rgb.sv` | `colorbar_rgb` | 7-bar test pattern (shown until software enables scanout) |
| `axi_video_ctrl.sv` | `axi_video_ctrl` | AXI4-Lite video registers (swap, scanout enable, palette) |
| `axi_blit_accel.sv` | `axi_blit_accel` | AXI4-Lite-programmed 2D copy DMA (packaged as IP) |
| `irq_or4.v` | `irq_or4` | 4-input interrupt OR |

Parameters and interfaces are documented in [../../docs/HARDWARE.md](../../docs/HARDWARE.md), and the registers in [../../docs/REGISTER_MAP.md](../../docs/REGISTER_MAP.md). `kc705_video_system.sv` and `axi_video_ctrl.sv` are used as Vivado module references, so they stay within the Verilog-2001 subset.
