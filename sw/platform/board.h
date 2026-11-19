/*
 * Board selection. Exactly one of BOARD_KC705, BOARD_QEMU must be defined.
 *  - BOARD_KC705: the real KC705 MicroBlaze system built by hw/tcl.
 *  - BOARD_QEMU : QEMU "petalogix-ml605" little-endian MicroBlaze, used to run
 *                 the very same ELF code without the board (no video hardware;
 *                 frames are checksummed / dumped over the UART instead).
 * Addresses here must match hw/tcl/create_bd.tcl, which pins them and
 * aborts the build if Vivado assigns anything different.
 */
#ifndef KC705_DOOM_BOARD_H
#define KC705_DOOM_BOARD_H

#ifndef LINKER_SCRIPT
#include <stdint.h>
#endif

#define CPU_CLOCK_HZ        100000000   /* MIG ui_addn_clk_0 */

#if defined(BOARD_KC705)
#define BOARD_NAME          "KC705"
#define LMB_BASE            0x00000000
#define LMB_SIZE            0x00020000  /* 128 KiB */
#define DDR_BASE            0x80000000
#define GPIO_BUTTONS_BASE   0x40000000
#define GPIO_LED_BASE       0x40010000
#define UARTLITE_BASE       0x40600000
#define IIC_BASE            0x40800000
#define INTC_BASE           0x41200000
#define TIMER_BASE          0x41C00000
#define BLIT_BASE           0x44A00000
#define VIDEO_CTRL_BASE     0x44A10000
#define HAVE_VIDEO_HW       1
#define HAVE_GPIO           1
#define HAVE_IIC            1
#define HAVE_BLITTER        1
/* Scanout banks are fixed in kc705_video_system (FRAME_BASE/SPACING). */
#define FB_BANK0            0x80100000
#define FB_BANK1            0x80140000
/* Optional user WAD (e.g. registered doom.wad) loaded by scripts/load_wad.tcl. */
#define EXT_WAD_LEN_ADDR    0xAFFFFFFC
#define EXT_WAD_ADDR        0xB0000000
#define EXT_WAD_MAX         0x06000000

#elif defined(BOARD_QEMU)
#define BOARD_NAME          "QEMU petalogix-ml605"
#define LMB_BASE            0x00000000
#define LMB_SIZE            0x00020000
#define DDR_BASE            0x50000000
#define UART16550_BASE      0x83E01000  /* regshift 2 */
#define TIMER_BASE          0x83C00000  /* xps-timer == axi_timer registers */
#define HAVE_VIDEO_HW       0
#define HAVE_GPIO           0
#define HAVE_IIC            0
#define HAVE_BLITTER        0
#define FB_BANK0            0x50100000
#define FB_BANK1            0x50140000
#define EXT_WAD_LEN_ADDR    0x5BFFFFFC
#define EXT_WAD_ADDR        0x5C000000
#define EXT_WAD_MAX         0x03000000
#else
#error "Define BOARD_KC705 or BOARD_QEMU"
#endif

#define FB_BANK_BYTES       (320 * 200)  /* 8-bit indexed frame */

#if defined(MMIO_MOCK)
/* Host unit tests (sw/tests/kc705_driver_test.c) route MMIO to device models. */
void mock_reg_wr(uint32_t addr, uint32_t v);
uint32_t mock_reg_rd(uint32_t addr);
static inline void reg_wr(uint32_t addr, uint32_t v) { mock_reg_wr(addr, v); }
static inline uint32_t reg_rd(uint32_t addr) { return mock_reg_rd(addr); }
#elif !defined(LINKER_SCRIPT)
static inline void reg_wr(uint32_t addr, uint32_t v) { *(volatile uint32_t *)addr = v; }
static inline uint32_t reg_rd(uint32_t addr) { return *(volatile uint32_t *)addr; }
#endif

#endif
