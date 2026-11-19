/*
 * Minimal bare-metal C runtime for newlib on MicroBlaze: BSS/cache start-up,
 * fatal trap reporting, heap, console I/O and a tiny in-RAM file system.
 *
 * The file system serves DOOM's stdio needs: the IWAD is registered as a
 * read-only memory file (and is memory-mapped by wad.c, so lumps are used in
 * place); default.cfg and savegames are created in RAM and live until reset.
 */
#include <errno.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <fcntl.h>
#include <stdio.h>
#include "board.h"
#include "mb_cpu.h"
#include "platform.h"

extern uint8_t __sbss_start[], __sbss_end[], __sbss2_start[], __sbss2_end[];
extern uint8_t __lmb_bss_start[], __lmb_bss_end[], __bss_start[], __bss_end[];
extern uint8_t _heap_start[], _heap_end[], _stack_bottom[], _stack_top[];

#define STACK_PAINT 0xDEADBEEFu

void mb_runtime_init(void)
{
    /* Plain loops: libc must not run before its BSS is cleared. */
    for (uint32_t *p = (uint32_t *)__sbss_start; p < (uint32_t *)__sbss_end; ++p) *p = 0;
    for (uint32_t *p = (uint32_t *)__sbss2_start; p < (uint32_t *)__sbss2_end; ++p) *p = 0;
    for (uint32_t *p = (uint32_t *)__lmb_bss_start; p < (uint32_t *)__lmb_bss_end; ++p) *p = 0;
    for (uint32_t *p = (uint32_t *)__bss_start; p < (uint32_t *)__bss_end; ++p) *p = 0;
    /* Paint the unused stack so its high-water mark can be reported. */
    {
        uint32_t here = (uint32_t)&here - 256u;
        for (uint32_t *p = (uint32_t *)_stack_bottom; (uint32_t)p < here; ++p) *p = STACK_PAINT;
    }
    mb_icache_disable();
    mb_dcache_disable();
    mb_icache_invalidate_all();
    mb_dcache_invalidate_all();
    mb_icache_enable();
    mb_dcache_enable();
    /* MSR.EE: let the illegal-opcode exception configured in the hardware
     * reach mb_fatal_trap (prints pc/ESR/EAR) instead of being ignored. */
    __asm__ volatile ("msrset r0, 0x100" ::: "memory");
}

uint32_t mb_stack_used(void)
{
    const uint32_t *p = (const uint32_t *)_stack_bottom;
    while (p < (const uint32_t *)_stack_top && *p == STACK_PAINT) ++p;
    return (uint32_t)_stack_top - (uint32_t)p;
}

void mb_fatal_trap(uint32_t pc, uint32_t kind)
{
    static const char *names[] = {"user exception", "interrupt", "hardware exception"};
    console_printf("\r\n*** FATAL %s at pc=0x%08lx esr=0x%08lx ear=0x%08lx msr=0x%08lx\r\n",
                   names[kind > 2 ? 2 : kind], (unsigned long)pc,
                   (unsigned long)mb_read_esr(), (unsigned long)mb_read_ear(),
                   (unsigned long)mb_read_msr());
    for (;;) { }
}

/* ---------------------------------------------------------------- heap -- */
static uint8_t *g_brk = _heap_start;

void *_sbrk(ptrdiff_t incr)
{
    uint8_t *prev = g_brk;
    if (incr < 0 || g_brk + incr > _heap_end) {
        errno = ENOMEM;
        return (void *)-1;
    }
    g_brk += incr;
    return prev;
}

uint32_t mb_heap_used(void) { return (uint32_t)(g_brk - _heap_start); }

/* ------------------------------------------------------------- RAM fs -- */
#define MEMFS_FILES   24
#define MEMFS_FDS     16
#define MEMFS_FD_BASE 3
#define MEMFS_NAME    64

typedef struct {
    char name[MEMFS_NAME];
    uint8_t *data;
    uint32_t size, cap;
    int used, readonly;
} memfile_t;

typedef struct {
    memfile_t *file;
    uint32_t pos;
    int flags, used;
} memfd_t;

static memfile_t g_files[MEMFS_FILES];
static memfd_t g_fds[MEMFS_FDS];

static const char *base_name(const char *path)
{
    const char *s = strrchr(path, '/');
    if (s == NULL) s = strrchr(path, '\\');
    if (s != NULL) path = s + 1;
    while (path[0] == '.' && (path[1] == '/' || path[1] == '\\')) path += 2;
    return path;
}

static memfile_t *memfs_find(const char *path)
{
    const char *name = base_name(path);
    for (int i = 0; i < MEMFS_FILES; ++i)
        if (g_files[i].used && strcmp(g_files[i].name, name) == 0) return &g_files[i];
    return NULL;
}

static memfile_t *memfs_create(const char *path)
{
    const char *name = base_name(path);
    if (strlen(name) >= MEMFS_NAME) return NULL;
    for (int i = 0; i < MEMFS_FILES; ++i)
        if (!g_files[i].used) {
            memset(&g_files[i], 0, sizeof(g_files[i]));
            strcpy(g_files[i].name, name);
            g_files[i].used = 1;
            return &g_files[i];
        }
    return NULL;
}

int memfs_register(const char *name, const void *data, uint32_t size)
{
    memfile_t *f = memfs_find(name);
    if (f == NULL) f = memfs_create(name);
    if (f == NULL) return -1;
    f->data = (uint8_t *)data;
    f->size = f->cap = size;
    f->readonly = 1;
    return 0;
}

const void *memfs_lookup(const char *name, uint32_t *size)
{
    memfile_t *f = memfs_find(name);
    if (f == NULL) return NULL;
    if (size != NULL) *size = f->size;
    return f->data;
}

static memfd_t *fd_get(int fd)
{
    if (fd < MEMFS_FD_BASE || fd >= MEMFS_FD_BASE + MEMFS_FDS) return NULL;
    return g_fds[fd - MEMFS_FD_BASE].used ? &g_fds[fd - MEMFS_FD_BASE] : NULL;
}

int _open(const char *path, int flags, ...)
{
    memfile_t *f = memfs_find(path);
    int acc = flags & O_ACCMODE;
    if (f == NULL) {
        if (!(flags & O_CREAT)) { errno = ENOENT; return -1; }
        f = memfs_create(path);
        if (f == NULL) { errno = ENOSPC; return -1; }
    }
    if (f->readonly && acc != O_RDONLY) { errno = EACCES; return -1; }
    if ((flags & O_TRUNC) && !f->readonly) f->size = 0;
    for (int i = 0; i < MEMFS_FDS; ++i)
        if (!g_fds[i].used) {
            g_fds[i].used = 1;
            g_fds[i].file = f;
            g_fds[i].flags = flags;
            g_fds[i].pos = (flags & O_APPEND) ? f->size : 0;
            return i + MEMFS_FD_BASE;
        }
    errno = EMFILE;
    return -1;
}

int _close(int fd)
{
    memfd_t *d = fd_get(fd);
    if (d == NULL) { errno = EBADF; return -1; }
    d->used = 0;
    return 0;
}

int _read(int fd, void *buf, size_t len)
{
    if (fd == 0) return (int)console_read(buf, len);
    memfd_t *d = fd_get(fd);
    if (d == NULL) { errno = EBADF; return -1; }
    uint32_t avail = d->file->size > d->pos ? d->file->size - d->pos : 0;
    if (len > avail) len = avail;
    memcpy(buf, d->file->data + d->pos, len);
    d->pos += len;
    return (int)len;
}

int _write(int fd, const void *buf, size_t len)
{
    if (fd == 1 || fd == 2) {
        console_write(buf, len);
        return (int)len;
    }
    memfd_t *d = fd_get(fd);
    if (d == NULL || (d->flags & O_ACCMODE) == O_RDONLY) { errno = EBADF; return -1; }
    memfile_t *f = d->file;
    uint32_t need = d->pos + len;
    if (need > f->cap) {
        uint32_t cap = f->cap ? f->cap : 4096u;
        while (cap < need) cap *= 2u;
        uint8_t *n = realloc(f->data, cap);
        if (n == NULL) { errno = ENOSPC; return -1; }
        f->data = n;
        f->cap = cap;
    }
    memcpy(f->data + d->pos, buf, len);
    d->pos += len;
    if (d->pos > f->size) f->size = d->pos;
    return (int)len;
}

off_t _lseek(int fd, off_t off, int whence)
{
    memfd_t *d = fd_get(fd);
    if (d == NULL) { errno = EBADF; return -1; }
    int32_t base = whence == SEEK_CUR ? (int32_t)d->pos :
                   whence == SEEK_END ? (int32_t)d->file->size : 0;
    if (base + off < 0) { errno = EINVAL; return -1; }
    d->pos = (uint32_t)(base + off);
    return (off_t)d->pos;
}

int _fstat(int fd, struct stat *st)
{
    memset(st, 0, sizeof(*st));
    if (fd <= 2) { st->st_mode = S_IFCHR; return 0; }
    memfd_t *d = fd_get(fd);
    if (d == NULL) { errno = EBADF; return -1; }
    st->st_mode = S_IFREG;
    st->st_size = d->file->size;
    return 0;
}

int _stat(const char *path, struct stat *st)
{
    memfile_t *f = memfs_find(path);
    memset(st, 0, sizeof(*st));
    if (f == NULL) { errno = ENOENT; return -1; }
    st->st_mode = S_IFREG;
    st->st_size = f->size;
    return 0;
}

int _isatty(int fd) { return fd <= 2; }

int _unlink(const char *path)
{
    memfile_t *f = memfs_find(path);
    if (f == NULL) { errno = ENOENT; return -1; }
    if (f->readonly) { errno = EACCES; return -1; }
    /* Keep the bytes if a hard link (see _link) still refers to them. */
    int shared = 0;
    for (int i = 0; i < MEMFS_FILES; ++i)
        if (&g_files[i] != f && g_files[i].used && g_files[i].data == f->data) shared = 1;
    if (!shared) free(f->data);
    memset(f, 0, sizeof(*f));
    return 0;
}

int _rename(const char *from, const char *to)
{
    memfile_t *f = memfs_find(from);
    if (f == NULL) { errno = ENOENT; return -1; }
    memfile_t *t = memfs_find(to);
    if (t != NULL && t != f) _unlink(to);
    strncpy(f->name, base_name(to), MEMFS_NAME - 1);
    return 0;
}

/* newlib implements rename() as link() + unlink(), so links share data. */
int _link(const char *from, const char *to)
{
    memfile_t *f = memfs_find(from);
    if (f == NULL) { errno = ENOENT; return -1; }
    if (memfs_find(to) != NULL) { errno = EEXIST; return -1; }
    memfile_t *t = memfs_create(to);
    if (t == NULL) { errno = ENOSPC; return -1; }
    t->data = f->data;
    t->size = f->size;
    t->cap = f->cap;
    t->readonly = f->readonly;
    return 0;
}
int mkdir(const char *path, mode_t mode) { (void)path; (void)mode; return 0; }
int _kill(int pid, int sig) { (void)pid; (void)sig; errno = EINVAL; return -1; }
int _getpid(void) { return 1; }

int _gettimeofday(struct timeval *tv, void *tz)
{
    (void)tz;
    uint32_t ms = platform_ticks_ms();
    tv->tv_sec = ms / 1000u;
    tv->tv_usec = (ms % 1000u) * 1000u;
    return 0;
}

void _exit(int code)
{
    console_printf("\r\n[exit %d] stack used %lu bytes, heap used %lu bytes\r\n", code,
                   (unsigned long)mb_stack_used(), (unsigned long)mb_heap_used());
    platform_halt(code);
    for (;;) { }
}

/* Toolchains that call the unprefixed names (some MicroBlaze libgloss builds). */
int open(const char *p, int f, ...) __attribute__((weak, alias("_open")));
int close(int fd) __attribute__((weak, alias("_close")));
int read(int fd, void *b, size_t n) __attribute__((weak, alias("_read")));
int write(int fd, const void *b, size_t n) __attribute__((weak, alias("_write")));
off_t lseek(int fd, off_t o, int w) __attribute__((weak, alias("_lseek")));
int fstat(int fd, struct stat *s) __attribute__((weak, alias("_fstat")));
int isatty(int fd) __attribute__((weak, alias("_isatty")));
int unlink(const char *p) __attribute__((weak, alias("_unlink")));
void *sbrk(ptrdiff_t i) __attribute__((weak, alias("_sbrk")));
int link(const char *a, const char *b) __attribute__((weak, alias("_link")));
int stat(const char *p, struct stat *s) __attribute__((weak, alias("_stat")));
int kill(int pid, int sig) __attribute__((weak, alias("_kill")));
int getpid(void) __attribute__((weak, alias("_getpid")));
int gettimeofday(struct timeval *tv, void *tz) __attribute__((weak, alias("_gettimeofday")));
