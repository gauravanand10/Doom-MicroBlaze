# DOOM engine (doomgeneric)

[doomgeneric](https://github.com/ozkl/doomgeneric) by ozkl at commit `e257a09`, a portable DOOM based on Chocolate Doom. It's licensed GPL-2.0 (`LICENSE`); the upstream README is `README.doomgeneric.md`.

Only the files used by this port are included; the upstream platform back-ends (SDL, X11, Win32, …) are omitted. `w_file_stdc.c` is used by the host build only, while the firmware uses `platform/wad.c`.

The local changes are listed in `KC705_PATCHES.diff`. All are guarded by macros, so an unmodified build is still possible:

| Macro | Change |
|---|---|
| `DG_DIRECT_INDEXED` | `I_FinishUpdate` hands the 8-bit frame straight to the platform (no 32-bit conversion) |
| `DG_PLATFORM_VIDEOBUFFER` | the platform supplies `I_VideoBuffer` (placed in LMB BRAM) |
| `DG_DETERMINISTIC_POINTERS` | verification builds: deterministic intercepts-overrun emulation |
