# Register Map

All peripherals are AXI4-Lite, 32-bit, little-endian, word-aligned. `hw/tcl/create_bd.tcl` pins the base addresses, and the build aborts if Vivado assigns different ones. `sw/platform/board.h` holds the same values.

| Base | Peripheral | IP |
|---|---|---|
| `0x4000_0000` | GPIO buttons (5 inputs: bit0 C, 1 N, 2 S, 3 W, 4 E) | AXI GPIO |
| `0x4001_0000` | GPIO LED 0 | AXI GPIO |
| `0x4060_0000` | UART Lite, 115200 8N1 | AXI UART Lite |
| `0x4080_0000` | I2C controller (PCA9548 at 0x74, ADV7511 at 0x39) | AXI IIC |
| `0x4120_0000` | interrupt controller | AXI INTC |
| `0x41C0_0000` | timer 0, free-running time base | AXI Timer |
| `0x44A0_0000` | 2D blitter | custom (`axi_blit_accel.sv`) |
| `0x44A1_0000` | video control | custom (`axi_video_ctrl.sv`) |
| `0x8000_0000` | DDR3, 1 GiB | MIG 7-series |

## Video control: `0x44A1_0000` (`axi_video_ctrl.sv`)

| Offset | Name | Access | Bits |
|---:|---|---|---|
| `0x00` | CTRL | R/W | bit0 SWAP (write 1: request a bank swap at the next vblank; ignored while busy) · bit1 PALETTE_ENABLE · bit2 **SCANOUT_ENABLE** (0 = colour bars, 1 = framebuffer) |
| `0x04` | STATUS | R | bit0 SWAP_BUSY · bit1 DISPLAY_BANK · bit2 PALETTE_BUSY |
| `0x08` | RENDER_BASE | R | DDR address of the bank **not** being displayed (`0x8010_0000` or `0x8014_0000`) |
| `0x0C` | PALETTE_COMMIT | W | bit0: make the inactive palette bank visible at the next vblank (ignored while busy) |
| `0x14` | PALETTE_ADDR | R/W | entry index 0–255 |
| `0x18` | PALETTE_RGB | R/W | staged colour `0x00RRGGBB` |
| `0x20` | PALETTE_WRITE | W | bit0: write the staged entry into the inactive bank |

Firmware sequence per frame (`sw/platform/video.c`):

```c
while (STATUS & SWAP_BUSY) ;                 // previous swap taken at vblank?
dst = RENDER_BASE;                           // back bank
memcpy(dst, I_VideoBuffer, 64000); flush(dst);
if (palette_changed) {                        // only on damage/pickup flashes
    while (STATUS & PALETTE_BUSY) ;
    for (i = 0; i < 256; i++) { PALETTE_ADDR = i; PALETTE_RGB = rgb[i]; PALETTE_WRITE = 1; }
    PALETTE_COMMIT = 1;
}
CTRL = SCANOUT_ENABLE | PALETTE_ENABLE | SWAP;   // returns immediately
```

## 2D blitter: `0x44A0_0000` (`axi_blit_accel.sv`)

The blitter is a correctness-first 2D copy engine for 32-bit pixels, doing one AXI beat per pixel. The DOOM firmware doesn't use it, because DOOM's frame lives in LMB, which only the CPU can reach. It remains available for other applications.

| Offset | Name | Access | Meaning |
|---:|---|---|---|
| `0x00` | CTRL | W | bit0 START · bit1 IRQ acknowledge |
| `0x04` | STATUS | R | bit0 BUSY · bit1 DONE · bit2 ERROR |
| `0x08` | SRC | W | source byte address |
| `0x0C` | DST | W | destination byte address |
| `0x10` | WIDTH | W | pixels per row |
| `0x14` | HEIGHT | W | rows |
| `0x18` | SRC_STRIDE | W | source row stride (bytes) |
| `0x1C` | DST_STRIDE | W | destination row stride (bytes) |
| `0x20` | IRQ_ENABLE | R/W | bit0 completion/error interrupt |

The engine rejects zero sizes, unaligned addresses and strides, and rows longer than their stride.

## AXI IIC usage (`sw/platform/adv7511.c`)

The driver runs the controller in dynamic mode with polling:

- **Write:** `TX_FIFO ← 0x100 | addr<<1`, then data bytes, the last one ORed with `0x200` (STOP).
- **Read with repeated start:** `0x100 | addr<<1`, then `reg`, then `0x100 | addr<<1 | 1`, then `0x200 | count`.
- A read succeeds when the RX FIFO holds data once the bus is idle. The controller's NACK of the last byte also sets ISR bit 1, so that flag can't be used to detect failure.

## ADV7511 configuration

The 38 register writes (`sw/platform/adv7511_regs.h`) set: power-up, the fixed register values required by the programming guide, input ID 1 (16-bit YCbCr 4:2:2, separate syncs), 8-bit style-1 input, right-justified, 16:9, a CSC from BT.601 limited-range YCbCr to full-range RGB, and HDMI mode. The RTL bench `tb_adv7511_i2c` and the driver unit test both check this exact sequence.
