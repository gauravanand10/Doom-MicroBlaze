# Release: ready to flash

The bitstream and firmware are built from this repository, so no build is needed to play. The shareware DOOM WAD is embedded in the ELFs.

| File | Description |
|---|---|
| `kc705_doom.bit` | FPGA bitstream for the KC705 (Vivado 2024.1; timing met; see `vivado/reports/`) |
| `kc705_doom.xsa` | hardware handoff (bitstream + hardware description), for Vitis or other tools |
| `doom_kc705.elf` | play build: 2-second prompt (**p** play, **b** benchmark) |
| `doom_kc705_bench.elf` | benchmark build: runs `-timedemo demo1` straight away and prints the FPS result |
| `doom_kc705.sections.txt` | section sizes and addresses (LMB and DDR placement) |
| `SHA256SUMS` | SHA-256 checksums for the bitstream, hardware handoff, both ELFs and section report |

Program the FPGA and run in one step:

```powershell
scripts\run_doom.bat release\doom_kc705.elf release\kc705_doom.bit
scripts\run_doom.bat release\doom_kc705_bench.elf release\kc705_doom.bit   # benchmark
``` Rebuild with `make` / `make BENCH=1` in `sw/` (debug info stripped with `objcopy --strip-debug`).
