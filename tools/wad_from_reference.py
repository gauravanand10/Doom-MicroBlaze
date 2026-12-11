#!/usr/bin/env python3
"""Recreate doom1.wad (shareware v1.8) from Doom-MicroBlaze's doom1.wad.c.

Usage: tools/wad_from_reference.py <Doom-MicroBlaze>/Doom-MicroBlaze.vitis/doom-port/src/doom1.wad.c [out.wad]
The shareware IWAD is kept out of git; the output defaults to
wad/doom1.wad (git-ignored, relative to this repository).
"""
import hashlib, os, re, sys

src = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "wad", "doom1.wad")
text = open(src, encoding="ascii", errors="ignore").read()
body = text[text.index("{") + 1:text.index("}")]
data = bytes(int(x, 16) for x in re.findall(r"0x([0-9a-fA-F]{2})", body))
m = re.search(r"g_doom1_wad_len\s*=\s*(\d+)", text)
if m and int(m.group(1)) != len(data):
    sys.exit(f"length mismatch: array {len(data)} vs declared {m.group(1)}")
if data[:4] != b"IWAD":
    sys.exit("not an IWAD")
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
open(out, "wb").write(data)
print(f"{out}: {len(data)} bytes md5={hashlib.md5(data).hexdigest()} sha256={hashlib.sha256(data).hexdigest()}")
