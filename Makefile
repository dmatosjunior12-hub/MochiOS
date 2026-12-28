# RV32-capable GCC with an Ada frontend plus matching binutils on PATH.
# Defaults assume a bare-metal riscv64-elf-* toolchain; override per site:
#   make CC=riscv64-linux-gnu-gcc-14 CROSS=riscv64-linux-gnu- audit
#   make ADA_RUNTIME=/caminho/para/lib/gnat/light-rv32imac/gnat all
CROSS ?= riscv64-elf-
ifeq ($(origin CC),default)
CC := $(CROSS)gcc
endif
# Ada frontend for the kernel sources; follows CC unless overridden.
ADA_CC ?= $(CC)
# Extra directory of runtime .ali units; empty uses the compiler defaults.
ADA_RUNTIME ?=
ADA_RUNTIME_I := $(if $(strip $(ADA_RUNTIME)),-I$(ADA_RUNTIME))
OBJDUMP ?= $(CROSS)objdump
BUILD := build
# Sem -msmall-data-limit=0: o gnat1 do GCC 12.2.0 (riscv) trata o valor
# como argumento avulso e aborta com "you must provide one source file".
# Os objs do kernel não geram .sdata/.sbss (logo não há acessos GP-relative
# e o boot.S, que não inicializa gp, permanece correto); o linker.ld ainda
# cobre .sdata/.sbss nas seções .data/.bss.
ARCHFLAGS := -march=rv32imac_zicsr -mabi=ilp32 -mno-relax
COMMON := $(ARCHFLAGS) -fno-pie -fno-pic -fno-stack-protector -O2
OBJS := $(BUILD)/boot.o $(BUILD)/qemu_bsp.o $(BUILD)/gnat_fail.o $(BUILD)/demo.o $(BUILD)/mochi.o $(BUILD)/mochi_core.o

.PHONY: all test trace mutations audit host-test host-mutations prove verify-elf clean inspect
all: $(BUILD)/mochi.elf
$(BUILD):
	mkdir -p $@
$(BUILD)/boot.o: arch/riscv32/boot.S arch/riscv32/qemu_bsp.h | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/gnat_fail.o: arch/riscv32/gnat_fail.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
# BSP em Ada substitui platform.S/qemu_timer.S/gnat_stub.S (F7).
$(BUILD)/qemu_bsp.o: arch/riscv32/qemu_bsp.ads arch/riscv32/qemu_bsp.adb kernel/kernel.adc | $(BUILD)
	cd $(BUILD) && $(ADA_CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -gnatec=$(CURDIR)/kernel/kernel.adc $(ADA_RUNTIME_I) -c ../arch/riscv32/qemu_bsp.adb -o qemu_bsp.o
$(BUILD)/demo.o: user/demo.S | $(BUILD)
	$(CC) $(COMMON) -c $< -o $@
$(BUILD)/mochi.o: kernel/mochi.adb kernel/mochi.ads kernel/mochi_core.ads kernel/kernel.adc | $(BUILD)
	cd $(BUILD) && $(ADA_CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -gnatec=$(CURDIR)/kernel/kernel.adc -I../kernel $(ADA_RUNTIME_I) -c ../kernel/mochi.adb -o mochi.o
$(BUILD)/mochi_core.o: kernel/mochi_core.adb kernel/mochi_core.ads kernel/kernel.adc | $(BUILD)
	cd $(BUILD) && $(ADA_CC) $(COMMON) -gnat2012 -gnatwa -gnatwe -gnata -gnato -gnatec=$(CURDIR)/kernel/kernel.adc -I../kernel $(ADA_RUNTIME_I) -c ../kernel/mochi_core.adb -o mochi_core.o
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
	./scripts/test-adapter-host.sh
host-mutations:
	./scripts/host-mutations.sh
prove:
	./scripts/prove-core.sh
verify-elf: all
	CROSS=$(CROSS) ./tests/verify-elf.sh
clean:
	rm -rf $(BUILD)
