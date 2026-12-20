.option norvc
.section .user0.text,"ax"
.globl user0
user0:
    li a0, 1
    ecall
    li t0, 0x100
    bne a0, t0, fail0
    li t0, 1
    bne a1, t0, fail0
    li t0, 2
    bne a2, t0, fail0
    bnez a3, fail0
    li a0, 1
    ecall
    li t0, 0x100
    bne a0, t0, fail0
    li t0, 2
    bne a1, t0, fail0
    bne a2, t0, fail0
    bnez a3, fail0
    li a0, 7
    li a1, 0
    ecall
fail0:
    li a0, 7
    li a1, 1
    ecall
1:  j 1b
.section .user1.text,"ax"
.globl user1
user1:
    li a0, 2  /* task 1 -> task 2 not in static send policy */
    li a1, 2
    li a2, 42
    ecall
    li t0, 3
    bne a0, t0, fail1
    li a0, 2  /* out of range target */
    li a1, 3
    ecall
    li t0, 2
    bne a0, t0, fail1
    li a0, 3  /* forged reply */
    li a1, 2
    li a2, 42
    ecall
    li t0, 2
    bne a0, t0, fail1
    li a0, 7  /* only supervisor may shut down QEMU */
    li a1, 0
    ecall
    li t0, 3
    bne a0, t0, fail1
    li a0, 99 /* unknown operation */
    ecall
    li t0, 2
    bne a0, t0, fail1
    li a0, 4
    li a1, 0
    ecall
fail1:
    li a0, 4
    li a1, 1
    ecall
2:  j 2b
.section .user2.text,"ax"
.globl user2
user2:
    li a0, 4
    li a1, 0
    ecall
3:  j 3b
