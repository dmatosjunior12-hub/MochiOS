.option norvc
.section .text,"ax"
.globl arch_log
arch_log:
    li t0, 9
    bgeu a0, t0, .Lbad_log
    la t0, messages
    slli a0, a0, 2
    add t0, t0, a0
    lw t0, 0(t0)
    li t2, 0x10000000
1:  lbu t1, 0(t0)
    beqz t1, 3f
    li t4, 0x100000
2:  lbu t3, 5(t2)
    andi t3, t3, 0x20
    bnez t3, 4f
    addi t4, t4, -1
    bnez t4, 2b
    li a0, 0
    j arch_finish
4:  sb t1, 0(t2)
    addi t0, t0, 1
    j 1b
3:  ret
.Lbad_log:
    li a0, 0
    j arch_finish
.globl arch_finish
arch_finish:
    li t0, 0x100000
    beqz a0, 1f
    li t1, 0x5555
    sw t1, 0(t0)
2:  j 2b
1:  li t1, 0x13333
    sw t1, 0(t0)
    j 2b
.section .rodata,"a"
.align 2
messages:
 .word msg0, msg1, msg2, msg3, msg4, msg5, msg6, msg7, msg8
msg0: .asciz "[mochi] boot rv32; 3 dominios U-mode\n"
msg1: .asciz "[mochi] ipc cliente: call/reply ok\n"
msg2: .asciz "[mochi] task 1: fault isolado\n"
msg3: .asciz "[mochi] timer: task 2 preemptada\n"
msg4: .asciz "[mochi] worker: ipc e registradores ok\n"
msg5: .asciz "[mochi] task 2: terminou\n"
msg6: .asciz "[mochi] supervisor: fim ok\n"
msg7: .asciz "[mochi] falha no kernel ou supervisor\n"
msg8: .asciz "[mochi] idle: aguardou timer\n"
