/* Polled UART console: AXI UART Lite on the KC705, 16550 under QEMU. */
#include <stdarg.h>
#include <stdio.h>
#include "board.h"
#include "platform.h"

#if defined(BOARD_KC705)
#define UL_RX    (UARTLITE_BASE + 0x0)
#define UL_TX    (UARTLITE_BASE + 0x4)
#define UL_STAT  (UARTLITE_BASE + 0x8)
#define UL_CTRL  (UARTLITE_BASE + 0xC)
#define UL_RX_VALID 0x01u
#define UL_TX_FULL  0x08u

void console_init(void) { reg_wr(UL_CTRL, 0x3u); /* reset both FIFOs */ }

void console_putc(char c)
{
    while (reg_rd(UL_STAT) & UL_TX_FULL) { }
    reg_wr(UL_TX, (uint8_t)c);
}

int console_getc_nonblock(void)
{
    return (reg_rd(UL_STAT) & UL_RX_VALID) ? (int)(reg_rd(UL_RX) & 0xffu) : -1;
}
#else
#define U_RBR (UART16550_BASE + 0x00)
#define U_THR (UART16550_BASE + 0x00)
#define U_LSR (UART16550_BASE + 0x14)

void console_init(void) { }

void console_putc(char c)
{
    while (!(reg_rd(U_LSR) & 0x20u)) { }
    reg_wr(U_THR, (uint8_t)c);
}

int console_getc_nonblock(void)
{
    return (reg_rd(U_LSR) & 0x01u) ? (int)(reg_rd(U_RBR) & 0xffu) : -1;
}
#endif

void console_write(const void *buf, size_t len)
{
    const char *s = buf;
    for (size_t i = 0; i < len; ++i) {
        if (s[i] == '\n' && (i == 0 || s[i - 1] != '\r')) console_putc('\r');
        console_putc(s[i]);
    }
}

size_t console_read(void *buf, size_t len)
{
    char *d = buf;
    size_t n = 0;
    while (n < len) {
        int c = console_getc_nonblock();
        if (c < 0) { if (n) break; continue; }
        d[n++] = (char)c;
        if (c == '\r' || c == '\n') break;
    }
    return n;
}

void console_printf(const char *fmt, ...)
{
    char buf[256];
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    if (n > (int)sizeof(buf) - 1) n = sizeof(buf) - 1;
    if (n > 0) console_write(buf, (size_t)n);
}

/* Xilinx-toolchain libc hooks, harmless elsewhere. */
void outbyte(char c) { console_putc(c); }
char inbyte(void) { int c; while ((c = console_getc_nonblock()) < 0) { } return (char)c; }
