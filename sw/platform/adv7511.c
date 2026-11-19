/*
 * ADV7511 HDMI transmitter bring-up over the KC705 main I2C bus.
 * Path: AXI IIC (dynamic controller mode, polled) -> PCA9548 mux at 0x74,
 * channel 5 (mask 0x20) -> ADV7511 at 7-bit address 0x39. The register table
 * (adv7511_regs.h) is the project's existing, documented configuration:
 * 16-bit YCbCr 4:2:2, separate syncs, style 1, CSC to full-range RGB, HDMI.
 * The ADV7511 drops its settings while hot-plug detect is low, so
 * adv7511_service() re-applies the table whenever a monitor (re)appears.
 */
#include "board.h"
#include "platform.h"
#include "adv7511_regs.h"

#if HAVE_IIC
#define IIC_ISR      (IIC_BASE + 0x020)
#define IIC_SOFTR    (IIC_BASE + 0x040)
#define IIC_CR       (IIC_BASE + 0x100)
#define IIC_SR       (IIC_BASE + 0x104)
#define IIC_TX_FIFO  (IIC_BASE + 0x108)
#define IIC_RX_FIFO  (IIC_BASE + 0x10C)
#define IIC_RX_PIRQ  (IIC_BASE + 0x120)
#define CR_EN        0x01u
#define CR_TXFIFO_RST 0x02u
#define SR_BB        0x04u
#define SR_RX_EMPTY  0x40u
#define SR_TX_EMPTY  0x80u
#define ISR_ARB_LOST 0x01u
#define ISR_TX_ERR   0x02u
#define TX_START     0x100u
#define TX_STOP      0x200u
#define IIC_TIMEOUT_US 20000u

#define PCA9548_ADDR 0x74u
#define PCA9548_HDMI 0x20u
#define ADV7511_ADDR 0x39u

static void iic_reset(void)
{
    reg_wr(IIC_SOFTR, 0xAu);
    reg_wr(IIC_RX_PIRQ, 0x0Fu);
    reg_wr(IIC_CR, CR_TXFIFO_RST);
    reg_wr(IIC_CR, CR_EN);
    reg_wr(IIC_ISR, reg_rd(IIC_ISR));
}

static int iic_wait_idle(void)
{
    uint32_t t0 = platform_ticks_us();
    while ((reg_rd(IIC_SR) & (SR_BB | SR_TX_EMPTY)) != SR_TX_EMPTY)
        if (platform_ticks_us() - t0 > IIC_TIMEOUT_US) return -1;
    return 0;
}

static int iic_finish(void)
{
    int rc = iic_wait_idle();
    uint32_t isr = reg_rd(IIC_ISR);
    if (rc != 0 || (isr & (ISR_TX_ERR | ISR_ARB_LOST))) {
        iic_reset();
        return -1;
    }
    return 0;
}

static int iic_write(uint8_t addr, const uint8_t *data, unsigned n)
{
    if (iic_wait_idle() != 0) iic_reset();
    reg_wr(IIC_ISR, reg_rd(IIC_ISR));
    reg_wr(IIC_TX_FIFO, TX_START | ((uint32_t)addr << 1));
    for (unsigned i = 0; i < n; ++i)
        reg_wr(IIC_TX_FIFO, (i + 1 == n ? TX_STOP : 0u) | data[i]);
    return iic_finish();
}

/* Finish a dynamic-mode read. The controller NACKs the last received byte,
 * as I2C requires, and that sets ISR "transmit error" too (see the Linux
 * i2c-xiic driver), so the flag cannot tell success from failure here.
 * Instead: wait until the transfer is over (bus free, TX FIFO empty); data in
 * the RX FIFO means the slave answered, an empty FIFO means it did not. */
static int iic_read_finish(uint8_t *value)
{
    uint32_t t0 = platform_ticks_us();
    while ((reg_rd(IIC_SR) & (SR_BB | SR_TX_EMPTY)) != SR_TX_EMPTY)
        if (platform_ticks_us() - t0 > IIC_TIMEOUT_US) {
            iic_reset();
            return -1;
        }
    if (reg_rd(IIC_SR) & SR_RX_EMPTY) {
        iic_reset();
        return -1;
    }
    *value = (uint8_t)reg_rd(IIC_RX_FIFO);
    reg_wr(IIC_ISR, reg_rd(IIC_ISR));
    return 0;
}

static int iic_read_reg(uint8_t addr, uint8_t reg, uint8_t *value)
{
    if (iic_wait_idle() != 0) iic_reset();
    reg_wr(IIC_ISR, reg_rd(IIC_ISR));
    reg_wr(IIC_TX_FIFO, TX_START | ((uint32_t)addr << 1));
    reg_wr(IIC_TX_FIFO, reg);
    reg_wr(IIC_TX_FIFO, TX_START | ((uint32_t)addr << 1) | 1u);  /* repeated start */
    reg_wr(IIC_TX_FIFO, TX_STOP | 1u);                            /* read 1 byte */
    return iic_read_finish(value);
}

/* Plain read of one byte from a device without a register pointer
 * (PCA9548: returns its channel mask). */
static int iic_read1(uint8_t addr, uint8_t *value)
{
    if (iic_wait_idle() != 0) iic_reset();
    reg_wr(IIC_ISR, reg_rd(IIC_ISR));
    reg_wr(IIC_TX_FIFO, TX_START | ((uint32_t)addr << 1) | 1u);
    reg_wr(IIC_TX_FIFO, TX_STOP | 1u);
    return iic_read_finish(value);
}

static void iic_dump(const char *when)
{
    console_printf("  AXI IIC %s: CR=0x%02lx SR=0x%02lx ISR=0x%02lx\r\n", when,
                   (unsigned long)reg_rd(IIC_CR), (unsigned long)reg_rd(IIC_SR),
                   (unsigned long)reg_rd(IIC_ISR));
}

/* List every 7-bit address on the selected mux channel that acknowledges a
 * one-byte read (non-intrusive). Skips the mux itself. */
static void iic_scan(void)
{
    uint8_t v;
    int found = 0;
    console_printf("  I2C scan of PCA9548 channel 5:");
    for (uint8_t a = 0x08; a < 0x78; ++a) {
        if (a == PCA9548_ADDR) continue;
        if (iic_read1(a, &v) == 0) { console_printf(" 0x%02x", a); ++found; }
    }
    console_printf(found ? "\r\n" : " nothing answered\r\n");
}

static int adv_wr(uint8_t reg, uint8_t val)
{
    uint8_t b[2] = {reg, val};
    for (int retry = 0; retry < 3; ++retry)
        if (iic_write(ADV7511_ADDR, b, 2) == 0) return 0;
    return -1;
}

static int g_hpd_last = -1;

int adv7511_init(void)
{
    uint8_t mux = PCA9548_HDMI, mux_rb = 0, rev = 0, hpd = 0;
    unsigned ok = 0;
    iic_reset();
    if (iic_write(PCA9548_ADDR, &mux, 1) != 0) {
        console_printf("ADV7511: PCA9548 mux at 0x74 did not ACK\r\n");
        iic_dump("after mux write");
        return -1;
    }
    if (iic_read1(PCA9548_ADDR, &mux_rb) == 0)
        console_printf("ADV7511: PCA9548 channel mask reads back 0x%02x (want 0x20)\r\n", mux_rb);
    else {
        console_printf("ADV7511: PCA9548 read-back failed (I2C read path)\r\n");
        iic_dump("after mux read");
    }
    int have_rev = iic_read_reg(ADV7511_ADDR, 0x00, &rev) == 0;
    if (!have_rev) {
        console_printf("ADV7511: register read at 0x39 failed; trying the writes anyway\r\n");
        iic_dump("after 0x39 read");
    }
    /* Writes are attempted even if the read failed: they are what matter. */
    for (unsigned i = 0; i < KC705_ADV7511_INIT_COUNT; ++i)
        if (adv_wr(kc705_adv7511_init[i].reg, kc705_adv7511_init[i].value) == 0) ++ok;
    if (ok == 0) {
        console_printf("ADV7511: no register write was acknowledged at 0x39\r\n");
        iic_dump("after writes");
        iic_scan();
        return -2;
    }
    if (iic_read_reg(ADV7511_ADDR, 0x42, &hpd) == 0) g_hpd_last = (hpd >> 6) & 1;
    console_printf("ADV7511: %u/%u registers written, rev %s0x%02x, HPD %s\r\n", ok,
                   (unsigned)KC705_ADV7511_INIT_COUNT, have_rev ? "" : "unread ", rev,
                   g_hpd_last == 1 ? "high (monitor present)" : "low/unknown (no monitor yet)");
    return ok == KC705_ADV7511_INIT_COUNT ? 0 : -3;
}

int adv7511_service(void)
{
    uint8_t v;
    if (iic_read_reg(ADV7511_ADDR, 0x42, &v) != 0) {
        /* HPD unreadable: re-send the set-up blindly so a monitor plugged in
         * later still gets a configured transmitter (writes are idempotent). */
        for (unsigned i = 0; i < KC705_ADV7511_INIT_COUNT; ++i)
            adv_wr(kc705_adv7511_init[i].reg, kc705_adv7511_init[i].value);
        return -1;
    }
    int hpd = (v >> 6) & 1;
    if (hpd && g_hpd_last != 1) {
        console_printf("ADV7511: monitor connected, re-initialising\r\n");
        adv7511_init();
    }
    g_hpd_last = hpd;
    return hpd;
}
#else
int adv7511_init(void) { return 0; }
int adv7511_service(void) { return 0; }
#endif
