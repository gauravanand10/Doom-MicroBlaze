/*
 * Host counterpart of platform/wad.c: the whole WAD is read into one buffer
 * and served memory-mapped, exactly like the firmware. This matters for
 * bit-exact comparison: vanilla DOOM's column drawers read slightly past the
 * end of some lumps, and with a mapped WAD those bytes are the following WAD
 * data on both machines (with copied lumps they would be heap garbage).
 */
#include <stdio.h>
#include <stdlib.h>
#include "w_file.h"

extern wad_file_class_t stdc_wad_file;

static wad_file_t *host_open(char *path)
{
    FILE *f = fopen(path, "rb");
    if (f == NULL) return NULL;
    fseek(f, 0, SEEK_END);
    long len = ftell(f);
    fseek(f, 0, SEEK_SET);
    wad_file_t *w = calloc(1, sizeof(*w));
    byte *data = malloc((size_t)len);
    if (w == NULL || data == NULL || fread(data, 1, (size_t)len, f) != (size_t)len) {
        fclose(f);
        free(w);
        free(data);
        return NULL;
    }
    fclose(f);
    w->file_class = &stdc_wad_file;
    w->mapped = data;
    w->length = (unsigned int)len;
    return w;
}

static void host_close(wad_file_t *w) { free(w->mapped); free(w); }

static size_t host_read(wad_file_t *w, unsigned int off, void *buf, size_t len)
{
    if (off >= w->length) return 0;
    if (len > w->length - off) len = w->length - off;
    for (size_t i = 0; i < len; ++i) ((byte *)buf)[i] = w->mapped[off + i];
    return len;
}

wad_file_class_t stdc_wad_file = { host_open, host_close, host_read };
