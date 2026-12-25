# Screenshots

| Folder / file | Contents | How it was made |
|---|---|---|
| `doom_demo1_kc705.gif` | 7 s of demo1 combat | frames 880–1120 of the timedemo; the frame sequence is bit-identical between the MicroBlaze firmware and the x86 build (5,065/5,065 frames verified) |
| [menus/](menus/) | title screen, main menu, episode and skill select, in-game menu | the firmware's **Z** screenshot key while running the KC705 firmware in QEMU's MicroBlaze (`tools/capture_qemu_screenshots.py`) |
| [gameplay/](gameplay/) | E1M1 start, automap, 12 demo1 action scenes | Z key in QEMU, and frames dumped from the demo1 timedemo by the MicroBlaze build |
| [hdmi_720p/](hdmi_720p/) | what the monitor receives: 1280×720, 3× scaled, centred | `tools/render_hdmi_720p.py`, the pipeline model that matched the RTL on all 921,600 HDMI words |
| [verification/](verification/) | a MicroBlaze frame; the decoded RTL capture is in [docs/evidence](../docs/evidence/) | `sim/run_doom_frame_sim.sh` |

All game images are 320×200 frames shown at 2× (640×400) with nearest-neighbour scaling, except the 720p renders.

To take screenshots on your board: run `scripts\open_uart.bat COMx`, press **Z** in the game, then run `python tools\frames_from_log.py results\uart_log.txt screenshots\board 3`.
