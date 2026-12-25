# Verification

The design was verified in layers, from single RTL modules up to the full game on emulated hardware. That made the first board run a confirmation rather than a debugging session. Everything below can be rerun on Linux with:

```sh
sim/verify_all.sh
```

Requirements: `iverilog`, `verilator`, `qemu-system-microblazeel`, `gcc-multilib`, `python3-pil`, and the MicroBlaze GCC from `tools/build_mb_toolchain.sh` on `PATH`. The outputs land in [`docs/evidence/`](evidence/).

```mermaid
flowchart LR
  A[RTL unit benches<br/>12 x Icarus] --> D[Board]
  B[Driver unit test<br/>firmware vs device models] --> D
  C[MicroBlaze ELF in QEMU<br/>vs x86 build, 5,065 frames] --> E[720p RTL frame test<br/>921,600 HDMI words]
  E --> D
  F[Vivado 2024.1<br/>timing met] --> D
```

## 1. RTL testbenches (`sim/run_rtl_sims.sh`)

| Bench | Checks | Result |
|---|---|---|
| `tb_video_timing` | sync widths, active area, frame and vblank pulses | PASS |
| `tb_colorbar_rgb` | seven bars | PASS |
| `tb_rgb_ycbcr422` | 8 vectors against the C reference model | PASS |
| `tb_nearest_neighbor_map` | 320×200 ×3 centred in 1280×720 | PASS |
| `tb_palette_lut` | inactive-bank writes, vblank-safe commits | PASS |
| `tb_async_fifo` | ordering across clocks | PASS |
| `tb_axi_frame_reader` | burst sizes, 4 KiB split | PASS |
| `tb_axi_blit_accel` | 2D copy, padding, back-to-back, alignment and bus errors | PASS |
| `tb_axi_video_ctrl` | AXI-Lite swap, status, scanout enable, palette write and commit | PASS |
| `tb_adv7511_i2c` | PCA9548 select + 38 ADV7511 writes through an I2C slave model | PASS |
| `tb_kc705_video_system` | integrated 32-bit scanout: row order, scaling, bars, diagnostics | PASS |
| `tb_kc705_video_indexed` | integrated 8-bit scanout: packed indices, byte order, palette, scaling | PASS |

`verilator --lint-only` reports no errors on the video RTL.

## 2. Firmware drivers against device models (`sim/run_driver_test.sh`)

The KC705-only drivers (`video.c`, `adv7511.c`, `input.c`) are compiled for the host with MMIO redirected to behavioural models of the video control block and of the AXI IIC controller with a PCA9548 and an ADV7511.

| Checked | Result |
|---|---|
| colour bars until the first frame; bank and palette committed together; no read of the render base while a swap is pending | PASS |
| I2C write sequence identical to the RTL bench vectors (39 transactions) | PASS |
| reads succeed although the controller flags the end-of-read NACK (a bug found on the board and fixed) | PASS |
| hot-plug re-initialisation | PASS |
| buttons, ANSI arrow keys, auto-release | PASS |

## 3. MicroBlaze firmware vs x86, frame by frame

The KC705 firmware source is built for QEMU's little-endian MicroBlaze (`BOARD=qemu`; only the address header differs) and for x86. Both run `-timedemo demo1` with a virtual clock and print a CRC-32 of every frame and palette.

```
reference frames: 5065  target frames: 5065  compared: 5065  mismatches: 0
IDENTICAL: every frame image and palette checksum matches
```

Getting there exposed two sources of non-determinism in the engine, both fixed for verification builds:
- Vanilla DOOM's renderer reads slightly past the end of some lumps. The x86 build now maps the WAD the same way the firmware does, so both read the same bytes.
- Chocolate Doom's intercepts-overrun emulation writes a raw pointer value into game state. Verification builds use a constant (`DG_DETERMINISTIC_POINTERS`).

## 4. A real frame through the 720p RTL (`sim/run_doom_frame_sim.sh`)

Frame 1000 of the demo, rendered by the MicroBlaze build, is placed in a DDR model and scanned out by the production `kc705_video_system` at 100 MHz / 74.25 MHz. One full 1280×720 frame of `HDMI_R_D` is captured and compared with a bit-exact Python model of the pipeline:

```
captured words: 921600  expected: 921600  mismatches: 0
```

| MicroBlaze frame (320×200) | RTL HDMI capture, decoded (1280×720) |
|:-:|:-:|
| <img src="../screenshots/verification/microblaze_frame01000_source.png" width="320"/> | <img src="evidence/hdmi_720p_decoded_frame_01000.png" width="480"/> |

## 5. Timing estimate (QEMU instruction counting)

`FRAME_LOG=0` builds do exactly the KC705's per-frame work. Running with `-icount shift=0` gives **1.79 M instructions per frame**, which predicted 28–37 FPS at 100 MHz. The board measured 47.6 FPS (see [PERFORMANCE.md](PERFORMANCE.md)).

## 6. Implementation and board

| Step | Result |
|---|---|
| Vivado 2024.1 synthesis + implementation | all constraints met: WNS +0.177 ns, WHS +0.041 ns |
| FPGA configuration, MicroBlaze boot, DDR3 calibration, WAD load | working |
| ADV7511 | rev 0x14, 38/38 registers acknowledged, HPD detected |
| DOOM timedemo | 47.6 FPS |

## Evidence files

| File | Content |
|---|---|
| `evidence/rtl_regression.txt` | RTL bench results |
| `evidence/driver_test.txt` | driver unit test output |
| `evidence/frame_compare.txt` | MicroBlaze vs x86 comparison |
| `evidence/host_x86_frames.log` | 5,065 x86 frame CRCs |
| `evidence/qemu_microblaze_uart.log` | MicroBlaze UART log with the same CRCs |
| `evidence/qemu_icount_timing.txt` | instruction-count timing run |
| `evidence/doom_frame_rtl.txt` | 720p RTL frame check |
| `evidence/hdmi_720p_decoded_frame_01000.png` | decoded RTL capture |
