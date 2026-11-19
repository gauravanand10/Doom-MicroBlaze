#ifndef KC705_ADV7511_INIT_H
#define KC705_ADV7511_INIT_H

#include <stdint.h>

typedef struct {
    uint8_t reg;
    uint8_t value;
} kc705_adv7511_reg_t;

/*
 * Analog Devices ADV7511 Programming Guide Rev. G, Quick Start and Tables 14,
 * 18, and 59. The part is configured for 1x-clock YCbCr 4:2:2, separate syncs,
 * 8-bit components, style 1 pin mapping, right justification, 16:9 input, and
 * RGB output. Register 0x16 selects 4:4:4 RGB on the HDMI output.
 * The AXI video converter emits D[15:8]=Cb/Cr and D[7:0]=Y, which matches the
 * guide's style 1 mapping. 0x18..0x2f are the guide's default SDTV limited-range
 * YCbCr-to-RGB matrix; the project emits BT.601 limited-range YCbCr.
 * This explicit table is original project configuration, not copied source.
 * First select PCA9548 channel 0 at 0x74, then send this table to 7-bit 0x39.
 * Board behavior remains unverified until the KC705 is tested.
 */
static const kc705_adv7511_reg_t kc705_adv7511_init[] = {
    {0x98, 0x03}, {0x9a, 0xe0}, {0x9c, 0x30}, {0x9d, 0x61},
    {0xa2, 0xa4}, {0xa3, 0xa4}, {0xe0, 0xd0}, {0xf9, 0x00},
    {0x41, 0x00},                 /* transmitter power-up */
    {0x15, 0x01},                 /* ID 1: 4:2:2 with separate syncs, 1x clock */
    {0x16, 0x38},                 /* 8-bit, style-1 input, 4:4:4 HDMI output */
    {0x48, 0x08},                 /* right-justified input data */
    {0x17, 0x02},                 /* 16:9 input aspect ratio */
    {0x19, 0x69}, {0x1a, 0x04}, {0x1b, 0xac}, {0x1c, 0x00},
    {0x1d, 0x00}, {0x1e, 0x1c}, {0x1f, 0x81},
    {0x20, 0x1c}, {0x21, 0xbc}, {0x22, 0x04}, {0x23, 0xad},
    {0x24, 0x1e}, {0x25, 0x6e}, {0x26, 0x02}, {0x27, 0x20},
    {0x28, 0x1f}, {0x29, 0xfe}, {0x2a, 0x04}, {0x2b, 0xad},
    {0x2c, 0x08}, {0x2d, 0x1a}, {0x2e, 0x1b}, {0x2f, 0xa9},
    {0x18, 0xe6},                 /* enable CSC and select SDTV limited->full */
    {0xaf, 0x02}                  /* HDMI mode, HDCP disabled */
};

#define KC705_ADV7511_INIT_COUNT \
    (sizeof(kc705_adv7511_init) / sizeof(kc705_adv7511_init[0]))

#endif
