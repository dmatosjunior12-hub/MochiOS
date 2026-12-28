-- M-mode BSP for QEMU virt RV32 (hart 0): UART log, finisher, CLINT timer.
-- Replaces platform.S/qemu_timer.S/gnat_stub.S; boot and trap entry stay asm.
-- Only CSR ops and WFI/FENCE remain inline asm (hardware primitives).
package Qemu_Bsp with SPARK_Mode => Off is

   type Word is mod 2 ** 32 with Size => 32;

   -- Names and semantics match the arch_* imports of the kernel adapter.
   procedure Log (Event : Word)
     with Export, Convention => C, External_Name => "arch_log";
   procedure Finish (Code : Word)
     with Export, Convention => C, External_Name => "arch_finish", No_Return;
   procedure Arm_Timer (Ticks : Word)
     with Export, Convention => C, External_Name => "arch_arm_timer";
   procedure Ack_Timer
     with Export, Convention => C, External_Name => "arch_ack_timer";
   procedure Wait_Timer
     with Export, Convention => C, External_Name => "arch_wait_timer";

   -- GNAT light runtime hook: unexpected internal failure; finishes non-zero.
   procedure Last_Chance_Handler
     with Export, Convention => C,
          External_Name => "__gnat_last_chance_handler", No_Return;
end Qemu_Bsp;