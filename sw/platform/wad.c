/*
 * IWAD provisioning. Two sources, chosen at build time:
 *  - WAD_EMBEDDED (default): the WAD is linked into the ELF (wad_blob.S), so a
 *    single "dow doom.elf" puts game and data on the board.
 *  - otherwise: scripts/load_wad.tcl writes a length word and the WAD bytes to
 *    DDR (EXT_WAD_LEN_ADDR / EXT_WAD_ADDR); use this for doom.wad / doom2.wad.
 * The WAD is registered in the RAM file system under its canonical name and
 * served to the engine memory-mapped (W_CacheLumpNum returns pointers into it,
 * no copies). This file replaces the engine's w_file_stdc.c.
 */
#include <string.h>
#include "board.h"
#include "mb_cpu.h"
#include "platform.h"
#include "w_file.h"

#ifdef WAD_EMBEDDED
extern const uint8_t wad_blob[], wad_blob_end[];
#endif

static char g_wad_name[16] = "doom1.wad";
static const char *g_game_version;

static uint32_t rd32(const uint8_t *p) { return p[0] | (p[1] << 8) | (p[2] << 16) | ((uint32_t)p[3] << 24); }

static int has_lump(const uint8_t *wad, uint32_t len, const char *name)
{
    uint32_t n = rd32(wad + 4), dir = rd32(wad + 8);
    for (uint32_t i = 0; i < n; ++i) {
        const uint8_t *e = wad + dir + i * 16u;
        if (strncmp((const char *)e + 8, name, 8) == 0) return 1;
    }
    (void)len;
    return 0;
}

/* DEMO1's first byte is the engine version that recorded it (108 = v1.8). */
static const char *demo_game_version(const uint8_t *wad)
{
    uint32_t n = rd32(wad + 4), dir = rd32(wad + 8);
    for (uint32_t i = 0; i < n; ++i) {
        const uint8_t *e = wad + dir + i * 16u;
        if (strncmp((const char *)e + 8, "DEMO1", 8) == 0 && rd32(e + 4) > 0) {
            switch (wad[rd32(e)]) {
            case 106: return "1.666";
            case 107: return "1.7";
            case 108: return "1.8";
            default: return NULL;   /* 109: the engine default (1.9) */
            }
        }
    }
    return NULL;
}

static int wad_valid(const uint8_t *wad, uint32_t len)
{
    if (len < 12u || (memcmp(wad, "IWAD", 4) != 0 && memcmp(wad, "PWAD", 4) != 0)) return 0;
    uint32_t n = rd32(wad + 4), dir = rd32(wad + 8);
    return n < 65536u && dir <= len && n * 16u <= len - dir;
}

int wad_install(void)
{
    const uint8_t *wad;
    uint32_t len;
#ifdef WAD_EMBEDDED
    wad = wad_blob;
    len = (uint32_t)(wad_blob_end - wad_blob);
#else
    mb_dcache_invalidate_range(EXT_WAD_LEN_ADDR, 4);
    len = *(volatile uint32_t *)EXT_WAD_LEN_ADDR;
    wad = (const uint8_t *)EXT_WAD_ADDR;
    if (len > EXT_WAD_MAX) len = 0;
    mb_dcache_invalidate_range(EXT_WAD_ADDR, len);
#endif
    if (!wad_valid(wad, len)) {
        console_printf("ERROR: no valid WAD (%s, %lu bytes)\r\n",
#ifdef WAD_EMBEDDED
                       "embedded",
#else
                       "DDR 0xB0000000 - run scripts\\load_wad.bat",
#endif
                       (unsigned long)len);
        return -1;
    }
    if (has_lump(wad, len, "MAP01")) strcpy(g_wad_name, "doom2.wad");
    else if (has_lump(wad, len, "E2M1")) strcpy(g_wad_name, "doom.wad");
    else strcpy(g_wad_name, "doom1.wad");
    g_game_version = demo_game_version(wad);
    console_printf("WAD: %s, %lu bytes, %lu lumps at 0x%08lx\r\n", g_wad_name,
                   (unsigned long)len, (unsigned long)rd32(wad + 4), (unsigned long)(uintptr_t)wad);
    return memfs_register(g_wad_name, wad, len);
}

const char *wad_name(void) { return g_wad_name; }
const char *wad_game_version(void) { return g_game_version; }

/* ---- engine WAD file class: memory-mapped files from the RAM file system */
typedef struct { wad_file_t wad; int used; } mem_wad_t;
static mem_wad_t g_open[8];
extern wad_file_class_t stdc_wad_file;

static wad_file_t *mem_open(char *path)
{
    uint32_t size;
    const void *data = memfs_lookup(path, &size);
    if (data == NULL) return NULL;
    for (unsigned i = 0; i < sizeof(g_open) / sizeof(g_open[0]); ++i)
        if (!g_open[i].used) {
            g_open[i].used = 1;
            g_open[i].wad.file_class = &stdc_wad_file;
            g_open[i].wad.mapped = (byte *)data;
            g_open[i].wad.length = size;
            return &g_open[i].wad;
        }
    return NULL;
}

static void mem_close(wad_file_t *w) { ((mem_wad_t *)w)->used = 0; }

static size_t mem_read(wad_file_t *w, unsigned int off, void *buf, size_t len)
{
    if (off >= w->length) return 0;
    if (len > w->length - off) len = w->length - off;
    memcpy(buf, w->mapped + off, len);
    return len;
}

wad_file_class_t stdc_wad_file = { mem_open, mem_close, mem_read };
