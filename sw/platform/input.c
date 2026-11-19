/*
 * Player input.
 *  - KC705 push buttons (AXI GPIO, bit0..4 = C,N,S,W,E):
 *      N/S = forward/back (menu up/down), W/E = turn left/right,
 *      C   = fire + use + menu select (Enter).
 *  - Any serial terminal at 115200 8N1 (PuTTY/TeraTerm) on the KC705 USB-UART:
 *      arrows or W/A/S/D move, ',' '.' strafe, Space/E = use, F or Ctrl-F
 *      = fire, Enter, Esc, Tab = map, 1-7 weapons, Y/N for prompts,
 *      R toggles run, I re-runs (and diagnoses) the HDMI transmitter set-up,
 *      Z sends a screenshot of the next frame over the UART.
 * Terminals only report key presses (with autorepeat), so each key is held
 * until no repeat has arrived for a short time and then a release is sent.
 */
#include "board.h"
#include "doomkeys.h"
#include "platform.h"

#define QUEUE_LEN 32
#define HOLD_FIRST_MS 550u  /* longer than typical terminal repeat delay */
#define HOLD_REPEAT_MS 110u /* longer than typical repeat period */

typedef struct { unsigned char key; uint8_t pressed; } key_event_t;
static key_event_t g_queue[QUEUE_LEN];
static unsigned g_head, g_tail;

typedef struct { unsigned char key; uint32_t deadline; } held_t;
static held_t g_held[8];
static int g_run;

static void push(int pressed, unsigned char key)
{
    unsigned next = (g_head + 1u) % QUEUE_LEN;
    if (next == g_tail || key == 0) return;
    g_queue[g_head].key = key;
    g_queue[g_head].pressed = (uint8_t)pressed;
    g_head = next;
}

static void hold_key(unsigned char key, uint32_t now)
{
    for (unsigned i = 0; i < 8; ++i)
        if (g_held[i].key == key) { g_held[i].deadline = now + HOLD_REPEAT_MS; return; }
    for (unsigned i = 0; i < 8; ++i)
        if (g_held[i].key == 0) {
            g_held[i].key = key;
            g_held[i].deadline = now + HOLD_FIRST_MS;
            push(1, key);
            return;
        }
}

static void tap_key(unsigned char key) { push(1, key); push(0, key); }

/* ---------------------------------------------------------- UART keys -- */
static int g_esc_state;   /* 0 idle, 1 got ESC, 2 got ESC [ */
static uint32_t g_esc_time;

static void uart_byte(int c, uint32_t now)
{
    if (g_esc_state == 1) {
        if (c == '[' || c == 'O') { g_esc_state = 2; return; }
        g_esc_state = 0;
        tap_key(KEY_ESCAPE);
    } else if (g_esc_state == 2) {
        g_esc_state = 0;
        switch (c) {
        case 'A': hold_key(KEY_UPARROW, now); return;
        case 'B': hold_key(KEY_DOWNARROW, now); return;
        case 'C': hold_key(KEY_RIGHTARROW, now); return;
        case 'D': hold_key(KEY_LEFTARROW, now); return;
        default: return;
        }
    }
    switch (c) {
    case 27: g_esc_state = 1; g_esc_time = now; return;
    case '\r': case '\n': tap_key(KEY_ENTER); return;
    case '\t': tap_key(KEY_TAB); return;
    case 'w': case 'W': hold_key(KEY_UPARROW, now); return;
    case 's': case 'S': hold_key(KEY_DOWNARROW, now); return;
    case 'a': case 'A': hold_key(KEY_LEFTARROW, now); return;
    case 'd': case 'D': hold_key(KEY_RIGHTARROW, now); return;
    case ',': case '<': hold_key(KEY_STRAFE_L, now); return;
    case '.': case '>': hold_key(KEY_STRAFE_R, now); return;
    case ' ': case 'e': case 'E': hold_key(KEY_USE, now); return;
    case 'f': case 'F': case 6: hold_key(KEY_FIRE, now); return;
    case 'r': case 'R':
        g_run = !g_run;
        push(g_run, KEY_RSHIFT);
        console_printf("[run %s]\r\n", g_run ? "on" : "off");
        return;
    case 'i': case 'I':
        console_printf("[re-running HDMI transmitter set-up]\r\n");
        adv7511_init();
        return;
    case 'z': case 'Z':
        console_printf("[screenshot: next frame goes to the console log]\r\n");
        video_request_screenshot();
        return;
    case 'y': case 'Y': tap_key('y'); return;
    case 'n': case 'N': tap_key('n'); return;
    case '-': tap_key(KEY_MINUS); return;
    case '=': case '+': tap_key(KEY_EQUALS); return;
    default:
        if (c >= '1' && c <= '7') tap_key((unsigned char)c);
        return;
    }
}

/* ------------------------------------------------------------ buttons -- */
#if HAVE_GPIO
static uint32_t g_buttons;
static const struct { uint32_t mask; unsigned char keys[3]; } g_button_map[] = {
    {1u << 1, {KEY_UPARROW, 0, 0}},
    {1u << 2, {KEY_DOWNARROW, 0, 0}},
    {1u << 3, {KEY_LEFTARROW, 0, 0}},
    {1u << 4, {KEY_RIGHTARROW, 0, 0}},
    {1u << 0, {KEY_FIRE, KEY_USE, KEY_ENTER}},
};
uint32_t input_buttons_raw(void) { return reg_rd(GPIO_BUTTONS_BASE) & 0x1fu; }
#else
uint32_t input_buttons_raw(void) { return 0; }
#endif

void input_init(void)
{
#if HAVE_GPIO
    reg_wr(GPIO_BUTTONS_BASE + 4, 0x1fu);  /* all inputs */
    g_buttons = input_buttons_raw();
#endif
}

int input_poll(int *pressed, unsigned char *key)
{
    uint32_t now = platform_ticks_ms();
    int c;
    while ((c = console_getc_nonblock()) >= 0) uart_byte(c, now);
    if (g_esc_state == 1 && now - g_esc_time > 40u) { g_esc_state = 0; tap_key(KEY_ESCAPE); }
    for (unsigned i = 0; i < 8; ++i)
        if (g_held[i].key != 0 && (int32_t)(now - g_held[i].deadline) >= 0) {
            push(0, g_held[i].key);
            g_held[i].key = 0;
        }
#if HAVE_GPIO
    uint32_t b = input_buttons_raw();
    uint32_t changed = b ^ g_buttons;
    g_buttons = b;
    for (unsigned i = 0; changed && i < sizeof(g_button_map) / sizeof(g_button_map[0]); ++i)
        if (changed & g_button_map[i].mask)
            for (unsigned k = 0; k < 3; ++k)
                if (g_button_map[i].keys[k]) push((b & g_button_map[i].mask) != 0, g_button_map[i].keys[k]);
#endif
    if (g_tail == g_head) return 0;
    *pressed = g_queue[g_tail].pressed;
    *key = g_queue[g_tail].key;
    g_tail = (g_tail + 1u) % QUEUE_LEN;
    return 1;
}
