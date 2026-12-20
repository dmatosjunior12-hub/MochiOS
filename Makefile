# An RV32-capable GCC with Ada frontend and binutils is required.
CROSS ?= riscv64-linux-gnu-
# Toolchain: Alire GNAT Community (riscv64-elf-gcc, has Ada frontend) in user home.
ALIRE_BIN := /home/dan/.local/share/alire/toolchains/gnat_riscv64_elf_16.1.0_01cb5e97/bin
export PATH := $(ALIRE_BIN):$(PATH)
CC := riscv64-elf-gcc
# Ada frontend (cross) for compiling kernel Ada sources; separate from CC (C).
ADA_CC := riscv64-elf-gcc
# Ada runtime for RV32 IMAC (matches -march=rv32imac_zicsr -mabi=ilp32).
ADA_RUNTIME := $(ALIRE_BIN)/../riscv64-elf/lib/gnat/light-rv32imac/gnat
OBJDUMP := riscv64-elf-objdump
BUILD := build
ARCHFLAGS := -march=rv32imac_zicsr -mabi=ilp32 -msmall-data-limit=0 -mno-relax
COMMON := $(ARCHFLAGS) -fno-pie -fno-pic -fno-stack-protector -O2
OBJS := $(BUILD)/boot.o $(BUILD)/platform.o $(BUILD)/qemu_timer.o $(BUILD)/gnat_fail.o $(BUILD)/demo.o $(BUILD)/mochi.o $(BUILD)/mochi_core.o $(BUILD)/gnat_stub.o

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
$(BUILD)/gnat_stub.o: arch/riscv32/gnat_stub.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/demo.o: user/demo.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/mochi.o: kernel/mochi.adb kernel/mochi.ads kernel/mochi_core.ads | $(BUILD)
	cd $(BUILD) && $(ADA_CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -gnatec=$(CURDIR)/kernel/kernel.adc -I../kernel -I$(ADA_RUNTIME) -c ../kernel/mochi.adb -o mochi.o
$(BUILD)/mochi_core.o: kernel/mochi_core.adb kernel/mochi_core.ads | $(BUILD)
	cd $(BUILD) && $(ADA_CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -gnatec=$(CURDIR)/kernel/kernel.adc -I../kernel -I$(ADA_RUNTIME) -c ../kernel/mochi_core.adb -o mochi_core.o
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
