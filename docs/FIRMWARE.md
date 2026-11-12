# Firmware

The firmware is bare-metal C for MicroBlaze: [doomgeneric](https://github.com/ozkl/doomgeneric) plus a KC705 platform layer written for this project. It needs **no Vitis BSP and no XSA**. Every hardware access goes through fixed addresses that the Vivado build pins and checks.

## Source layout

| Path | What it is |
|---|---|
| `sw/engine/` | doomgeneric at commit `e257a09` (GPL-2.0). Local changes are `#ifdef`-guarded and listed in `KC705_PATCHES.diff`. |
| `sw/platform/start.S` | exception vectors, stack, small-data anchors, calls `mb_runtime_init` then `main` |
| `sw/platform/link.ld.in` | linker script template (preprocessed with `board.h`) |
| `sw/platform/runtime.c` | BSS clear, cache init, stack painting, `_sbrk`, newlib syscalls, RAM file system, fatal-trap reporter |
| `sw/platform/main.c` | boot banner, mode selection (play / benchmark), DOOM arguments, the `DG_*` glue, FPS reporting |
| `sw/platform/video.c` | frame presentation (KC705 registers or QEMU checksums), screenshot dump |
| `sw/platform/adv7511.c` | AXI IIC dynamic-mode driver, PCA9548 + ADV7511 bring-up, hot-plug service, diagnostics |
| `sw/platform/input.c` | push buttons and UART keyboard (ANSI arrows, auto-release) |
| `sw/platform/wad.c` | WAD discovery (embedded or loaded into DDR), memory-mapped `wad_file_class` |
| `sw/platform/console.c` | UART Lite / 16550 console, `printf` |
| `sw/platform/timer.c` | AXI Timer 0 as a free-running ms/µs time base |
| `sw/platform/board.h` | per-board addresses (`BOARD_KC705`, `BOARD_QEMU`) |
| `sw/platform/mb_cpu.h` | cache maintenance and MSR helpers (`wic`, `wdc.flush`, `msrset`) |
| `sw/host/` | x86 build of the same engine, the reference for frame-exact comparison |

## Boot sequence

1. **`start.S`**: the reset vector jumps to `_start`, which disables caches and interrupts, then sets up `r1` (stack in LMB), `r13` and `r2`.
2. **`mb_runtime_init`**: clears `.sbss`, `.lmb_bss` and `.bss`, paints the stack, invalidates both caches, enables them, and sets `MSR.EE` so illegal-opcode exceptions are reported.
3. **`main`**:
   - prints the banner;
   - installs the WAD (detects `doom1/doom/doom2.wad` and the demo version for `-gameversion`);
   - clears both scanout banks;
   - configures the ADV7511;
   - waits 2 s for **b**/**p** (or the centre button);
   - calls `doomgeneric_Create` with `-iwad … -mb 32 -nogui [-gameversion 1.8] [-timedemo demo1]`.
4. **Main loop**: `doomgeneric_Tick()` runs forever. Every 5 s it prints `FPS x.y` and checks the HDMI hot-plug state.

## Speed techniques

| Technique | Where | Effect |
|---|---|---|
| 8-bit present path (`DG_DIRECT_INDEXED`) | `engine/i_video.c` patch, `video.c` | no per-pixel RGB conversion, 64 KB copy instead of 256 KB |
| draw buffer in LMB (`DG_PLATFORM_VIDEOBUFFER`) | `engine/i_video.c` patch, `main.c` | every column/span write takes 1 cycle; vertical writes don't thrash the D-cache |
| renderer code and data in LMB | `link.ld.in` `.lmb_text`, `.lmb_data`, `.lmb_bss` | `R_DrawColumn`, `R_DrawSpan`, `FixedMul/Div` and `dc_*`/`ds_*` never miss |
| CPU features | `Makefile` `CPUFLAGS` | `mulh` for `FixedMul`, `idiv`, barrel shifts, `clz` |
| non-blocking swap | `video.c` | the CPU never waits for vblank unless it is a full frame ahead |
| memory-mapped WAD | `wad.c` | `W_CacheLumpNum` returns pointers into the WAD; no lump copies |
| 32 MiB zone | `-mb 32` | no cache purging during play |

## Engine patches (`sw/engine/KC705_PATCHES.diff`)

| Macro | File | Change |
|---|---|---|
| `DG_DIRECT_INDEXED` | `i_video.c`, `doomgeneric.c` | `I_FinishUpdate` calls `DG_DrawFrame` directly with the 8-bit buffer; no 32-bit screen buffer is allocated |
| `DG_PLATFORM_VIDEOBUFFER` | `i_video.c`, `doomgeneric.h` | `I_VideoBuffer` comes from `DG_PlatformVideoBuffer()` (LMB) |
| `DG_DETERMINISTIC_POINTERS` | `p_maputl.c` | verification builds only: the intercepts-overrun emulation writes a constant instead of a raw pointer |

## Build variants

| Command (in `sw/`) | Output | Use |
|---|---|---|
| `make` | `build/kc705/doom_kc705.elf` | play on the board |
| `make BENCH=1` | `build/kc705_bench/doom_kc705_bench.elf` | boots straight into `-timedemo demo1` |
| `make WAD_EMBED=0` | `build/kc705_extwad/…` | use a WAD loaded into DDR (`scripts\load_wad.bat`) |
| `make BOARD=qemu` | `build/qemu/doom_qemu.elf` | run in `qemu-system-microblazeel -M petalogix-ml605` |
| `make BOARD=qemu BENCH=1 VTIME=1` | bit-reproducible run with per-frame CRCs | verification against x86 |
| `make BOARD=qemu BENCH=1 FRAME_LOG=0` | KC705-equivalent per-frame work | instruction-count timing |
| `make host` | `build/host/doom_host` | x86 reference |

Toolchain: `tools/build_mb_toolchain.sh` builds GCC 13.3 + newlib 4.4 for `microblazeel-unknown-elf`. Alternatively, use Vitis' `microblaze-xilinx-elf-` toolchain via `scripts\build_sw.bat`.

## Console protocol

| Line | Meaning |
|---|---|
| `==== DOOM on KC705 MicroBlaze @ 100 MHz …` | boot banner |
| `WAD: doom1.wad, 4196020 bytes, 1264 lumps at 0x…` | WAD found and mapped |
| `ADV7511: PCA9548 channel mask reads back 0x20` | I2C path OK |
| `ADV7511: 38/38 registers written, rev 0x14, HPD high` | HDMI transmitter configured, monitor present |
| `FPS x.y (n frames in t ms)` | every 5 s |
| `timed N gametics in M realtics (F fps)` | timedemo result |
| `SUMMARY …`, `VIDEO …`, `HALT` | end-of-run statistics |
| `SHOT n frame f`, `PALHEX`, `IMGHEX` | screenshot dump (key Z) |
| `*** FATAL … pc=… esr=… ear=…` | CPU exception, with the faulting address |
