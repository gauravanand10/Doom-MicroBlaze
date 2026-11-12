# Build and Run

## What you need

| Item | Notes |
|---|---|
| Xilinx **KC705** board | JTAG (micro-USB), USB-UART (mini-USB), 12 V supply |
| **Vivado + Vitis 2024.1** (Windows) | licence with Kintex-7 XC7K325T Synthesis/Implementation. Install under `C:\Xilinx` or set `XILINX_ROOT`. |
| HDMI **monitor/TV**, or an **HDMI-to-USB capture card** | a laptop's own HDMI port is an output and cannot show the board |
| Python 3 + Pillow (optional) | to turn UART screenshots into PNGs |
| Linux or WSL (optional) | to rebuild the firmware and run the verification suite |

Both the **bitstream** (`release/kc705_doom.bit`) and the **firmware** (`release/*.elf`) are prebuilt, so you can skip straight to step 2 and use `scripts\run_doom.bat release\doom_kc705.elf release\kc705_doom.bit`. Vitis (for `xsdb`) is the only tool you need to play.

## 1. Build the bitstream (Windows)

```powershell
cd final_github_doom
scripts\build_hw.bat
```

This takes about 1–2 hours with 16 GB of RAM. It:
1. packages the blitter IP;
2. creates the project and block design;
3. runs IP and top-level synthesis, then implementation and the bitstream;
4. exports the XSA.

| Output | Path |
|---|---|
| bitstream | `results\release\kc705_doom.bit` |
| hardware handoff | `results\release\kc705_doom.xsa` |
| reports | `results\timing_impl.rpt`, `utilization_impl.rpt`, `drc_impl.rpt`, `power_estimate.rpt` |
| logs | `results\logs\create_project.log`, `full_build.log` |

Practical notes:
- **Don't press Ctrl+C in the build window**, not even to copy text. It interrupts Vivado. Read progress from another window with `Get-Content results\logs\full_build.log -Tail 20`.
- If a build stops partway (a licence-server drop, an interruption), run `scripts\resume_hw.bat`. It keeps the completed IP synthesis and re-runs only top-level synthesis and implementation.
- Implementation retries automatically (3 times, 2 minutes apart) if a floating-licence checkout fails.

Check the result:

```powershell
Select-String -Path results\timing_impl.rpt -Pattern "All user specified timing constraints are met"
```

## 2. Run DOOM on the board

1. Connect the JTAG and USB-UART cables, and HDMI to a monitor or capture card. Switch the board on.
2. Find the **Silicon Labs CP210x** COM port in Device Manager → Ports.
3. **Window 1**, the console and keyboard (start it first):
   ```powershell
   scripts\open_uart.bat COM5
   ```
4. **Window 2**, program the FPGA and start the firmware:
   ```powershell
   scripts\run_doom.bat                                  # play build
   scripts\run_doom.bat release\doom_kc705_bench.elf     # timedemo benchmark build
   scripts\run_doom.bat -noprogram                       # FPGA already configured: just reload the ELF
   ```
5. In window 1, press **p** to play or **b** for the benchmark within 2 seconds.

The monitor shows colour bars, then DOOM at 1280×720 (3× scaled, centred).

### Other WADs (registered `doom.wad`, `doom2.wad`)

```powershell
scripts\program_fpga.bat
scripts\load_wad.bat path\to\doom.wad
scripts\run_doom.bat -noprogram sw\build\kc705_extwad\doom_kc705.elf     # built with: make WAD_EMBED=0
```

## 3. Rebuild the firmware (Linux / WSL)

```sh
sudo apt-get install build-essential binutils-source gcc-13-source newlib-source \
     libgmp-dev libmpfr-dev libmpc-dev texinfo flex bison
tools/build_mb_toolchain.sh                         # once: ~20 min → ~/mb-toolchain
export PATH=$HOME/mb-toolchain/bin:$PATH
python3 tools/wad_from_reference.py <Doom-MicroBlaze>/Doom-MicroBlaze.vitis/doom-port/src/doom1.wad.c
cd sw
make                 # build/kc705/doom_kc705.elf
make BENCH=1         # build/kc705_bench/doom_kc705_bench.elf
```

You can also copy your own `doom1.wad` (shareware v1.8, 4,196,020 bytes) to `wad/`. On Windows, `scripts\build_sw.bat` tries the same build with Vitis' toolchain, but that path is untested.

## 4. Try it without a board (QEMU)

```sh
sudo apt-get install qemu-system-misc
cd sw && make BOARD=qemu
qemu-system-microblazeel -M petalogix-ml605 -m 256 -nographic -kernel build/qemu/doom_qemu.elf
```

The same firmware runs on the emulated MicroBlaze. Without video hardware, frames are checksummed to the console. Press **z** for a screenshot, then convert the log with `tools/frames_from_log.py`, or run `tools/capture_qemu_screenshots.py` for a scripted session.

## 5. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `more than one targets found` in `run_doom.bat` | old script; the current one selects `MicroBlaze #0` |
| Monitor shows "no signal" | check the monitor's input source; press **i** in the console; make sure the HDMI goes to a monitor or capture card, not a laptop port |
| `ADV7511: no register write was acknowledged` | the I2C scan printed below it shows what responds; check the board's power and the HDMI chip |
| Keys do nothing | click inside the console window first; press **i** to test (it should print a message) |
| Build failed with `A valid license was not found` | the licence server was unreachable; run `scripts\resume_hw.bat` once it's back |
| `*** FATAL ... esr=...` on the console | CPU exception; the bitstream and ELF CPU options differ. Rebuild both from this repo. |
