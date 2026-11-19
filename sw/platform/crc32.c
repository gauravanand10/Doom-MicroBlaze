/* Bitwise-table CRC-32 (IEEE 802.3), shared by the target and host builds
 * so their per-frame checksums can be compared line by line. */
#include <stddef.h>
#include <stdint.h>
#include "crc32.h"

static uint32_t g_table[256];

static void crc32_init(void)
{
    for (uint32_t i = 0; i < 256; ++i) {
        uint32_t c = i;
        for (int k = 0; k < 8; ++k) c = (c & 1u) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
        g_table[i] = c;
    }
}

uint32_t crc32_update(uint32_t crc, const void *data, size_t len)
{
    const uint8_t *p = data;
    if (g_table[1] == 0) crc32_init();
    crc = ~crc;
    while (len--) crc = g_table[(crc ^ *p++) & 0xffu] ^ (crc >> 8);
    return ~crc;
}
