# Documentation

| Document | Contents |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | system overview, CPU configuration, interconnect, clocks and resets, memory map, video pipeline |
| [HARDWARE.md](HARDWARE.md) | every RTL module and its parameters, block design, constraints, implementation results |
| [FIRMWARE.md](FIRMWARE.md) | bare-metal platform, boot sequence, speed techniques, engine patches, build variants, console protocol |
| [REGISTER_MAP.md](REGISTER_MAP.md) | peripheral addresses, video control and blitter registers, I2C and ADV7511 programming |
| [PERFORMANCE.md](PERFORMANCE.md) | board benchmark, comparison, where the speed comes from, emulator vs board |
| [VERIFICATION.md](VERIFICATION.md) | RTL benches, driver tests, MicroBlaze-vs-x86 frames, 720p RTL frame, board results |
| [BUILD_AND_RUN.md](BUILD_AND_RUN.md) | bitstream build, running on the board, firmware build, QEMU, troubleshooting |
| [THIRD_PARTY.md](THIRD_PARTY.md) | source provenance, component licenses and distribution notes |

| Folder | Contents |
|---|---|
| [diagrams/](diagrams/) | PNG diagram renders used in the documents |
| [../vivado/](../vivado/) | Vivado project artefacts: block design, routed checkpoint, reports |
| [evidence/](evidence/) | logs and images produced by `sim/verify_all.sh` |
