/*
 * KC705 DOOM: bare-metal MicroBlaze entry point and doomgeneric platform glue.
 *
 * Boot options (KC705): hold the centre button (GPIO_SW_C) during the
 * 2-second countdown, or type 'b' on the UART, to run the DOOM timedemo
 * benchmark ("-timedemo demo1"); type 'p' to play immediately.
 * DOOM_EXTRA_ARGS (Makefile) appends fixed arguments, e.g. "-warp 1 1".
 */
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "doomgeneric.h"
#include "i_video.h"
#include "platform.h"

#ifndef DOOM_ZONE_MB
#define DOOM_ZONE_MB "32"
#endif
#ifndef BOOT_COUNTDOWN_MS
#define BOOT_COUNTDOWN_MS 2000u
#endif

/* DOOM's draw buffer lives in LMB BRAM: every column/span write is 1 cycle
 * and never evicts texture data from the data cache. */
static uint8_t g_video_buffer[320 * 200] __attribute__((section(".lmb_bss"), aligned(32)));
uint8_t *DG_PlatformVideoBuffer(void) { return g_video_buffer; }

#ifdef VIRTUAL_TIME
static uint32_t g_virtual_ms;
#endif
static uint32_t g_start_ms, g_frames, g_window_ms, g_window_frames;
static int g_benchmark;

void DG_Init(void) { }

void DG_DrawFrame(void)
{
    video_present(I_VideoBuffer, colors, palette_changed);
    palette_changed = false;
    ++g_frames;
    ++g_window_frames;

    uint32_t now = platform_ticks_ms();
    if (now - g_window_ms >= 5000u) {
        uint32_t span = now - g_window_ms;
        uint32_t fps10 = (g_window_frames * 10000u) / (span ? span : 1u);
        console_printf("FPS %lu.%lu (%lu frames in %lu ms)\r\n", (unsigned long)(fps10 / 10),
                       (unsigned long)(fps10 % 10), (unsigned long)g_window_frames, (unsigned long)span);
        g_window_ms = now;
        g_window_frames = 0;
        if (!g_benchmark) adv7511_service();
    }
}

void DG_SleepMs(uint32_t ms)
{
#ifdef VIRTUAL_TIME
    g_virtual_ms += ms;
    return;
#endif
    uint32_t t0 = platform_ticks_ms();
    while (platform_ticks_ms() - t0 < ms) { }
}

#ifdef VIRTUAL_TIME
/* Verification builds: every clock read advances exactly 1 ms, so the game
 * timeline depends only on the code path and runs are bit-reproducible
 * across CPUs (compare with the host build run with DOOM_VIRTUAL_TIME=1). */
uint32_t DG_GetTicksMs(void) { return ++g_virtual_ms; }
#else
uint32_t DG_GetTicksMs(void) { return platform_ticks_ms(); }
#endif
int DG_GetKey(int *pressed, unsigned char *key) { return input_poll(pressed, key); }
void DG_SetWindowTitle(const char *title) { (void)title; }

void platform_halt(int code)
{
    uint32_t ms = platform_ticks_ms() - g_start_ms;
    uint32_t fps10 = ms ? (g_frames * 10000u) / ms : 0;
    console_printf("SUMMARY exit=%d frames=%lu time_ms=%lu avg_fps=%lu.%lu\r\n", code,
                   (unsigned long)g_frames, (unsigned long)ms,
                   (unsigned long)(fps10 / 10), (unsigned long)(fps10 % 10));
    video_report();
    console_printf("HALT\r\n");
}

/* Process-control stubs referenced by the engine's (unused) GUI error path. */
int _fork(void) { return -1; }
int _execve(const char *p, char *const a[], char *const e[]) { (void)p; (void)a; (void)e; return -1; }
int _wait(int *s) { (void)s; return -1; }

static int choose_benchmark(void)
{
#if defined(DOOM_BENCHMARK)
    return 1;
#else
    console_printf("Press 'b' (or hold the centre button) for the timedemo benchmark, 'p' to play...\r\n");
    uint32_t t0 = platform_ticks_ms();
    while (platform_ticks_ms() - t0 < BOOT_COUNTDOWN_MS) {
        int c = console_getc_nonblock();
        if (c == 'b' || c == 'B') return 1;
        if (c == 'p' || c == 'P') return 0;
        if (input_buttons_raw() & 1u) return 1;
    }
    return 0;
#endif
}

int main(void)
{
    static char *argv[16];
    static char extra[128] = DOOM_EXTRA_ARGS;
    int argc = 0;

    console_init();
    platform_timer_init();
    console_printf("\r\n==== DOOM on %s MicroBlaze @ %u MHz (bare metal, doomgeneric) ====\r\n",
                   BOARD_NAME, CPU_CLOCK_HZ / 1000000u);
    if (wad_install() != 0) { platform_halt(1); for (;;) { } }
    input_init();
    video_init();
#if HAVE_IIC
    adv7511_init();
#endif
    g_benchmark = choose_benchmark();

    argv[argc++] = "doom";
    argv[argc++] = "-iwad";
    argv[argc++] = (char *)wad_name();
    argv[argc++] = "-mb";
    argv[argc++] = DOOM_ZONE_MB;
    argv[argc++] = "-nogui";
    if (wad_game_version() != NULL) {
        argv[argc++] = "-gameversion";
        argv[argc++] = (char *)wad_game_version();
    }
    if (g_benchmark) {
        argv[argc++] = "-timedemo";
        argv[argc++] = "demo1";
    }
    for (char *tok = strtok(extra, " "); tok != NULL && argc < 15; tok = strtok(NULL, " "))
        argv[argc++] = tok;
    argv[argc] = NULL;

    console_printf("Starting:");
    for (int i = 0; i < argc; ++i) console_printf(" %s", argv[i]);
    console_printf("\r\n");

    g_start_ms = g_window_ms = platform_ticks_ms();
    doomgeneric_Create(argc, argv);
    for (;;) doomgeneric_Tick();
}
