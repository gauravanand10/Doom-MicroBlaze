# Testbenches

The 12 unit benches run with `sim/run_rtl_sims.sh` (Icarus Verilog 12). The full-frame integration bench, `tb_doom_frame.sv`, runs separately with `sim/run_doom_frame_sim.sh`. Each bench prints a `PASS` line or stops with `$fatal`.

| Bench | Unit under test | What it proves |
|---|---|---|
| `tb_video_timing.sv` | `video_timing` | sync widths, active area, frame/vblank pulses |
| `tb_colorbar_rgb.sv` | `colorbar_rgb` | seven bars |
| `tb_rgb_ycbcr422.sv` | `rgb_to_ycbcr422` | output equals the C reference model (`sw/tests/reference_models.c`) |
| `tb_nearest_neighbor_map.sv` | `nearest_neighbor_map` | 320×200 × 3 centred in 1280×720 |
| `tb_palette_lut.sv` | `palette_lut` | inactive-bank writes, commits only at vblank |
| `tb_async_fifo.sv` | `async_fifo` | data order across unrelated clocks |
| `tb_axi_frame_reader.sv` | `axi_frame_reader` | burst lengths, 4 KiB split |
| `tb_axi_blit_accel.sv` | `axi_blit_accel` | 2D copies, strides, back-to-back, alignment and bus errors |
| `tb_axi_video_ctrl.sv` | `axi_video_ctrl` | AXI-Lite protocol, swap, scanout enable, palette staging and commit |
| `tb_adv7511_i2c.sv` | I2C slave model of PCA9548 + ADV7511 | the 39-transaction HDMI set-up sequence |
| `tb_kc705_video_system.sv` | `kc705_video_system` (`INDEXED=0`) | integrated 32-bit scanout: order, scaling, bars, diagnostics |
| `tb_kc705_video_indexed.sv` | `kc705_video_system` (`INDEXED=1`) | packed 8-bit indices, byte order, palette, scaling |
| `tb_doom_frame.sv` | `kc705_video_system`, production 720p parameters | a real DOOM frame scanned out; capture checked by `tools/hdmi_frame_check.py` (run with `sim/run_doom_frame_sim.sh`) |
