# Firmware

Bare-metal DOOM for the KC705 MicroBlaze. No Vitis BSP or XSA is needed.

| Path | Contents |
|---|---|
| [engine/](engine/) | doomgeneric (DOOM engine), commit `e257a09`, with small guarded patches |
| [platform/](platform/) | KC705 platform layer: start-up, linker script, drivers, runtime, DOOM glue |
| [host/](host/) | x86 build glue for the same engine (reference for frame-exact comparison) |
| [tests/](tests/) | host-side unit tests and C reference models |
| `Makefile` | builds `kc705`, `qemu` and `host` targets |

```sh
export PATH=$HOME/mb-toolchain/bin:$PATH     # from tools/build_mb_toolchain.sh
make                    # build/kc705/doom_kc705.elf
make BENCH=1            # timedemo build
make BOARD=qemu         # same firmware for qemu-system-microblazeel -M petalogix-ml605
make host               # x86 reference
make CROSS=mb-          # Vitis toolchain instead
```

| Variable | Default | Meaning |
|---|---|---|
| `BOARD` | `kc705` | `kc705` or `qemu` |
| `BENCH` | 0 | 1: start `-timedemo demo1` straight away |
| `WAD_FILE` | `../wad/doom1.wad` | IWAD to embed |
| `WAD_EMBED` | 1 | 0: use a WAD loaded into DDR at `0xB000_0000` |
| `VTIME` | 0 | 1: virtual clock for bit-reproducible verification runs |
| `FRAME_LOG` | 1 | QEMU: 0 = do only the KC705's per-frame work (timing runs) |
| `FRAME_DUMP_EVERY` | 0 | QEMU: dump every N-th frame as hex |
| `EXTRA_ARGS` | — | extra DOOM arguments, e.g. `"-warp 1 1 -skill 4"` |
| `CROSS` | `microblazeel-unknown-elf-` | toolchain prefix |

See [../docs/FIRMWARE.md](../docs/FIRMWARE.md).
