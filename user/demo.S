.option norvc
.section .user0.text,"ax"
.globl user0
user0:
    li a0, 1             /* receive request */
    ecall
    bnez a0, user0_fail
    li t0, 1
    bne a1, t0, user0_fail
    li t0, 0x1234
    bne a2, t0, user0_fail
    li a0, 3             /* reply client 1 */
    li a1, 1
    li a2, 0x1235
    ecall
    bnez a0, user0_fail
    li a0, 1             /* fault notification */
    ecall
    li t0, 0x100
    bne a0, t0, user0_fail
    li t0, 1
    bne a1, t0, user0_fail
    bne a2, t0, user0_fail
    li a0, 5             /* one-shot sleep; task 2 runs while asleep */
    li a1, 100000
    ecall
    bnez a0, user0_fail
    li a0, 1             /* receive worker request after timer IRQ */
    ecall
    bnez a0, user0_fail
    li t0, 2
    bne a1, t0, user0_fail
    li t0, 0xcafe
    bne a2, t0, user0_fail
    li a0, 3             /* reply worker */
    li a1, 2
    li a2, 0xd00d
    ecall
    bnez a0, user0_fail
    li a0, 1             /* wait for worker exit notification */
    ecall
    li t0, 0x100
    bne a0, t0, user0_fail
    li t0, 2
    bne a1, t0, user0_fail
    bne a2, t0, user0_fail
    bnez a3, user0_fail
    li a0, 7             /* privileged QEMU demo shutdown success */
    li a1, 0
    ecall
user0_fail:
    li a0, 7
    li a1, 1
    ecall
1:  j 1b

.section .user1.text,"ax"
.globl user1
user1:
    li a0, 2             /* call supervisor */
    li a1, 0
    li a2, 0x1234
    ecall
    bnez a0, user1_fail
    li t0, 0x1235
    bne a1, t0, user1_fail
    li t0, 0x80000000
    lw t1, 0(t0)         /* PMP must deny */
user1_fail:
    li a0, 4             /* abnormal exit if protection failed */
    li a1, 1
    ecall
1:  j 1b

.section .user2.text,"ax"
.globl user2, worker_hot_start, worker_hot_end
user2:
    li t0, 0x24681357
    li t3, 0x24681357
    li s2, 20000000
worker_hot_start:
    bne t0, t3, user2_fail
    addi s2, s2, -1
    bnez s2, worker_hot_start
worker_hot_end:
2:  li a0, 2             /* call supervisor; retry while it is not receiving */
    li a1, 0
    li a2, 0xcafe
    ecall
    li t1, 1
    beq a0, t1, 2b
    bnez a0, user2_fail
    li t1, 0xd00d
    bne a1, t1, user2_fail
    li a0, 4
    li a1, 0
    ecall
user2_fail:
    li a0, 4
    li a1, 1
    ecall
3:  j 3b
