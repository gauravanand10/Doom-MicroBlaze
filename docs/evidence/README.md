# Verification evidence

Produced by `sim/verify_all.sh`. See [../VERIFICATION.md](../VERIFICATION.md) for what each check means.

| File | Content |
|---|---|
| `rtl_regression.txt` | results of the 12 RTL testbenches (Icarus Verilog) |
| `driver_test.txt` | KC705 driver unit test against device models |
| `frame_compare.txt` | MicroBlaze (QEMU) vs x86: 5,065/5,065 frames identical |
| `host_x86_frames.log` | per-frame image/palette CRC-32, x86 build |
| `qemu_microblaze_uart.log` | MicroBlaze UART log with the same CRC lines |
| `qemu_icount_timing.txt` | instruction-count timing run (1.79 M instructions/frame) |
| `doom_frame_rtl.txt` | 1280×720 RTL scanout of a MicroBlaze frame: 921,600/921,600 words match |
| `hdmi_720p_decoded_frame_01000.png` | that RTL HDMI capture decoded to RGB |
