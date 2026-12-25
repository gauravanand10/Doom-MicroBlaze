# KC705 platform layer

| File | Role |
|---|---|
| `start.S` | exception vectors at 0x0, `_start`: stack, small-data anchors, runtime init, `main` |
| `link.ld.in` | linker script template: LMB (vectors, renderer code/data, draw buffer, stack) and DDR (program, heap) |
| `board.h` | board addresses (`BOARD_KC705` / `BOARD_QEMU`), register helpers |
| `mb_cpu.h` | MicroBlaze cache maintenance (`wic`, `wdc`, `wdc.flush`, `wdc.clear`) and MSR access |
| `runtime.c` | C runtime: BSS, caches, `MSR.EE`, heap, newlib syscalls, RAM file system, fatal-trap report, stack high-water mark |
| `main.c` | boot, play/benchmark selection, DOOM arguments, `DG_*` callbacks, FPS reporting, LMB draw buffer |
| `video.c` | frame present: LMB → DDR bank copy, cache flush, palette upload, non-blocking swap; QEMU checksums; screenshot dump |
| `adv7511.c` | AXI IIC dynamic-mode driver; PCA9548 + ADV7511 bring-up, hot-plug service, diagnostics, I2C scan |
| `adv7511_regs.h` | the 38-entry ADV7511 configuration table |
| `input.c` | KC705 buttons and UART keyboard (WASD, arrows, auto-release, screenshot/HDMI keys) |
| `wad.c` | embedded or DDR-loaded WAD, game-version detection from DEMO1, memory-mapped WAD class |
| `wad_blob.S` | `.incbin` of the WAD into the ELF |
| `console.c` | UART Lite (KC705) / 16550 (QEMU) console and `printf` |
| `timer.c` | AXI Timer 0 free-running time base (ms / µs) |
| `crc32.c`, `crc32.h` | frame checksums shared with the host build |
| `platform.h` | interfaces between the modules |
