# Performance

## Result on the board

```
timed 5026 gametics in 3698 realtics (47.568954 fps)
SUMMARY exit=-1 frames=5065 time_ms=105926 avg_fps=47.8
VIDEO frames=5065 present_avg_us=928 swap_wait_avg_us=129 palette_uploads=151
```

`-timedemo demo1` plays the shareware demo as fast as the machine can render it, with one frame per game tic. It's DOOM's standard benchmark.

| Metric | Value |
|---|---|
| DOOM timedemo | **47.6 FPS** |
| Mean over the run | 47.8 FPS |
| 5-second windows | 39.7 – 55.8 FPS |
| Frame time | ≈ 21 ms |
| Present cost (copy 64,000 B + cache flush + palette) | 0.93 ms (4.4 % of a frame) |
| vblank wait | 0.13 ms |

DOOM advances the game at **35 tics per second** and, in normal play, draws a new frame per tic. At 47.6 FPS in the worst-case benchmark, the KC705 keeps up with the full game rate with margin.

## Comparison

| Port | Platform | FPS |
|---|---|---|
| Doom-MicroBlaze (reference) | Arty A7-35T, MicroBlaze ≈ 100 MHz, 16-bit DDR3, VGA 640×480 | 3 – 4 (author-reported) |
| **This project** | KC705, MicroBlaze 100 MHz, 64-bit DDR3, HDMI 720p | **47.6 (timedemo, measured)** |

## Where the speed comes from

1. **The CPU does nothing but game logic and rendering.** The reference port converted every pixel to RGB444 in software, then a DMA copied the frame. Here the video RTL does palette lookup, scaling, YCbCr conversion and HDMI formatting, and the CPU's per-frame overhead is 0.93 ms.
2. **Single-cycle memory for the hottest paths.** DOOM draws walls column by column, writing pixels 320 bytes apart, which is the worst case for a data cache. The draw buffer sits in LMB BRAM, so those writes take one cycle and never evict texture data. The column and span drawers, `FixedMul/FixedDiv`, their globals and the stack are also in LMB.
3. **A CPU configured for this code.** MUL64 makes `FixedMul` a single `mulh`; the hardware divider speeds up `FixedDiv` and the angle maths; the 64 KiB write-back D-cache and 32 KiB I-cache hold the working set; the branch target cache helps tight loops.
4. **No waiting for the display.** The swap request returns immediately, and the hardware flips at vblank. The CPU only waits if it's a whole frame ahead, which took 0.13 ms per frame on average.
5. **Zero-copy WAD.** Lumps are used in place from the memory-mapped WAD.

## Emulator prediction vs board

Before the board run, the firmware was timed in QEMU with `-icount shift=0` (1 instruction = 1 ns):

| | Value |
|---|---|
| Instructions per frame (timedemo, including present) | 1.79 M |
| Predicted FPS at 100 MHz | 28 (CPI 2.0) – 37 (CPI 1.5) |
| **Measured** | **47.6 FPS ⇒ effective CPI ≈ 1.17** |

An effective CPI of about 1.17 means the CPU rarely stalls. This confirms that the LMB placement and cache configuration keep it supplied: almost every instruction completes in one cycle.

## Headroom (not yet used)

| Idea | Expected effect |
|---|---|
| Raise the CPU clock to 133–150 MHz | +30–50 % FPS; timing currently closes at 100 MHz with +0.177 ns margin, so this needs a new timing-closure effort |
| Move more renderer objects (`r_plane.o`, `r_segs.o`) into the 28 KiB of free LMB | fewer I-cache misses |
| Burst-capable blitter for the LMB→DDR copy | saves part of the 0.93 ms present time |
