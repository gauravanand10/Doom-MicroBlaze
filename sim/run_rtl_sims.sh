#!/usr/bin/env bash
# Open-source RTL regression (Icarus Verilog 12). Mirrors the project's XSim
# regression: generates the C/ADV7511 reference vectors, compiles every RTL
# file with every bench, runs each bench and requires a "PASS" line.
# Usage: sim/run_rtl_sims.sh [bench ...]     (default: all benches)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/sim/out"
mkdir -p "$OUT"
RTL=(video_timing colorbar_rgb rgb_to_ycbcr422 nearest_neighbor_map framebuffer_swap
     palette_lut async_fifo axi_frame_reader axi_blit_accel axi_video_ctrl kc705_video_system)
BENCHES=(${@:-tb_video_timing tb_colorbar_rgb tb_rgb_ycbcr422 tb_nearest_neighbor_map
         tb_palette_lut tb_async_fifo tb_axi_frame_reader tb_axi_blit_accel
         tb_axi_video_ctrl tb_adv7511_i2c tb_kc705_video_system tb_kc705_video_indexed})

gcc -std=c99 -O2 -o "$OUT/reference_models" "$ROOT/sw/tests/reference_models.c"
(cd "$OUT" && ./reference_models --vectors rgb_vectors.txt >/dev/null && ./reference_models > reference_models.log)
python3 "$ROOT/tools/gen_adv7511_vectors.py" --root "$ROOT" --output "$OUT/adv7511_packets.hex"

fail=0
for tb in "${BENCHES[@]}"; do
  srcs=()
  for r in "${RTL[@]}"; do srcs+=("$ROOT/hw/rtl/$r.sv"); done
  if ! iverilog -g2012 -Wno-timescale -s "$tb" -o "$OUT/$tb.vvp" "${srcs[@]}" "$ROOT/hw/tb/$tb.sv" \
        > "$OUT/$tb.compile.log" 2>&1; then
    echo "FAIL (compile): $tb"; sed -n 1,20p "$OUT/$tb.compile.log"; fail=1; continue
  fi
  if (cd "$OUT" && timeout 1200 vvp -n "$tb.vvp" > "$tb.log" 2>&1) && grep -q "PASS" "$OUT/$tb.log" \
     && ! grep -qiE "^(ERROR|FATAL)|\bFAIL" "$OUT/$tb.log"; then
    echo "PASS: $tb  ($(grep PASS "$OUT/$tb.log" | tail -1))"
  else
    echo "FAIL: $tb"; tail -15 "$OUT/$tb.log"; fail=1
  fi
done
exit $fail
