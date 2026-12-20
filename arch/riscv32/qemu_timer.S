/* QEMU virt CLINT, hart 0, RV32. No assumptions about ESP32 peripherals. */
.option norvc
.section .text,"ax"
.globl arch_arm_timer
.type arch_arm_timer,@function
arch_arm_timer:
    /* Stable read of mtime: hi/lo/hi; delta is bounded and positive. */
    li t0, 0x0200bff8
1:  lw t1, 4(t0)
    lw t2, 0(t0)
    lw t3, 4(t0)
    bne t1, t3, 1b
    add t3, t2, a0
    sltu t4, t3, t2
    add t1, t1, t4
    /* A deadline crossing 2^64 cannot be represented: fail closed. */
    beqz t4, 2f
    beqz t1, .Ltimer_overflow
2:  /* Avoid transient early interrupts during a 64-bit write on RV32. */
    li t0, 0x02004000
    li t2, -1
    sw t2, 4(t0)
    sw t3, 0(t0)
    sw t1, 4(t0)
    fence iorw, iorw
    li t0, 0x80
    csrs mie, t0
    ret
.Ltimer_overflow:
    li a0, 0
    j arch_finish
.size arch_arm_timer, .-arch_arm_timer

.globl arch_ack_timer
.type arch_ack_timer,@function
arch_ack_timer:
    /* Mask first and disarm before the kernel wakes any task. */
    li t0, 0x80
    csrc mie, t0
    li t0, 0x02004000
    li t1, -1
    sw t1, 4(t0)
    sw t1, 0(t0)
    fence iorw, iorw
    ret
.size arch_ack_timer, .-arch_ack_timer

.globl arch_wait_timer
.type arch_wait_timer,@function
arch_wait_timer:
    /* MIE remains off in M-mode. Poll before WFI to avoid lost wakeups. */
1:  csrr t0, mip
    csrr t1, mie
    and t0, t0, t1
    andi t0, t0, 0x80
    bnez t0, 2f
    wfi
    j 1b
2:  ret
.size arch_wait_timer, .-arch_wait_timer
