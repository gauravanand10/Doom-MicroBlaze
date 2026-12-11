#!/usr/bin/env python3
"""Compare per-frame checksums of two DOOM runs (e.g. MicroBlaze/QEMU vs x86).

Each log contains lines "FRAME <n> <image crc32> <palette crc32>" (the UART
log may have CR characters). Prints a summary and exits non-zero on the first
mismatch or if the frame counts differ.
Usage: tools/compare_frames.py reference.log target.log
"""
import re, sys

def frames(path):
    pat = re.compile(r"FRAME (\d+) ([0-9a-f]{8}) ([0-9a-f]{8})")
    out = {}
    for line in open(path, "rb").read().decode("ascii", "replace").splitlines():
        m = pat.search(line)
        if m:
            out[int(m.group(1))] = (m.group(2), m.group(3))
    return out

ref, tgt = frames(sys.argv[1]), frames(sys.argv[2])
common = sorted(set(ref) & set(tgt))
bad = [n for n in common if ref[n] != tgt[n]]
print(f"reference frames: {len(ref)}  target frames: {len(tgt)}  compared: {len(common)}  "
      f"mismatches: {len(bad)}")
if bad:
    n = bad[0]
    print(f"first mismatch at frame {n}: reference {ref[n]} target {tgt[n]}")
    sys.exit(1)
if len(ref) != len(tgt):
    print("frame counts differ")
    sys.exit(1)
print("IDENTICAL: every frame image and palette checksum matches")
