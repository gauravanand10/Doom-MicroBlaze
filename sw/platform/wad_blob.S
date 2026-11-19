/* Embeds the IWAD given by the Makefile (WAD_FILE) into the ELF. */
    .section .rodata_wad, "a"
    .balign 32
    .global wad_blob
wad_blob:
    .incbin WAD_FILE_STR
    .global wad_blob_end
wad_blob_end:
