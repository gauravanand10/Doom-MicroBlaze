#!/usr/bin/env python3
"""Build an I2C byte stream from the C register table used by firmware."""
from __future__ import annotations

import argparse
import re
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    header = (args.root / "sw" / "platform" / "adv7511_regs.h").read_text(encoding="utf-8")
    marker = "static const kc705_adv7511_reg_t kc705_adv7511_init[] = {"
    if marker not in header:
        raise SystemExit("ADV7511 initialization table not found")
    table = header.split(marker, 1)[1].split("};", 1)[0]
    pairs = re.findall(r"\{\s*0x([0-9a-fA-F]{2})\s*,\s*0x([0-9a-fA-F]{2})\s*\}", table)
    if not pairs:
        raise SystemExit("No register/value pairs found in ADV7511 initialization table")

    # Count, address-byte, first payload, second payload. PCA9548 channel 5
    # (mask 0x20, the KC705 HDMI branch) is selected first; ADV7511 uses 7-bit address 0x39 (write byte 0x72).
    lines = ["1 E8 20 00"]
    lines.extend(f"2 72 {reg.upper()} {value.upper()}" for reg, value in pairs)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text("\n".join(lines) + "\n", encoding="ascii")
    print(f"Generated {len(lines)} I2C transactions ({len(pairs)} ADV7511 register writes)")


if __name__ == "__main__":
    main()
