# Tests

| File | Purpose | Run with |
|---|---|---|
| `kc705_driver_test.c` | runs the KC705 drivers (`video.c`, `adv7511.c`, `input.c`) on the host against behavioural models of the video control block, the AXI IIC controller, the PCA9548 and the ADV7511 | `sim/run_driver_test.sh` |
| `reference_models.c` | C reference models; writes the RGB→YCbCr vectors used by `tb_rgb_ycbcr422` | `sim/run_rtl_sims.sh` |
