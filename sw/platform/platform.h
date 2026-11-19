/* KC705 DOOM bare-metal platform API shared by the platform modules. */
#ifndef KC705_DOOM_PLATFORM_H
#define KC705_DOOM_PLATFORM_H

#include <stddef.h>
#include <stdint.h>

/* console.c */
void console_init(void);
void console_putc(char c);
void console_write(const void *buf, size_t len);
size_t console_read(void *buf, size_t len);
int console_getc_nonblock(void);           /* -1 when no byte waiting */
void console_printf(const char *fmt, ...) __attribute__((format(printf, 1, 2)));

/* timer.c */
void platform_timer_init(void);
uint32_t platform_ticks_ms(void);
uint32_t platform_ticks_us(void);           /* wraps every ~71 minutes */

/* runtime.c */
int memfs_register(const char *name, const void *data, uint32_t size);
const void *memfs_lookup(const char *name, uint32_t *size);
uint32_t mb_stack_used(void);
uint32_t mb_heap_used(void);

/* wad.c */
int wad_install(void);                      /* registers doom1.wad; 0 on success */
const char *wad_name(void);
const char *wad_game_version(void);        /* "-gameversion" matching DEMO1, or NULL */

/* video.c */
void video_init(void);
void video_present(const uint8_t *frame, const void *palette_colors, int palette_changed);
void video_report(void);
void video_request_screenshot(void);          /* dump next frame over the UART */

/* input.c */
void input_init(void);
int input_poll(int *pressed, unsigned char *key);
uint32_t input_buttons_raw(void);

/* adv7511.c (KC705 only) */
int adv7511_init(void);
int adv7511_service(void);                  /* re-initialises after hot-plug */

/* main.c */
void platform_halt(int code);

#endif
