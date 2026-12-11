# KC705 DOOM - bare-metal MicroBlaze build (no Vitis BSP / XSA required).
#
#   make                      KC705 ELF   -> build/kc705/doom_kc705.elf
#   make BOARD=qemu           QEMU ml605  -> build/qemu/doom_qemu.elf
#   make host                 x86 reference build of the same engine
#   make BENCH=1              boot straight into "-timedemo demo1"
#   make VTIME=1              virtual clock (bit-reproducible runs for verification)
#   make BOARD=qemu FRAME_LOG=0  QEMU without per-frame CRC output (timing runs)
#   make WAD_FILE=path.wad    WAD to embed (default ../wad/doom1.wad)
#   make WAD_EMBED=0          do not embed; load a WAD to DDR with load_wad
#
# Toolchain: CROSS=microblazeel-unknown-elf- (tools/build_mb_toolchain.sh) or
# the Vitis 2024.1 one, e.g. on Windows (Vitis "gnu/microblaze/nt/bin" on PATH):
#   make CROSS=mb-
BOARD     ?= kc705
CROSS     ?= microblazeel-unknown-elf-
WAD_FILE  ?= ../wad/doom1.wad
WAD_EMBED ?= 1
BENCH     ?= 0
EXTRA_ARGS ?=
OPT       ?= -O2
# GCC accepts MicroBlaze versions up to v9.6 for enabling mulh/idiv/clz; the
# KC705 v11 core executes the same instructions.
MB_CPU    ?= v9.6
FRAME_DUMP_EVERY ?= 0
VTIME     ?= 0
FRAME_LOG ?= 1

CC      := $(CROSS)gcc
AR      := $(CROSS)ar
OBJCOPY := $(CROSS)objcopy
SIZE    := $(CROSS)size

BUILD := build/$(BOARD)$(if $(filter 1,$(BENCH)),_bench)$(if $(filter 1,$(VTIME)),_vtime)$(if $(filter 0,$(FRAME_LOG)),_perf)$(if $(filter 0,$(WAD_EMBED)),_extwad)
ELF   := $(BUILD)/doom_$(BOARD)$(if $(filter 1,$(BENCH)),_bench).elf

# MicroBlaze v11 options that match hw/tcl/create_bd.tcl: barrel shifter,
# 64-bit multiplier (mulh), hardware divider, pattern compare.
CPUFLAGS := -mlittle-endian -mcpu=$(MB_CPU) -mxl-barrel-shift -mxl-pattern-compare \
            -mno-xl-soft-mul -mxl-multiply-high -mno-xl-soft-div

BOARD_DEF := $(if $(filter qemu,$(BOARD)),BOARD_QEMU,BOARD_KC705)
DEFS := -D$(BOARD_DEF) -DCMAP256 -DDG_DIRECT_INDEXED -DDG_PLATFORM_VIDEOBUFFER \
        -DDOOMGENERIC_RESX=320 -DDOOMGENERIC_RESY=200 \
        -DDOOM_EXTRA_ARGS='"$(EXTRA_ARGS)"' -DFRAME_DUMP_EVERY=$(FRAME_DUMP_EVERY) -DFRAME_LOG=$(FRAME_LOG) \
        $(if $(filter 1,$(WAD_EMBED)),-DWAD_EMBEDDED) $(if $(filter 1,$(BENCH)),-DDOOM_BENCHMARK) \
        $(if $(filter 1,$(VTIME)),-DVIRTUAL_TIME -DDG_DETERMINISTIC_POINTERS)
WARN := -Wall -Wno-unused-parameter -Wno-unused-variable -Wno-unused-but-set-variable \
        -Wno-pointer-sign -Wno-format-truncation -Wno-dangling-pointer -Wno-missing-braces \
        -Wno-unused-const-variable -Wno-unused-function -Wno-stringop-truncation -Wno-format
CFLAGS := $(CPUFLAGS) $(OPT) -g -std=gnu99 $(DEFS) $(WARN) -Iplatform -Iengine

# Engine sources: doomgeneric commit e257a09 (see engine/KC705_PATCHES.diff),
# minus w_file_stdc.c (replaced by platform/wad.c).
ENGINE := dummy am_map doomdef doomstat dstrings d_event d_items d_iwad d_loop \
  d_main d_mode d_net f_finale f_wipe g_game hu_lib hu_stuff info i_cdmus i_endoom \
  i_joystick i_scale i_sound i_system i_timer memio m_argv m_bbox m_cheat m_config \
  m_controls m_fixed m_menu m_misc m_random p_ceilng p_doors p_enemy p_floor p_inter \
  p_lights p_map p_maputl p_mobj p_plats p_pspr p_saveg p_setup p_sight p_spec \
  p_switch p_telept p_tick p_user r_bsp r_data r_draw r_main r_plane r_segs r_sky \
  r_things sha1 sounds statdump st_lib st_stuff s_sound tables v_video wi_stuff \
  w_checksum w_file w_main w_wad z_zone i_input i_video doomgeneric
PLATFORM := main runtime console timer video input wad adv7511 crc32
OBJS := $(addprefix $(BUILD)/,$(addsuffix .o,$(ENGINE) $(PLATFORM))) $(BUILD)/start.o
ifeq ($(WAD_EMBED),1)
OBJS += $(BUILD)/wad_blob.o
endif

.PHONY: all host clean
all: $(ELF)

# Rebuild everything when the Makefile or the effective flags change.
$(OBJS): Makefile $(BUILD)/flags
.PHONY: FORCE
$(BUILD)/flags: FORCE | $(BUILD)
	@echo '$(CFLAGS) $(WAD_FILE)' | cmp -s - $@ || echo '$(CFLAGS) $(WAD_FILE)' > $@

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/%.o: engine/%.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/%.o: platform/%.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/start.o: platform/start.S | $(BUILD)
	$(CC) $(CPUFLAGS) -c $< -o $@
$(BUILD)/wad_blob.o: platform/wad_blob.S $(WAD_FILE) | $(BUILD)
	$(CC) $(CPUFLAGS) -DWAD_FILE_STR='"$(abspath $(WAD_FILE))"' -c $< -o $@

$(BUILD)/link.ld: platform/link.ld.in platform/board.h | $(BUILD)
	$(CC) -E -P -x c -DLINKER_SCRIPT -D$(BOARD_DEF) -Iplatform $< -o $@

# Vitis' mb-gcc spec links -lxil (normally the generated BSP). This port needs
# no BSP, so an empty archive satisfies it; other toolchains ignore it.
$(BUILD)/libxil.a: | $(BUILD)
	$(AR) rc $@

$(ELF): $(OBJS) $(BUILD)/link.ld $(BUILD)/libxil.a
	$(CC) $(CPUFLAGS) -nostartfiles -T $(BUILD)/link.ld -L$(BUILD) \
	  -Wl,-Map=$(BUILD)/doom_$(BOARD).map -Wl,--gc-sections -o $@ $(OBJS) \
	  -Wl,--start-group -lc -lm -lgcc -Wl,--end-group
	$(SIZE) -A $@ | grep -E "lmb|sdata|sbss|stack|^.text|rodata|^.data|^.bss|Total"
	@echo "Built $@"

# ---- x86 reference build (same engine, frame checksums/PPM dumps) -------------
HOST_BUILD := build/host
HOST_CC ?= gcc -m32
HOST_CFLAGS := -O2 -g -std=gnu99 -DDG_DETERMINISTIC_POINTERS -DCMAP256 -DDG_DIRECT_INDEXED -DDOOMGENERIC_RESX=320 \
  -DDOOMGENERIC_RESY=200 $(WARN) -Iplatform -Iengine
host: $(HOST_BUILD)/doom_host
$(HOST_BUILD):
	mkdir -p $(HOST_BUILD)
$(HOST_BUILD)/%.o: engine/%.c | $(HOST_BUILD)
	$(HOST_CC) $(HOST_CFLAGS) -c $< -o $@
$(HOST_BUILD)/host_%.o: host/%.c | $(HOST_BUILD)
	$(HOST_CC) $(HOST_CFLAGS) -c $< -o $@
$(HOST_BUILD)/crc32.o: platform/crc32.c | $(HOST_BUILD)
	$(HOST_CC) $(HOST_CFLAGS) -c $< -o $@
$(HOST_BUILD)/doom_host: $(addprefix $(HOST_BUILD)/,$(addsuffix .o,$(ENGINE))) \
                         $(HOST_BUILD)/host_dg_host.o $(HOST_BUILD)/host_wad_host.o $(HOST_BUILD)/crc32.o
	$(HOST_CC) -o $@ $^ -lm

clean:
	rm -rf build
