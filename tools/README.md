# Tools

| Tool | Purpose |
|---|---|
| `build_mb_toolchain.sh` | builds GCC 13.3 + binutils 2.42 + newlib 4.4 for `microblazeel-unknown-elf` from the Ubuntu source packages |
| `wad_from_reference.py` | recreates the shareware `doom1.wad` from Doom-MicroBlaze's `doom1.wad.c` |
| `frames_from_log.py` | turns UART screenshot dumps (key **Z**) or frame dumps into PNG + raw `.idx`/`.pal` |
| `capture_qemu_screenshots.py` | plays the firmware in QEMU with scripted keys and takes screenshots |
| `render_hdmi_720p.py` | renders a frame exactly as the KC705 outputs it over HDMI (bit-exact pipeline model) |
| `hdmi_frame_check.py` | compares an RTL HDMI capture with the bit-exact model and decodes it to PNG |
| `compare_frames.py` | compares per-frame CRC logs of two runs (e.g. MicroBlaze vs x86) |
| `gen_adv7511_vectors.py` | generates the expected I2C transactions from `sw/platform/adv7511_regs.h` |
