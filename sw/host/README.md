# x86 reference build

`make host` builds the same engine with the same defines for a 32-bit x86 Linux host.

| File | Role |
|---|---|
| `dg_host.c` | `DG_*` callbacks: prints `FRAME n imgcrc palcrc` per frame like the firmware, optional PPM dumps, virtual clock (`DOOM_VIRTUAL_TIME=1`) |
| `wad_host.c` | memory-mapped WAD, identical to the firmware's access pattern |

```sh
DOOM_VIRTUAL_TIME=1 build/host/doom_host -iwad doom1.wad -mb 32 -nogui -gameversion 1.8 -timedemo demo1 > host.log
python3 ../tools/compare_frames.py host.log qemu.log
```

Environment: `DOOM_DUMP_DIR`, `DOOM_DUMP_EVERY`, `DOOM_DUMP_FIRST`, `DOOM_DUMP_LAST` write frames as PPM.
