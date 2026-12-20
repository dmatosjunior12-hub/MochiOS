/* GNAT 14 fail-stop hooks used by this demo, NOT an Ada exception runtime.
   Parameters are intentionally ignored. Other missing GNAT runtime symbols
   remain link errors instead of silently disabling checks. */
.option norvc
.section .text,"ax"
.globl __gnat_rcheck_CE_Invalid_Data
.type __gnat_rcheck_CE_Invalid_Data, @function
__gnat_rcheck_CE_Invalid_Data:
    li a0, 0
    j arch_finish
.size __gnat_rcheck_CE_Invalid_Data, .-__gnat_rcheck_CE_Invalid_Data

.globl system__assertions__raise_assert_failure
.type system__assertions__raise_assert_failure, @function
system__assertions__raise_assert_failure:
    li a0, 0
    j arch_finish
.size system__assertions__raise_assert_failure, .-system__assertions__raise_assert_failure

/* Minimal freestanding memset emitted by GNAT for fixed-size records. */
.globl memset
.type memset,@function
memset:
    mv t0, a0
    beqz a2, 2f
1:  sb a1, 0(t0)
    addi t0, t0, 1
    addi a2, a2, -1
    bnez a2, 1b
2:  ret
.size memset, .-memset
