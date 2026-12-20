/* All other tasks exit while the supervisor sleeps: kernel must WFI safely. */
.option norvc
.section .user0.text,"ax"
.globl user0
user0:
    li a0, 5
    li a1, 200000
    ecall
    bnez a0, fail
    li a0, 1
    ecall
    li t0, 0x100
    bne a0, t0, fail
    li t0, 1
    bne a1, t0, fail
    li t0, 2
    bne a2, t0, fail
    bnez a3, fail
    li a0, 1
    ecall
    li t0, 0x100
    bne a0, t0, fail
    li t0, 2
    bne a1, t0, fail
    bne a2, t0, fail
    bnez a3, fail
    li a0, 7
    li a1, 0
    ecall
fail:
    li a0, 7
    li a1, 1
    ecall
1:  j 1b
.section .user1.text,"ax"
.globl user1
user1:
    li a0, 4
    li a1, 0
    ecall
2:  j 2b
.section .user2.text,"ax"
.globl user2
user2:
    li a0, 4
    li a1, 0
    ecall
3:  j 3b
