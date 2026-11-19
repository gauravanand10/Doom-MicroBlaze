/* Free-running 32-bit AXI Timer 0 (up-count, auto-reload) as the time base. */
#include "board.h"
#include "platform.h"

#define TCSR0 (TIMER_BASE + 0x00)
#define TLR0  (TIMER_BASE + 0x04)
#define TCR0  (TIMER_BASE + 0x08)
#define TCSR_ARHT 0x10u
#define TCSR_LOAD 0x20u
#define TCSR_ENT  0x80u
#define CYC_PER_MS (CPU_CLOCK_HZ / 1000u)
#define CYC_PER_US (CPU_CLOCK_HZ / 1000000u)

static uint32_t g_last, g_ms, g_us, g_rem_ms, g_rem_us;

void platform_timer_init(void)
{
    reg_wr(TCSR0, 0);
    reg_wr(TLR0, 0);
    reg_wr(TCSR0, TCSR_LOAD);
    reg_wr(TCSR0, TCSR_ENT | TCSR_ARHT);
    g_last = reg_rd(TCR0);
}

/* Must be called at least every 42 s (2^32 cycles at 100 MHz); DOOM polls
 * the clock many times per frame, so the 32-bit counter never laps unseen. */
static void timer_update(void)
{
    uint32_t now = reg_rd(TCR0);
    uint32_t delta = now - g_last;
    g_last = now;
    g_rem_ms += delta;
    if (g_rem_ms >= CYC_PER_MS) { uint32_t q = g_rem_ms / CYC_PER_MS; g_ms += q; g_rem_ms -= q * CYC_PER_MS; }
    g_rem_us += delta;
    if (g_rem_us >= CYC_PER_US) { uint32_t q = g_rem_us / CYC_PER_US; g_us += q; g_rem_us -= q * CYC_PER_US; }
}

uint32_t platform_ticks_ms(void) { timer_update(); return g_ms; }
uint32_t platform_ticks_us(void) { timer_update(); return g_us; }
