/*
 * x86 reference platform for the KC705 DOOM build. Same engine sources and
 * defines (8-bit indexed, direct present), so per-frame CRC lines are directly
 * comparable with the MicroBlaze/QEMU log:  FRAME <n> <img crc> <palette crc>
 * DOOM_DUMP_DIR=<dir> DOOM_DUMP_EVERY=<k> writes every k-th frame as PPM,
 * optionally limited to DOOM_DUMP_FIRST..DOOM_DUMP_LAST.
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <time.h>
#include "doomgeneric.h"
#include "i_video.h"
#include "crc32.h"

static uint32_t g_frames, g_pal_crc, g_virtual_ms;
static int g_virtual;
static const char *g_dump_dir;
static unsigned g_dump_every, g_dump_first, g_dump_last = 0xffffffffu;

static uint32_t now_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint32_t)(ts.tv_sec * 1000u + ts.tv_nsec / 1000000u);
}

void DG_Init(void)
{
    g_dump_dir = getenv("DOOM_DUMP_DIR");
    g_virtual = getenv("DOOM_VIRTUAL_TIME") != NULL;   /* match firmware VTIME=1 */
    g_dump_every = getenv("DOOM_DUMP_EVERY") ? (unsigned)atoi(getenv("DOOM_DUMP_EVERY")) : 0u;
    if (getenv("DOOM_DUMP_FIRST")) g_dump_first = (unsigned)atoi(getenv("DOOM_DUMP_FIRST"));
    if (getenv("DOOM_DUMP_LAST")) g_dump_last = (unsigned)atoi(getenv("DOOM_DUMP_LAST"));
}

void DG_DrawFrame(void)
{
    uint8_t pal[768];
    for (int i = 0; i < 256; ++i) { pal[3*i] = colors[i].r; pal[3*i+1] = colors[i].g; pal[3*i+2] = colors[i].b; }
    if (palette_changed) g_pal_crc = crc32_update(0, pal, sizeof(pal));
    palette_changed = false;
    printf("FRAME %lu %08lx %08lx\n", (unsigned long)g_frames,
           (unsigned long)crc32_update(0, I_VideoBuffer, 320 * 200), (unsigned long)g_pal_crc);
    if (g_dump_dir && g_dump_every && g_frames % g_dump_every == 0 &&
        g_frames >= g_dump_first && g_frames <= g_dump_last) {
        char name[512];
        snprintf(name, sizeof(name), "%s/host_%05lu.ppm", g_dump_dir, (unsigned long)g_frames);
        FILE *f = fopen(name, "wb");
        if (f) {
            fprintf(f, "P6\n320 200\n255\n");
            for (int i = 0; i < 320 * 200; ++i) fwrite(&pal[3 * I_VideoBuffer[i]], 1, 3, f);
            fclose(f);
        }
    }
    ++g_frames;
}

void DG_SleepMs(uint32_t ms)
{
    if (g_virtual) { g_virtual_ms += ms; return; }
    struct timespec t = {ms / 1000, (ms % 1000) * 1000000L}; nanosleep(&t, NULL);
}
uint32_t DG_GetTicksMs(void) { return g_virtual ? ++g_virtual_ms : now_ms(); }
int DG_GetKey(int *pressed, unsigned char *key) { (void)pressed; (void)key; return 0; }
void DG_SetWindowTitle(const char *title) { (void)title; }

static void on_exit_summary(void) { printf("SUMMARY frames=%lu\n", (unsigned long)g_frames); fflush(stdout); }

int main(int argc, char **argv)
{
    atexit(on_exit_summary);
    doomgeneric_Create(argc, argv);
    for (;;) doomgeneric_Tick();
}
