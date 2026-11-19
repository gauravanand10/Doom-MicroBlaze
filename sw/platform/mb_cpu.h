/* MicroBlaze cache and MSR helpers (no Xilinx BSP needed). */
#ifndef KC705_DOOM_MB_CPU_H
#define KC705_DOOM_MB_CPU_H

#include <stdint.h>

#if defined(MMIO_MOCK)
/* Host unit tests: no MicroBlaze caches. */
static inline void mb_dcache_flush_range(uint32_t a, uint32_t n) { (void)a; (void)n; }
static inline void mb_dcache_invalidate_range(uint32_t a, uint32_t n) { (void)a; (void)n; }
#else

/* Largest cache configured in hw/tcl/create_bd.tcl; loops are sized to
 * cover it. 16-byte steps are the smallest MicroBlaze line, so they are
 * correct for 4-, 8- and 16-word lines alike. */
#define MB_CACHE_MAX_BYTES   65536u
#define MB_CACHE_STEP        16u
#define MB_MSR_ICE           0x20u
#define MB_MSR_DCE           0x80u

static inline void mb_icache_disable(void) { __asm__ volatile ("msrclr r0, 0x20" ::: "memory"); }
static inline void mb_icache_enable(void)  { __asm__ volatile ("msrset r0, 0x20" ::: "memory"); }
static inline void mb_dcache_disable(void) { __asm__ volatile ("msrclr r0, 0x80" ::: "memory"); }
static inline void mb_dcache_enable(void)  { __asm__ volatile ("msrset r0, 0x80" ::: "memory"); }

static inline void mb_icache_invalidate_all(void)
{
    for (uint32_t a = 0; a < MB_CACHE_MAX_BYTES; a += MB_CACHE_STEP)
        __asm__ volatile ("wic %0, r0" :: "r"(a) : "memory");
}

/* Only valid with the data cache disabled (boot): drops every line. */
static inline void mb_dcache_invalidate_all(void)
{
    for (uint32_t a = 0; a < MB_CACHE_MAX_BYTES; a += MB_CACHE_STEP)
        __asm__ volatile ("wdc %0, r0" :: "r"(a) : "memory");
}

/* Write back (write-back cache) any dirty lines covering [addr, addr+len). */
static inline void mb_dcache_flush_range(uint32_t addr, uint32_t len)
{
    uint32_t end = addr + len;
    for (uint32_t a = addr & ~(MB_CACHE_STEP - 1u); a < end; a += MB_CACHE_STEP)
        __asm__ volatile ("wdc.flush %0, r0" :: "r"(a) : "memory");
}

/* Drop cached copies of [addr, addr+len) without writing them back. The range
 * must be line aligned or the neighbours must hold no dirty data. */
static inline void mb_dcache_invalidate_range(uint32_t addr, uint32_t len)
{
    uint32_t end = addr + len;
    for (uint32_t a = addr & ~(MB_CACHE_STEP - 1u); a < end; a += MB_CACHE_STEP)
        __asm__ volatile ("wdc.clear %0, r0" :: "r"(a) : "memory");
}

static inline uint32_t mb_read_esr(void) { uint32_t v; __asm__ volatile ("mfs %0, resr" : "=r"(v)); return v; }
static inline uint32_t mb_read_ear(void) { uint32_t v; __asm__ volatile ("mfs %0, rear" : "=r"(v)); return v; }
static inline uint32_t mb_read_msr(void) { uint32_t v; __asm__ volatile ("mfs %0, rmsr" : "=r"(v)); return v; }

#endif /* MMIO_MOCK */
#endif
