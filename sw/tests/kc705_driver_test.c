/*
 * Host unit test of the KC705-only firmware drivers (video.c, adv7511.c,
 * input.c) against behavioural models of the project's AXI video-control
 * block + scanout (hw/rtl/axi_video_ctrl.sv, kc705_video_system.sv) and the
 * AXI IIC controller in dynamic mode with a PCA9548 and an ADV7511.
 * Build/run: sim/run_driver_test.sh  (32-bit host; DDR banks are mmap'd at
 * their real addresses so the driver code runs unmodified).
 */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include "board.h"
#include "platform.h"
#include "doomkeys.h"

#define CHECK(c, ...) do { if (!(c)) { printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); exit(1); } } while (0)

/* ---------------------------------------------------------- time/console */
static uint32_t g_us;
uint32_t platform_ticks_us(void) { return g_us += 3; }
uint32_t platform_ticks_ms(void) { return platform_ticks_us() / 1000u; }
void console_printf(const char *fmt, ...) { va_list ap; va_start(ap, fmt); vprintf(fmt, ap); va_end(ap); }
void console_write(const void *buf, size_t len) { fwrite(buf, 1, len, stdout); }
static const char *g_uart_in = "";
int console_getc_nonblock(void) { return *g_uart_in ? (unsigned char)*g_uart_in++ : -1; }

/* ------------------------------------------------- video control model */
static struct {
    int display_bank, swap_pending, swap_countdown, pal_pending, pal_countdown;
    int scanout, palette_enable, swaps, render_reads_while_pending;
    uint32_t pal_addr, pal_rgb, pal_active[256], pal_inactive[256];
} V;
static uint8_t g_shown[FB_BANK_BYTES];
static uint32_t g_shown_pal[256];

static void vblank(void)
{
    if (V.swap_pending && --V.swap_countdown <= 0) {
        V.display_bank ^= 1; V.swap_pending = 0; ++V.swaps;
        memcpy(g_shown, (void *)(V.display_bank ? FB_BANK1 : FB_BANK0), FB_BANK_BYTES);
        memcpy(g_shown_pal, V.pal_active, sizeof(g_shown_pal));
    }
    if (V.pal_pending && --V.pal_countdown <= 0) {
        uint32_t t[256];
        memcpy(t, V.pal_active, sizeof(t));
        memcpy(V.pal_active, V.pal_inactive, sizeof(t));
        memcpy(V.pal_inactive, t, sizeof(t));
        V.pal_pending = 0;
        memcpy(g_shown_pal, V.pal_active, sizeof(g_shown_pal));
    }
}

/* -------------------------------------------- AXI IIC + I2C devices model */
static struct {
    uint32_t isr; uint8_t rx[16]; int rx_n;
    int in_txn, addr, is_read, nbytes, adv_reg_ptr, mux;
    uint8_t buf[8];
    int writes_logged;
    char log[64][32];
} I;
static uint8_t g_adv_regs[256];

static void iic_tx(uint32_t v)
{
    if (v & 0x100u) {                         /* (repeated) start + address */
        I.in_txn = 1; I.addr = (v >> 1) & 0x7f; I.is_read = v & 1; I.nbytes = 0;
        int ack = (I.addr == 0x74) || (I.addr == 0x39 && I.mux == 0x20);
        if (!ack) I.isr |= 0x02u;
        return;
    }
    if (I.is_read) {                          /* stop|count: read count bytes */
        int count = v & 0xff;
        if (!(I.isr & 0x02u))
            for (int k = 0; k < count; ++k)
                I.rx[I.rx_n++] = I.addr == 0x74 ? (uint8_t)I.mux : g_adv_regs[I.adv_reg_ptr++ & 0xff];
        I.isr |= 0x02u;   /* like AXI IIC: the master's NACK of the last byte sets "TX error" */
    } else {
        I.buf[I.nbytes++] = (uint8_t)v;
    }
    if (v & 0x200u) {                         /* stop: transaction complete */
        if (!I.is_read && !(I.isr & 0x02u)) {
            if (I.addr == 0x74) I.mux = I.buf[0];
            if (I.addr == 0x39) {
                if (I.nbytes == 1) I.adv_reg_ptr = I.buf[0];
                if (I.nbytes == 2) g_adv_regs[I.buf[0]] = I.buf[1];
            }
            if (I.nbytes != 1 || I.addr == 0x74) {
                char *p = I.log[I.writes_logged++ % 64];
                /* Vector format: count, address byte, two payload bytes (00-padded). */
                p += sprintf(p, "%d %02X", I.nbytes, I.addr << 1);
                for (int k = 0; k < 2; ++k) p += sprintf(p, " %02X", k < I.nbytes ? I.buf[k] : 0);
            }
        }
        I.in_txn = 0;
    } else if (!I.is_read && I.addr == 0x39 && I.nbytes == 1) {
        I.adv_reg_ptr = I.buf[0];             /* register pointer before Sr */
    }
}

static uint32_t g_buttons;

void mock_reg_wr(uint32_t a, uint32_t v)
{
    switch (a) {
    case VIDEO_CTRL_BASE + 0x00:
        V.palette_enable = (v >> 1) & 1; V.scanout = (v >> 2) & 1;
        if ((v & 1) && !V.swap_pending) { V.swap_pending = 1; V.swap_countdown = 3; }
        return;
    case VIDEO_CTRL_BASE + 0x0C: if ((v & 1) && !V.pal_pending) { V.pal_pending = 1; V.pal_countdown = 3; } return;
    case VIDEO_CTRL_BASE + 0x14: V.pal_addr = v & 0xff; return;
    case VIDEO_CTRL_BASE + 0x18: V.pal_rgb = v & 0xffffff; return;
    case VIDEO_CTRL_BASE + 0x20: if (v & 1) V.pal_inactive[V.pal_addr] = V.pal_rgb; return;
    case IIC_BASE + 0x020: I.isr &= ~v; return;
    case IIC_BASE + 0x040: memset(&I.rx, 0, sizeof(I.rx)); I.rx_n = 0; I.isr = 0; return;
    case IIC_BASE + 0x108: iic_tx(v); return;
    default: return;                          /* CR, RX_PIRQ, GPIO TRI, ... */
    }
}

uint32_t mock_reg_rd(uint32_t a)
{
    switch (a) {
    case VIDEO_CTRL_BASE + 0x04:
        vblank();                             /* time passes while software polls */
        return (V.pal_pending ? 4u : 0u) | (V.display_bank ? 2u : 0u) | (V.swap_pending ? 1u : 0u);
    case VIDEO_CTRL_BASE + 0x08:
        if (V.swap_pending) ++V.render_reads_while_pending;
        return V.display_bank ? FB_BANK0 : FB_BANK1;
    case IIC_BASE + 0x020: return I.isr;
    case IIC_BASE + 0x104: return 0x80u | (I.rx_n ? 0u : 0x40u);   /* TX empty, bus idle */
    case IIC_BASE + 0x10C: { uint8_t b = I.rx[0]; memmove(I.rx, I.rx + 1, 15); --I.rx_n; return b; }
    case GPIO_BUTTONS_BASE: return g_buttons;
    default: return 0;
    }
}

struct rgbx { uint32_t b:8, g:8, r:8, a:8; };

int main(int argc, char **argv)
{
    void *m = mmap((void *)FB_BANK0, 0x80000, PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0);
    CHECK(m == (void *)FB_BANK0, "cannot map DDR banks at 0x%08x (run as 32-bit)", FB_BANK0);

    /* --- video: first frame with a palette, second without */
    static uint8_t a[FB_BANK_BYTES], b[FB_BANK_BYTES];
    static struct rgbx pal[256];
    for (int i = 0; i < FB_BANK_BYTES; ++i) { a[i] = (uint8_t)(i * 7); b[i] = (uint8_t)(i * 13 + 5); }
    for (int i = 0; i < 256; ++i) { pal[i].r = i; pal[i].g = 255 - i; pal[i].b = i ^ 0x5a; }
    video_init();
    CHECK(!V.scanout, "scanout must stay off (colour bars) until the first frame");
    video_present(a, pal, 1);
    CHECK(V.scanout && V.palette_enable, "scanout/palette enable not set");
    CHECK(V.swap_pending && V.pal_pending, "swap and palette commit must be requested together");
    video_present(b, pal, 0);                 /* waits for the first swap, then reuses the other bank */
    CHECK(V.swaps == 1, "second present must wait for the first swap (swaps=%d)", V.swaps);
    CHECK(memcmp(g_shown, a, FB_BANK_BYTES) == 0, "first displayed frame differs from frame A");
    for (int i = 0; i < 256; ++i)
        CHECK(g_shown_pal[i] == (((uint32_t)pal[i].r << 16) | ((uint32_t)pal[i].g << 8) | pal[i].b),
              "palette entry %d wrong: %06x", i, g_shown_pal[i]);
    for (int k = 0; k < 10; ++k) mock_reg_rd(VIDEO_CTRL_BASE + 0x04);
    CHECK(V.swaps == 2 && memcmp(g_shown, b, FB_BANK_BYTES) == 0, "second frame not displayed after swap");
    CHECK(V.render_reads_while_pending == 0, "render base read while a swap was pending (tearing risk)");
    printf("video: 2 frames double-buffered, palette committed with the frame, bars until first frame\n");

    /* --- ADV7511 bring-up must match the RTL bench's I2C vectors */
    g_adv_regs[0x00] = 0x14; g_adv_regs[0x42] = 0x40;   /* revision, HPD high */
    CHECK(adv7511_init() == 0, "adv7511_init failed");
    FILE *f = fopen(argc > 1 ? argv[1] : "adv7511_packets.hex", "r");
    CHECK(f != NULL, "missing adv7511_packets.hex");
    char line[64]; int n = 0;
    while (fgets(line, sizeof(line), f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (!*line) continue;
        CHECK(n < I.writes_logged, "driver sent only %d write transactions", I.writes_logged);
        CHECK(strcmp(line, I.log[n]) == 0, "I2C write %d: expected '%s' got '%s'", n, line, I.log[n]);
        ++n;
    }
    fclose(f);
    CHECK(n == I.writes_logged, "driver sent %d writes, vectors have %d", I.writes_logged, n);
    CHECK(g_adv_regs[0x41] == 0x00 && g_adv_regs[0x15] == 0x01 && g_adv_regs[0xAF] == 0x02, "ADV7511 registers not programmed");
    /* hot-plug: HPD low then high must re-run the table */
    g_adv_regs[0x42] = 0x00; adv7511_service();
    int before = I.writes_logged; g_adv_regs[0x41] = 0x40; g_adv_regs[0x42] = 0x40;
    adv7511_service();
    CHECK(I.writes_logged == before + n && g_adv_regs[0x41] == 0x00, "no re-init after hot-plug");
    printf("adv7511: %d I2C writes identical to the RTL bench vectors; re-initialises on hot-plug\n", n);

    /* --- input: buttons and terminal keys */
    int pressed; unsigned char key;
    input_init();
    g_buttons = 1u << 1;                      /* N pressed */
    CHECK(input_poll(&pressed, &key) && pressed && key == KEY_UPARROW, "N button -> forward");
    g_buttons = 0;
    CHECK(input_poll(&pressed, &key) && !pressed && key == KEY_UPARROW, "N release");
    g_buttons = 1u;                           /* C pressed: fire + use + enter */
    int got = 0;
    while (input_poll(&pressed, &key)) got |= (key == KEY_FIRE) | (key == KEY_USE) << 1 | (key == KEY_ENTER) << 2;
    CHECK(got == 7, "centre button must send fire, use and enter (%d)", got);
    g_buttons = 0; while (input_poll(&pressed, &key)) { }
    g_uart_in = "\x1b[D";
    CHECK(input_poll(&pressed, &key) && pressed && key == KEY_LEFTARROW, "ANSI left arrow");
    g_us += 600000u;                          /* no autorepeat: key is released */
    CHECK(input_poll(&pressed, &key) && !pressed && key == KEY_LEFTARROW, "auto-release");
    printf("input: buttons, ANSI arrows and auto-release OK\n");
    printf("PASS kc705_driver_test\n");
    return 0;
}
