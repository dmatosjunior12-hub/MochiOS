OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY { RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 16M }
PHDRS {
  krx PT_LOAD FLAGS(5); kro PT_LOAD FLAGS(4); krw PT_LOAD FLAGS(6);
  u0rx PT_LOAD FLAGS(5); u0rw PT_LOAD FLAGS(6);
  u1rx PT_LOAD FLAGS(5); u1rw PT_LOAD FLAGS(6);
  u2rx PT_LOAD FLAGS(5); u2rw PT_LOAD FLAGS(6);
}
SECTIONS
{
  . = ORIGIN(RAM);
  .text : { KEEP(*(.text.boot)) KEEP(*(.text.trap)) *(.text .text.*) } > RAM :krx
  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > RAM :kro
  ASSERT(. <= 0x80007000, "kernel code/rodata exceeds reserved memory")

  /* Diagnostic guard: NOT a hardware access-fault guard. Stack grows down
     into this gap, away from .data/.bss and the frames above the stack. */
  .kernel_guard 0x80007000 (NOLOAD) : {
    . += 4092; __kernel_canary = .; . += 4;
  } > RAM :krw
  .kernel_stack 0x80008000 (NOLOAD) : {
    __kernel_stack_bottom = .; . += 4096; __kernel_stack_top = .;
  } > RAM :krw
  .data 0x80009000 : { *(.data .data.* .sdata .sdata.*) } > RAM :krw
  .bss (NOLOAD) : ALIGN(16) {
    __bss_start = .; *(.bss .bss.* .sbss .sbss.* COMMON) . = ALIGN(16); __bss_end = .;
  } > RAM :krw
  ASSERT(. <= 0x80010000, "kernel data exceeds reserved memory")

  .user0_text 0x80010000 : { KEEP(*(.user0.text)) } > RAM :u0rx
  ASSERT(SIZEOF(.user0_text) <= 0x1000, "user0 code too large")
  .user0_data 0x80011000 (NOLOAD) : { __user0_data = .; . += 0x1000; __user0_stack = .; } > RAM :u0rw
  .user1_text 0x80012000 : { KEEP(*(.user1.text)) } > RAM :u1rx
  ASSERT(SIZEOF(.user1_text) <= 0x1000, "user1 code too large")
  .user1_data 0x80013000 (NOLOAD) : { __user1_data = .; . += 0x1000; __user1_stack = .; } > RAM :u1rw
  .user2_text 0x80014000 : { KEEP(*(.user2.text)) } > RAM :u2rx
  ASSERT(SIZEOF(.user2_text) <= 0x1000, "user2 code too large")
  .user2_data 0x80015000 (NOLOAD) : { __user2_data = .; . += 0x1000; __user2_stack = .; } > RAM :u2rw
  ASSERT((ADDR(.user0_text) & 0xfff) == 0, "user0 RX alignment")
  ASSERT((ADDR(.user1_text) & 0xfff) == 0, "user1 RX alignment")
  ASSERT((ADDR(.user0_data) & 0xfff) == 0, "user0 RW alignment")
  ASSERT((ADDR(.user1_data) & 0xfff) == 0, "user1 RW alignment")
  ASSERT((ADDR(.user2_text) & 0xfff) == 0, "user2 RX alignment")
  ASSERT((ADDR(.user2_data) & 0xfff) == 0, "user2 RW alignment")
  /* The boot scrub walks [__userN_data, __userN_stack): pages must stay 4 KiB. */
  ASSERT(SIZEOF(.user0_data) == 0x1000, "user0 data page size")
  ASSERT(SIZEOF(.user1_data) == 0x1000, "user1 data page size")
  ASSERT(SIZEOF(.user2_data) == 0x1000, "user2 data page size")
  /DISCARD/ : { *(.eh_frame*) *(.comment*) *(.note*) }
}
