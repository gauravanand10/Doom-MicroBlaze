/*
 * Frame presentation.
 *
 * KC705: DOOM draws 8-bit palette indices into I_VideoBuffer (on-chip LMB).
 * Each frame is copied (64,000 bytes) into the DDR bank that is not being
 * scanned out, the cache lines are written back, the palette (only when DOOM
 * changed it) is written into the inactive hardware palette bank, and a swap
 * is *requested* - the call returns immediately and the hardware flips bank
 * and palette together at the next vblank. Only if the previous swap is still
 * pending (render faster than 60 Hz) does the next present wait for it.
 *
 * QEMU: there is no video hardware; frames are CRC'd and optionally dumped as
 * hex over the UART so tools/frames_from_log.py can rebuild PNGs and compare
 * them with the x86 host build of the same code.
 */
#include <string.h>
#include "board.h"
#include "crc32.h"
#include "mb_cpu.h"
#include "platform.h"

struct rgbx { uint32_t b:8, g:8, r:8, a:8; };   /* engine "struct color" */

static uint32_t g_frames, g_present_us, g_wait_us, g_palette_uploads;
static volatile int g_shot_requested;
static uint32_t g_shots;

static void dump_hex(const char *tag, const uint8_t *p, uint32_t n)
{
    static const char hx[] = "0123456789abcdef";
    char line[2 * 64 + 1];
    console_printf("%s %lu\r\n", tag, (unsigned long)n);
    for (uint32_t i = 0; i < n; i += 64) {
        uint32_t k = n - i < 64 ? n - i : 64;
        for (uint32_t j = 0; j < k; ++j) { line[2*j] = hx[p[i+j] >> 4]; line[2*j+1] = hx[p[i+j] & 15]; }
        console_write(line, 2 * k);
        console_write("\r\n", 2);
    }
}

/* Screenshot over the UART: key Z sets the request; the next presented frame
 * is printed as "SHOT n", then PALHEX (768 RGB bytes) and IMGHEX (64,000
 * index bytes) in hex. tools/frames_from_log.py turns a saved console log
 * into PNGs. At 115200 baud this pauses the game for about 12 seconds. */
void video_request_screenshot(void) { g_shot_requested = 1; }

static void screenshot_if_requested(const uint8_t *frame, const void *palette_colors)
{
    if (!g_shot_requested) return;
    g_shot_requested = 0;
    const struct rgbx *c = palette_colors;
    uint8_t pal[768];
    for (int i = 0; i < 256; ++i) { pal[3*i] = c[i].r; pal[3*i+1] = c[i].g; pal[3*i+2] = c[i].b; }
    console_printf("\r\nSHOT %lu frame %lu\r\n", (unsigned long)g_shots++, (unsigned long)g_frames);
    dump_hex("PALHEX", pal, sizeof(pal));
    dump_hex("IMGHEX", frame, FB_BANK_BYTES);
    console_printf("SHOT done\r\n");
}


#if HAVE_VIDEO_HW
#define VC_CTRL        (VIDEO_CTRL_BASE + 0x00)
#define VC_STATUS      (VIDEO_CTRL_BASE + 0x04)
#define VC_RENDER_BASE (VIDEO_CTRL_BASE + 0x08)
#define VC_PAL_COMMIT  (VIDEO_CTRL_BASE + 0x0C)
#define VC_PAL_ADDR    (VIDEO_CTRL_BASE + 0x14)
#define VC_PAL_RGB     (VIDEO_CTRL_BASE + 0x18)
#define VC_PAL_WRITE   (VIDEO_CTRL_BASE + 0x20)
#define VC_CTRL_SWAP       0x1u
#define VC_CTRL_PALETTE    0x2u
#define VC_CTRL_SCANOUT    0x4u
#define VC_STAT_SWAP_BUSY  0x1u
#define VC_STAT_BANK       0x2u
#define VC_STAT_PAL_BUSY   0x4u
#define VC_TIMEOUT_US      100000u

static int wait_clear(uint32_t mask)
{
    uint32_t t0 = platform_ticks_us();
    while (reg_rd(VC_STATUS) & mask)
        if (platform_ticks_us() - t0 > VC_TIMEOUT_US) return -1;
    return 0;
}

void video_init(void)
{
    /* Clear both banks so the first swap never shows stale DDR contents. */
    memset((void *)FB_BANK0, 0, FB_BANK_BYTES);
    memset((void *)FB_BANK1, 0, FB_BANK_BYTES);
    mb_dcache_flush_range(FB_BANK0, FB_BANK_BYTES);
    mb_dcache_flush_range(FB_BANK1, FB_BANK_BYTES);
    console_printf("Video: 320x200 8-bit indexed, 3x to 1280x720p60 HDMI, banks 0x%08x/0x%08x, status 0x%lx\r\n",
                   FB_BANK0, FB_BANK1, (unsigned long)reg_rd(VC_STATUS));
}

void video_present(const uint8_t *frame, const void *palette_colors, int palette_changed)
{
    screenshot_if_requested(frame, palette_colors);
    uint32_t t0 = platform_ticks_us();
    if (wait_clear(VC_STAT_SWAP_BUSY) != 0)
        console_printf("WARN: video swap stuck (status 0x%lx)\r\n", (unsigned long)reg_rd(VC_STATUS));
    uint32_t t1 = platform_ticks_us();
    g_wait_us += t1 - t0;

    uint32_t dst = reg_rd(VC_RENDER_BASE);
    if (dst != FB_BANK0 && dst != FB_BANK1) {
        console_printf("WARN: bad render base 0x%08lx\r\n", (unsigned long)dst);
        return;
    }
    memcpy((void *)dst, frame, FB_BANK_BYTES);
    mb_dcache_flush_range(dst, FB_BANK_BYTES);

    if (palette_changed) {
        const struct rgbx *c = palette_colors;
        if (wait_clear(VC_STAT_PAL_BUSY) != 0) console_printf("WARN: palette busy\r\n");
        for (uint32_t i = 0; i < 256; ++i) {
            reg_wr(VC_PAL_ADDR, i);
            reg_wr(VC_PAL_RGB, ((uint32_t)c[i].r << 16) | ((uint32_t)c[i].g << 8) | c[i].b);
            reg_wr(VC_PAL_WRITE, 1);
        }
        reg_wr(VC_PAL_COMMIT, 1);
        ++g_palette_uploads;
    }
    reg_wr(VC_CTRL, VC_CTRL_SCANOUT | VC_CTRL_PALETTE | VC_CTRL_SWAP);
    ++g_frames;
    g_present_us += platform_ticks_us() - t1;
}
#else
#ifndef FRAME_DUMP_EVERY
#define FRAME_DUMP_EVERY 0          /* 0: checksums only */
#endif
#ifndef FRAME_LOG
#define FRAME_LOG 1                 /* 0: KC705-equivalent work only (timing) */
#endif
static uint32_t g_pal_crc;

void video_init(void)
{
    console_printf("Video: no display hardware on this board; frames are checksummed\r\n");
}

void video_present(const uint8_t *frame, const void *palette_colors, int palette_changed)
{
    screenshot_if_requested(frame, palette_colors);
    uint32_t t0 = platform_ticks_us();
#if FRAME_LOG == 0
    /* Performance runs: the KC705 per-frame work (copy into a DDR bank and
     * write the cache lines back), no checksums or UART traffic. */
    static uint32_t bank;
    uint32_t dst = bank ? FB_BANK1 : FB_BANK0;
    bank ^= 1u;
    memcpy((void *)dst, frame, FB_BANK_BYTES);
    mb_dcache_flush_range(dst, FB_BANK_BYTES);
    (void)palette_colors;
    if (palette_changed) ++g_palette_uploads;
    ++g_frames;
    g_present_us += platform_ticks_us() - t0;
    return;
#endif
    uint8_t pal[768];
    const struct rgbx *c = palette_colors;
    for (int i = 0; i < 256; ++i) { pal[3*i] = c[i].r; pal[3*i+1] = c[i].g; pal[3*i+2] = c[i].b; }
    if (palette_changed) { g_pal_crc = crc32_update(0, pal, sizeof(pal)); ++g_palette_uploads; }
    console_printf("FRAME %lu %08lx %08lx\r\n", (unsigned long)g_frames,
                   (unsigned long)crc32_update(0, frame, FB_BANK_BYTES), (unsigned long)g_pal_crc);
    if (FRAME_DUMP_EVERY && (g_frames % FRAME_DUMP_EVERY) == 0) {
        dump_hex("PALHEX", pal, sizeof(pal));
        dump_hex("IMGHEX", frame, FB_BANK_BYTES);
    }
    ++g_frames;
    g_present_us += platform_ticks_us() - t0;
}
#endif

void video_report(void)
{
    console_printf("VIDEO frames=%lu present_avg_us=%lu swap_wait_avg_us=%lu palette_uploads=%lu\r\n",
                   (unsigned long)g_frames,
                   (unsigned long)(g_frames ? g_present_us / g_frames : 0),
                   (unsigned long)(g_frames ? g_wait_us / g_frames : 0),
                   (unsigned long)g_palette_uploads);
}
