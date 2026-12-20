# An RV32-capable GCC with Ada frontend and binutils is required.
CROSS ?= riscv64-linux-gnu-
# Respect explicit CC; otherwise prefer a compiler with an available Ada frontend.
ifeq ($(origin CC),default)
CC := $(shell for c in $(CROSS)gcc-15 $(CROSS)gcc-14 $(CROSS)gcc-13 $(CROSS)gcc; do \
  command -v "$$c" >/dev/null 2>&1 || continue; \
  p=$$("$$c" -print-prog-name=gnat1 2>/dev/null); \
  if [ -x "$$p" ] || { [ "$$p" = gnat1 ] && command -v gnat1 >/dev/null 2>&1; }; then echo "$$c"; break; fi; \
  done)
ifeq ($(strip $(CC)),)
CC := $(CROSS)gcc
endif
endif
OBJDUMP := $(CROSS)objdump
BUILD := build
ARCHFLAGS := -march=rv32imac_zicsr -mabi=ilp32 -msmall-data-limit=0 -mno-relax
COMMON := $(ARCHFLAGS) -fno-pie -fno-pic -fno-stack-protector -O2
OBJS := $(BUILD)/boot.o $(BUILD)/platform.o $(BUILD)/qemu_timer.o $(BUILD)/gnat_fail.o $(BUILD)/demo.o $(BUILD)/mochi.o $(BUILD)/mochi_core.o

.PHONY: all test trace mutations audit host-test host-mutations prove verify-elf clean inspect
all: $(BUILD)/mochi.elf
$(BUILD):
	mkdir -p $@
$(BUILD)/boot.o: arch/riscv32/boot.S arch/riscv32/qemu_bsp.h | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/platform.o: arch/riscv32/platform.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/qemu_timer.o: arch/riscv32/qemu_timer.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/gnat_fail.o: arch/riscv32/gnat_fail.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/demo.o: user/demo.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/mochi.o: kernel/mochi.adb kernel/mochi.ads kernel/mochi_core.ads | $(BUILD)
	cd $(BUILD) && $(CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -I../kernel -c ../kernel/mochi.adb -o mochi.o
$(BUILD)/mochi_core.o: kernel/mochi_core.adb kernel/mochi_core.ads | $(BUILD)
	cd $(BUILD) && $(CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -I../kernel -c ../kernel/mochi_core.adb -o mochi_core.o
$(BUILD)/mochi.elf: $(OBJS) arch/riscv32/linker.ld
	$(CC) $(ARCHFLAGS) -nostdlib -nostartfiles -static -no-pie -Wl,--build-id=none,--no-relax,-T,arch/riscv32/linker.ld,-Map,$(BUILD)/mochi.map -o $@ $(OBJS)
inspect: all
	$(OBJDUMP) -h $(BUILD)/mochi.elf

test: all
	CROSS=$(CROSS) ./tests/qemu.sh
	CROSS=$(CROSS) CC=$(CC) ./tests/idle.sh
	CROSS=$(CROSS) CC=$(CC) ./tests/negative.sh
	CROSS=$(CROSS) CC=$(CC) ./tests/isolation.sh
trace: all
	CROSS=$(CROSS) ./tests/qemu.sh
	@cat $(BUILD)/test/trace1.txt
mutations: all
	CROSS=$(CROSS) CC=$(CC) ./tests/mutations.sh
audit: verify-elf test
	CROSS=$(CROSS) CC=$(CC) ./tests/failstop.sh
host-test:
	./scripts/test-core-host.sh
host-mutations:
	./scripts/host-mutations.sh
prove:
	./scripts/prove-core.sh
verify-elf: all
	CROSS=$(CROSS) ./tests/verify-elf.sh
clean:
	rm -rf $(BUILD)
