#!/usr/bin/env bash
# Host unit test of the KC705 firmware drivers against device models.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/sim/out"; mkdir -p "$OUT"
python3 "$ROOT/tools/gen_adv7511_vectors.py" --root "$ROOT" --output "$OUT/adv7511_packets.hex" >/dev/null
gcc -m32 -O1 -g -std=gnu99 -DBOARD_KC705 -DMMIO_MOCK -I"$ROOT/sw/platform" -I"$ROOT/sw/engine" \
    -o "$OUT/kc705_driver_test" "$ROOT/sw/tests/kc705_driver_test.c" \
    "$ROOT/sw/platform/video.c" "$ROOT/sw/platform/adv7511.c" "$ROOT/sw/platform/input.c" \
    "$ROOT/sw/platform/crc32.c"
"$OUT/kc705_driver_test" "$OUT/adv7511_packets.hex"
