# Simulation and verification

Linux scripts. The tools they use: Icarus Verilog 12, Verilator 5 (lint), QEMU 8.2 (`qemu-system-microblazeel`), GCC with `-m32`, Python 3 + Pillow, and the MicroBlaze GCC on `PATH`.

| Script | What it does |
|---|---|
| `run_rtl_sims.sh [bench …]` | compiles all RTL with each bench and runs the 12 RTL testbenches; generates the C and ADV7511 reference vectors first |
| `run_driver_test.sh` | KC705 driver unit test against device models |
| `run_doom_frame_sim.sh frame.idx frame.pal [out]` | scans a real DOOM frame through the 1280×720 RTL pipeline and checks every HDMI word |
| `verify_all.sh` | everything above, plus the MicroBlaze-vs-x86 timedemo comparison and the instruction-count timing run; writes `docs/evidence/` |

Outputs go to `sim/out/` (not tracked).
