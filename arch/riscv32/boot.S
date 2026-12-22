/* One hart; M-mode handles traps with interrupts masked. mscratch is armed
   immediately before mret; trap_entry checks MPP in the transition window. */
#include "qemu_bsp.h"
.option norvc
.section .text.boot,"ax"
.globl _start
_start:
    /* No software handler can cover a fault before mtvec is installed. */
    csrw mscratch, zero
    la t0, trap_entry
    csrw mtvec, t0
    csrw mie, zero
    csrci mstatus, 8
    csrr t0, mhartid
    bnez t0, .Lpark
    la sp, __kernel_stack_top
    la t0, __bss_start
    la t1, __bss_end
.Lzero:
    bgeu t0, t1, .Lzero_done
    sw zero, 0(t0)
    addi t0, t0, 4
    j .Lzero
.Lzero_done:
    la t0, __kernel_canary
    li t1, 0x6d6f6368
    sw t1, 0(t0)
    /* User data pages are NOLOAD: fill with ones, zero, then read back.
       The verification keeps the loop self-testing even where RAM powers
       up cleared (QEMU); a broken loop fails closed before any task runs. */
    la a0, __user0_data
    la a1, __user0_stack
    call .Lscrub_page
    la a0, __user1_data
    la a1, __user1_stack
    call .Lscrub_page
    la a0, __user2_data
    la a1, __user2_stack
    call .Lscrub_page
    la t0, frames
    la t1, __user0_stack
    sw t1, 8(t0)
    la t1, user0
    sw t1, 128(t0)
    la t0, frames + 144
    la t1, __user1_stack
    sw t1, 8(t0)
    la t1, user1
    sw t1, 128(t0)
    la t0, frames + 288
    la t1, __user2_stack
    sw t1, 8(t0)
    la t1, user2
    sw t1, 128(t0)
    call mochi_init
    li a0, 0
    j arch_enter
.Lpark:
    wfi
    j .Lpark

/* a0 = start, a1 = end (exclusive): fill with ones, zero, verify.
   Any non-zero readback takes the fail-closed kernel path. Clobbers
   t0-t4; ra is free while _start has no pending return. */
.Lscrub_page:
    mv t4, a0
    li t2, -1
1:  bgeu t4, a1, 2f
    sw t2, 0(t4)
    addi t4, t4, 4
    j 1b
2:  mv t4, a0
3:  bgeu t4, a1, 4f
    sw zero, 0(t4)
    addi t4, t4, 4
    j 3b
4:  mv t4, a0
5:  bgeu t4, a1, 6f
    lw t3, 0(t4)
    bnez t3, .Lkernel_fault
    addi t4, t4, 4
    j 5b
6:  ret

.section .text.trap,"ax"
.align 2
trap_entry:
    csrrw sp, mscratch, sp
    beqz sp, .Lkernel_fault
    /* Offset 132 is private scratch, not the saved t0 slot at offset 20. */
    sw t0, 132(sp)
    /* mscratch may already be armed while arch_enter still runs in M-mode.
       Never dispatch an M/S-mode trap as a user fault. */
    csrr t0, mstatus
    srli t0, t0, 11
    andi t0, t0, 3
    bnez t0, .Lkernel_fault
    lw t0, 132(sp)
    sw t0, 20(sp)
    csrr t0, mscratch
    sw t0, 8(sp)
    sw ra, 4(sp)
    sw gp, 12(sp)
    sw tp, 16(sp)
    sw t1, 24(sp)
    sw t2, 28(sp)
    sw s0, 32(sp)
    sw s1, 36(sp)
    sw a0, 40(sp)
    sw a1, 44(sp)
    sw a2, 48(sp)
    sw a3, 52(sp)
    sw a4, 56(sp)
    sw a5, 60(sp)
    sw a6, 64(sp)
    sw a7, 68(sp)
    sw s2, 72(sp)
    sw s3, 76(sp)
    sw s4, 80(sp)
    sw s5, 84(sp)
    sw s6, 88(sp)
    sw s7, 92(sp)
    sw s8, 96(sp)
    sw s9, 100(sp)
    sw s10, 104(sp)
    sw s11, 108(sp)
    sw t3, 112(sp)
    sw t4, 116(sp)
    sw t5, 120(sp)
    sw t6, 124(sp)
    csrr t0, mepc
    csrr a0, mcause
    csrr a1, mtval
    li t1, 8
    bne a0, t1, .Lsave_pc
    addi t0, t0, 4 /* ecall is always a 32-bit instruction */
.Lsave_pc:
    sw t0, 128(sp)
    csrw mscratch, zero
    la sp, __kernel_stack_top
    la t0, __kernel_canary
    lw t0, 0(t0)
    li t1, 0x6d6f6368
    bne t0, t1, .Lkernel_fault
    call mochi_trap
    j arch_enter
.Lkernel_fault:
    /* We are not on a usable stack here; fail without touching it. */
    li t0, 0x100000
    li t1, 0x13333
    sw t1, 0(t0)
1:  j 1b

/* a0 = task ID. Reprograms PMP on every switch; no lazy-switch claims. */
.globl arch_enter
arch_enter:
    la t0, __kernel_canary
    lw t0, 0(t0)
    li t1, 0x6d6f6368
    bne t0, t1, .Lkernel_fault
    li t0, 3
    bgeu a0, t0, .Lkernel_fault
    li t0, 144
    mul t0, a0, t0
    la t1, frames
    add t1, t1, t0
    beqz a0, .Lpmp0
    li t2, 1
    beq a0, t2, .Lpmp1
    li t2, 0x200051ff /* NAPOT 0x80014000 / 4 KiB */
    li t3, 0x200055ff /* NAPOT 0x80015000 / 4 KiB */
    j .Lpmp_set
.Lpmp1:
    li t2, 0x200049ff /* NAPOT 0x80012000 / 4 KiB */
    li t3, 0x20004dff /* NAPOT 0x80013000 / 4 KiB */
    j .Lpmp_set
.Lpmp0:
    li t2, 0x200041ff /* NAPOT 0x80010000 / 4 KiB */
    li t3, 0x200045ff /* NAPOT 0x80011000 / 4 KiB */
.Lpmp_set:
    csrw pmpcfg0, zero
    csrw pmpcfg1, zero
    csrw pmpcfg2, zero
    csrw pmpcfg3, zero
    csrw pmpaddr0, t2
    csrw pmpaddr1, t3
    csrr t4, pmpaddr0
    bne t4, t2, .Lpmp_fail
    csrr t4, pmpaddr1
    bne t4, t3, .Lpmp_fail
    csrr t4, pmpcfg1
    bnez t4, .Lpmp_fail
    csrr t4, pmpcfg2
    bnez t4, .Lpmp_fail
    csrr t4, pmpcfg3
    bnez t4, .Lpmp_fail
    li t2, 0x1b1d /* entry0 RX NAPOT; entry1 RW NAPOT */
    csrw pmpcfg0, t2
    csrr t2, pmpcfg0
    li t3, 0x1b1d
    bne t2, t3, .Lpmp_fail
    /* Selected BSP synchronizes PMP when its hardware requires it. */
    MOCHI_BSP_SYNC_PMP
    lw t2, 128(t1)
    csrw mepc, t2
    /* MPP=U, MPRV=0; mret enables interrupts using MPIE. */
    li t2, 0x21888
    csrc mstatus, t2
    li t2, 0x80
    csrs mstatus, t2
    lw ra, 4(t1)
    lw gp, 12(t1)
    lw tp, 16(t1)
    lw t0, 20(t1)
    lw t2, 28(t1)
    lw s0, 32(t1)
    lw s1, 36(t1)
    lw a0, 40(t1)
    lw a1, 44(t1)
    lw a2, 48(t1)
    lw a3, 52(t1)
    lw a4, 56(t1)
    lw a5, 60(t1)
    lw a6, 64(t1)
    lw a7, 68(t1)
    lw s2, 72(t1)
    lw s3, 76(t1)
    lw s4, 80(t1)
    lw s5, 84(t1)
    lw s6, 88(t1)
    lw s7, 92(t1)
    lw s8, 96(t1)
    lw s9, 100(t1)
    lw s10, 104(t1)
    lw s11, 108(t1)
    lw t3, 112(t1)
    lw t4, 116(t1)
    lw t5, 120(t1)
    lw t6, 124(t1)
    lw sp, 8(t1)
    csrw mscratch, t1
    lw t1, 24(t1)
    mret
.Lpmp_fail:
    li a0, 0
    j arch_finish

/* Reject invalid indices even if a future trusted Ada caller has a bug. */
.globl arch_arg
arch_arg:
    li t0, 3
    bgeu a0, t0, .Lbad_arch_args
    li t0, 32
    bgeu a1, t0, .Lbad_arch_args
    li t0, 144
    mul t0, a0, t0
    slli a1, a1, 2
    la t1, frames
    add t0, t0, t1
    add t0, t0, a1
    lw a0, 0(t0)
    ret
.globl arch_set_arg
arch_set_arg:
    li t0, 3
    bgeu a0, t0, .Lbad_arch_args
    li t0, 32
    bgeu a1, t0, .Lbad_arch_args
    li t0, 144
    mul t0, a0, t0
    slli a1, a1, 2
    la t1, frames
    add t0, t0, t1
    add t0, t0, a1
    sw a2, 0(t0)
    ret
.Lbad_arch_args:
    li a0, 0
    j arch_finish

.section .bss,"aw",@nobits
.align 4
frames: .space 432
