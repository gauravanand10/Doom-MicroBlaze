#!/usr/bin/env python3
"""Render a DOOM frame exactly as the KC705 sends it over HDMI (1280x720p60).

Applies the bit-exact model of the INDEXED video pipeline (palette -> 3x
nearest-neighbour, centred -> BT.601 YCbCr 4:2:2 with the RTL's integer
maths) and decodes the 4:2:2 stream back to RGB, i.e. what the monitor shows.
The same model matched the RTL simulation on all 921,600 HDMI words of a
frame (sim/run_doom_frame_sim.sh).
Usage: render_hdmi_720p.py frame.idx frame.pal out.png
"""
import sys
from PIL import Image

idx, pal = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read()
W, H, S = 1280, 720, 3
XO, YO = (W - 320 * S) // 2, (H - 200 * S) // 2

def clamp(v): return 0 if v < 0 else 255 if v > 255 else v
def y601(r, g, b): return clamp(((66*r + 129*g + 25*b + 128) >> 8) + 16)
def cb601(r, g, b): return clamp(((-38*r - 74*g + 112*b + 128) >> 8) + 128)
def cr601(r, g, b): return clamp(((112*r - 94*g - 18*b + 128) >> 8) + 128)
def ycc2rgb(Y, Cb, Cr):
    c, d, e = Y - 16, Cb - 128, Cr - 128
    return (clamp((298*c + 409*e + 128) >> 8), clamp((298*c - 100*d - 208*e + 128) >> 8),
            clamp((298*c + 516*d + 128) >> 8))

out = Image.new("RGB", (W, H))
px = out.load()
for y in range(H):
    for x in range(0, W, 2):
        rgb = []
        for xx in (x, x + 1):
            if XO <= xx < XO + 320 * S and YO <= y < YO + 200 * S:
                i = idx[((y - YO) // S) * 320 + (xx - XO) // S]
            else:
                i = 0
            rgb.append((pal[3*i], pal[3*i+1], pal[3*i+2]))
        (r0, g0, b0), (r1, g1, b1) = rgb
        cbs, crs = cb601(r0, g0, b0) + cb601(r1, g1, b1), cr601(r0, g0, b0) + cr601(r1, g1, b1)
        cb, cr = (cbs >> 1) + (cbs & 1), (crs >> 1) + (crs & 1)
        px[x, y] = ycc2rgb(y601(r0, g0, b0), cb, cr)
        px[x + 1, y] = ycc2rgb(y601(r1, g1, b1), cb, cr)
out.save(sys.argv[3])
