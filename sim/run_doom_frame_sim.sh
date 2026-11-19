#!/usr/bin/env bash
# Full 1280x720 RTL scanout of a real DOOM frame, checked bit-exactly.
# Usage: sim/run_doom_frame_sim.sh frame.idx frame.pal [outdir]
#   (frame.idx/.pal come from tools/frames_from_log.py on a FRAME_DUMP_EVERY log)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
IDX=$(realpath "$1"); PAL=$(realpath "$2"); OUT=${3:-$ROOT/sim/out/doom_frame}
mkdir -p "$OUT"
python3 - "$IDX" "$PAL" "$OUT" <<'PY'
import sys
idx, pal, out = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read(), sys.argv[3]
with open(out + "/doom_frame_words.hex", "w") as f:
    for i in range(0, 64000, 4):          # little-endian: pixel x in byte x%4
        f.write("%08x\n" % int.from_bytes(idx[i:i+4], "little"))
with open(out + "/doom_frame_pal.hex", "w") as f:
    for i in range(256):
        f.write("%02x%02x%02x\n" % tuple(pal[3*i:3*i+3]))
PY
R=$ROOT/hw/rtl
iverilog -g2012 -Wno-timescale -s tb_doom_frame -o "$OUT/tb_doom_frame.vvp" \
  $R/video_timing.sv $R/colorbar_rgb.sv $R/rgb_to_ycbcr422.sv $R/nearest_neighbor_map.sv \
  $R/framebuffer_swap.sv $R/palette_lut.sv $R/async_fifo.sv $R/axi_frame_reader.sv \
  $R/kc705_video_system.sv "$ROOT/hw/tb/tb_doom_frame.sv"
(cd "$OUT" && vvp -n tb_doom_frame.vvp | tee tb_doom_frame.log)
grep -q PASS "$OUT/tb_doom_frame.log"
python3 "$ROOT/tools/hdmi_frame_check.py" "$IDX" "$PAL" "$OUT/hdmi_capture.hex" "$OUT"
