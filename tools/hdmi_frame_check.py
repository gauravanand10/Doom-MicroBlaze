#!/usr/bin/env python3
"""Check an RTL HDMI capture against a bit-exact model of the video pipeline.

Model: 320x200 indices -> palette -> 3x nearest-neighbour, centred in
1280x720 (index 0 outside the picture) -> BT.601 limited-range YCbCr using
the RTL's integer formulas -> 4:2:2 pairing (Cb/Cr averaged with round-half-up)
-> 16-bit words {C, Y} in output order. Also writes PNGs of the expected
frame and of the capture decoded back to RGB (what the monitor shows).
Usage: hdmi_frame_check.py frame.idx frame.pal hdmi_capture.hex outdir
"""
import os, sys
from PIL import Image

idx = open(sys.argv[1], "rb").read()
pal = open(sys.argv[2], "rb").read()
cap = [int(l, 16) for l in open(sys.argv[3]) if l.strip()]
out = sys.argv[4]
os.makedirs(out, exist_ok=True)
W, H, S = 1280, 720, 3
XO, YO = (W - 320 * S) // 2, (H - 200 * S) // 2

def clamp(v): return 0 if v < 0 else 255 if v > 255 else v
def y601(r, g, b): return clamp(((66*r + 129*g + 25*b + 128) >> 8) + 16)
def cb601(r, g, b): return clamp(((-38*r - 74*g + 112*b + 128) >> 8) + 128)
def cr601(r, g, b): return clamp(((112*r - 94*g - 18*b + 128) >> 8) + 128)

def rgb_at(x, y):
    if XO <= x < XO + 320 * S and YO <= y < YO + 200 * S:
        i = idx[((y - YO) // S) * 320 + (x - XO) // S]
    else:
        i = 0
    return pal[3*i], pal[3*i+1], pal[3*i+2]

expected = []
exp_img = Image.new("RGB", (W, H))
for y in range(H):
    for x in range(0, W, 2):
        r0, g0, b0 = rgb_at(x, y); r1, g1, b1 = rgb_at(x + 1, y)
        exp_img.putpixel((x, y), (r0, g0, b0)); exp_img.putpixel((x + 1, y), (r1, g1, b1))
        cbs = cb601(r0, g0, b0) + cb601(r1, g1, b1)
        crs = cr601(r0, g0, b0) + cr601(r1, g1, b1)
        cb = (cbs >> 1) + (cbs & 1); cr = (crs >> 1) + (crs & 1)
        expected.append((cb << 8) | y601(r0, g0, b0))
        expected.append((cr << 8) | y601(r1, g1, b1))

bad = sum(1 for a, b in zip(expected, cap) if a != b)
print(f"captured words: {len(cap)}  expected: {len(expected)}  mismatches: {bad}")

def ycc2rgb(Y, Cb, Cr):
    c, d, e = Y - 16, Cb - 128, Cr - 128
    return (clamp((298*c + 409*e + 128) >> 8), clamp((298*c - 100*d - 208*e + 128) >> 8),
            clamp((298*c + 516*d + 128) >> 8))

mon = Image.new("RGB", (W, H))
for n in range(0, min(len(cap), W * H) - 1, 2):
    y, x = divmod(n, W)
    cb, y0 = cap[n] >> 8, cap[n] & 255
    cr, y1 = cap[n + 1] >> 8, cap[n + 1] & 255
    mon.putpixel((x, y), ycc2rgb(y0, cb, cr)); mon.putpixel((x + 1, y), ycc2rgb(y1, cb, cr))
exp_img.save(os.path.join(out, "expected_rgb.png"))
mon.save(os.path.join(out, "hdmi_decoded.png"))
sys.exit(0 if bad == 0 and len(cap) == len(expected) else 1)
