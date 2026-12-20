/* Assembly BSP hook for QEMU virt. This target implements page-based VM,
   so synchronize PMP changes even when satp.MODE is Bare.
   A different BSP must define the correct target-specific sequence; some
   no-VM targets may not implement sfence.vma at all. */
.macro MOCHI_BSP_SYNC_PMP
    sfence.vma zero, zero
.endm
