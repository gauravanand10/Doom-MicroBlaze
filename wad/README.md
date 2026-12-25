[README.md](https://github.com/user-attachments/files/36833461/README.md)
# WAD

Put the IWAD here as `doom1.wad`. It isn't tracked by git.

- Shareware DOOM v1.8 (4,196,020 bytes, MD5 `5f4eb849b1af12887dec04a2a12e5e62`): extract it from Doom-MicroBlaze with
  `python3 tools/wad_from_reference.py <Doom-MicroBlaze>/Doom-MicroBlaze.vitis/doom-port/src/doom1.wad.c`
- Registered `doom.wad` / `doom2.wad`: build with `WAD_EMBED=0` and load with `scripts\load_wad.bat`.

The firmware detects which game the WAD is and which version recorded its demos.
