#!/usr/bin/env python3
"""Rebuild PNG frames from a UART log: board screenshots (key Z) or a
FRAME_DUMP_EVERY build.

The firmware prints "PALHEX 768" + hex lines, then "IMGHEX 64000" + hex lines
for every dumped frame (8-bit indices, 320x200), preceded by "SHOT n frame f"
for screenshots or "FRAME f ..." for dump builds. Requires Pillow.
Usage: tools/frames_from_log.py uart.log outdir [scale]
Also writes frame_NNNNN.idx (64,000 index bytes) and frame_NNNNN.pal (768
RGB bytes) next to each PNG, for the RTL frame test (sim/run_doom_frame_sim.sh).
"""
import os, sys
from PIL import Image

log, outdir = sys.argv[1], sys.argv[2]
scale = int(sys.argv[3]) if len(sys.argv) > 3 else 1
os.makedirs(outdir, exist_ok=True)
lines = open(log, "rb").read().decode("ascii", "replace").replace("\r", "").split("\n")
pal, i, count, frame_no, prefix = None, 0, 0, None, "frame"
while i < len(lines):
    line = lines[i]
    if line.startswith("FRAME "):
        frame_no, prefix = int(line.split()[1]), "frame"
    if line.startswith("SHOT ") and line.split()[1].isdigit():
        frame_no, prefix = int(line.split()[1]), "shot"
    if line.startswith("PALHEX ") or line.startswith("IMGHEX "):
        tag, n = line.split()[0], int(line.split()[1])
        buf = bytearray()
        i += 1
        while len(buf) < n and i < len(lines):
            buf += bytes.fromhex(lines[i].strip())
            i += 1
        if tag == "PALHEX":
            pal = list(buf)
        else:
            if frame_no is None:
                frame_no = count
            base = os.path.join(outdir, f"{prefix}_{frame_no:05d}")
            open(base + ".idx", "wb").write(bytes(buf))
            open(base + ".pal", "wb").write(bytes(pal))
            img = Image.frombytes("P", (320, 200), bytes(buf))
            img.putpalette(pal)
            img = img.convert("RGB")
            if scale > 1:
                img = img.resize((320 * scale, 200 * scale), Image.NEAREST)
            img.save(base + ".png")
            count += 1
        continue
    i += 1
print(f"wrote {count} frames to {outdir}")
