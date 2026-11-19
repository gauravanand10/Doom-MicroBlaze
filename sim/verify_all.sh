#!/usr/bin/env bash
# End-to-end verification without the board (Linux; needs iverilog, verilator,
# qemu-system-microblazeel, gcc-multilib, python3-pil and the MicroBlaze GCC
# from tools/build_mb_toolchain.sh on PATH). Evidence goes to docs/evidence/.
#  1. RTL regression (12 benches, Icarus)
#  2. KC705 driver unit test against device models
#  3. DOOM timedemo: x86 reference vs MicroBlaze ELF in QEMU, virtual clock,
#     every frame image+palette CRC must match
#  4. Instruction-count timing run (QEMU -icount) of the KC705 per-frame work
#  5. A frame rendered by the MicroBlaze build scanned out through the 720p RTL
#     pipeline and checked bit-exactly; decoded to PNG
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
EV="$ROOT/docs/evidence"; mkdir -p "$EV"
WAD="$ROOT/wad/doom1.wad"
[ -f "$WAD" ] || { echo "Missing $WAD (see README: tools/wad_from_reference.py)"; exit 1; }
QEMU="qemu-system-microblazeel -M petalogix-ml605 -m 256 -nographic -no-reboot"
run_qemu() { # elf log [extra qemu args]
  rm -f "$2"; $QEMU ${3:-} -kernel "$1" > "$2" 2>&1 &
  local pid=$!
  until grep -qaE "HALT|FATAL" "$2" 2>/dev/null; do
    kill -0 $pid 2>/dev/null || { echo "QEMU exited early"; return 1; }; sleep 2; done
  kill $pid; wait $pid 2>/dev/null || true
  ! grep -qa FATAL "$2"
}

echo "== 1. RTL regression";      "$ROOT/sim/run_rtl_sims.sh" | tee "$EV/rtl_regression.txt"
echo "== 2. Driver unit test";     "$ROOT/sim/run_driver_test.sh" | tee "$EV/driver_test.txt"
echo "== 3. Builds"
make -C "$ROOT/sw" host >/dev/null
make -C "$ROOT/sw" BOARD=qemu BENCH=1 VTIME=1 FRAME_DUMP_EVERY=1000 >/dev/null
make -C "$ROOT/sw" BOARD=qemu BENCH=1 FRAME_LOG=0 >/dev/null
TMP=$(mktemp -d); cp "$WAD" "$TMP/doom1.wad"
(cd "$TMP" && DOOM_VIRTUAL_TIME=1 "$ROOT/sw/build/host/doom_host" -iwad doom1.wad -mb 32 -nogui \
   -gameversion 1.8 -timedemo demo1 > host.log 2> host.err) || true
echo "== 3. QEMU MicroBlaze timedemo (virtual clock)"
run_qemu "$ROOT/sw/build/qemu_bench_vtime/doom_qemu_bench.elf" "$TMP/qemu.log"
python3 "$ROOT/tools/compare_frames.py" "$TMP/host.log" "$TMP/qemu.log" | tee "$EV/frame_compare.txt"
grep -a "^FRAME" "$TMP/host.log" > "$EV/host_x86_frames.log"
tr -d '\r' < "$TMP/qemu.log" | grep -av -E "^[0-9a-f]{2,128}$|^(PALHEX|IMGHEX)" > "$EV/qemu_microblaze_uart.log"
python3 "$ROOT/tools/frames_from_log.py" "$TMP/qemu.log" "$TMP/frames" 2 >/dev/null
mkdir -p "$EV/frames"; cp "$TMP"/frames/*.png "$EV/frames/"
echo "== 4. Timing run (1 instruction = 1 ns)"
run_qemu "$ROOT/sw/build/qemu_bench_perf/doom_qemu_bench.elf" "$TMP/perf.log" "-icount shift=0"
tr -d '\r' < "$TMP/perf.log" | grep -aE "timed|SUMMARY|VIDEO|FPS" | tee "$EV/qemu_icount_timing.txt"
python3 - "$TMP/perf.log" <<'PY' | tee -a "$EV/qemu_icount_timing.txt"
import re, sys
t = open(sys.argv[1], "rb").read().decode("ascii", "replace")
m = re.search(r"SUMMARY exit=-?\d+ frames=(\d+) time_ms=(\d+)", t)
frames, ms = int(m.group(1)), int(m.group(2))
ipf = ms * 1e6 / frames
print(f"instructions per frame: {ipf/1e6:.2f} M (incl. 64 KB copy + cache flush per frame)")
for cpi in (1.2, 1.5, 2.0, 2.5):
    print(f"estimated at 100 MHz, CPI {cpi}: {100e6/(ipf*cpi):.1f} FPS (DOOM caps gameplay at 35)")
PY
echo "== 5. Full-frame 1280x720 RTL scanout of a MicroBlaze-rendered frame"
"$ROOT/sim/run_doom_frame_sim.sh" "$TMP/frames/frame_01000.idx" "$TMP/frames/frame_01000.pal" "$TMP/rtl" \
  | tail -2 | tee "$EV/doom_frame_rtl.txt"
cp "$TMP/rtl/hdmi_decoded.png" "$EV/hdmi_720p_decoded_frame_01000.png"
rm -rf "$TMP"
echo "ALL CHECKS PASSED"
