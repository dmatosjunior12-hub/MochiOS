-- Behavior mirrors the removed platform.S/qemu_timer.S/gnat_stub.S exactly,
-- including fail-closed paths and the 64-bit mtime read/write sequence.
with System;
with System.Machine_Code;

package body Qemu_Bsp with SPARK_Mode => Off is

   use System.Machine_Code;

   type Byte is mod 2 ** 8;

   UART_THR : Byte with Volatile,
     Address => System'To_Address (16#1000_0000#);
   UART_LSR : Byte with Volatile,
     Address => System'To_Address (16#1000_0005#);
   Finisher : Word with Volatile,
     Address => System'To_Address (16#0010_0000#);

   MTIME_LO     : Word with Volatile,
     Address => System'To_Address (16#0200_BFF8#);
   MTIME_HI     : Word with Volatile,
     Address => System'To_Address (16#0200_BFFC#);
   MTIMECMP_LO  : Word with Volatile,
     Address => System'To_Address (16#0200_4000#);
   MTIMECMP_HI  : Word with Volatile,
     Address => System'To_Address (16#0200_4004#);

   MTIE    : constant Word := 16#80#;
   TX_RDY  : constant Byte := 16#20#;
   -- Per-byte poll budget of the original assembly (0x100000 iterations).
   TX_BUDGET : constant := 16#10_0000#;

   M0 : constant String := "[mochi] boot rv32; 3 dominios U-mode" & ASCII.LF;
   M1 : constant String := "[mochi] ipc cliente: call/reply ok" & ASCII.LF;
   M2 : constant String := "[mochi] task 1: fault isolado" & ASCII.LF;
   M3 : constant String := "[mochi] timer: task 2 preemptada" & ASCII.LF;
   M4 : constant String := "[mochi] worker: ipc e registradores ok" & ASCII.LF;
   M5 : constant String := "[mochi] task 2: terminou" & ASCII.LF;
   M6 : constant String := "[mochi] supervisor: fim ok" & ASCII.LF;
   M7 : constant String := "[mochi] falha no kernel ou supervisor" & ASCII.LF;
   M8 : constant String := "[mochi] idle: aguardou timer" & ASCII.LF;

   All_Messages : constant String :=
     M0 & M1 & M2 & M3 & M4 & M5 & M6 & M7 & M8;

   -- Start offset of each message inside All_Messages.
   Offsets : constant array (0 .. 8) of Natural :=
     (0, M0'Length, M0'Length + M1'Length, M0'Length + M1'Length + M2'Length,
      M0'Length + M1'Length + M2'Length + M3'Length,
      M0'Length + M1'Length + M2'Length + M3'Length + M4'Length,
      M0'Length + M1'Length + M2'Length + M3'Length + M4'Length + M5'Length,
      M0'Length + M1'Length + M2'Length + M3'Length + M4'Length + M5'Length
        + M6'Length,
      M0'Length + M1'Length + M2'Length + M3'Length + M4'Length + M5'Length
        + M6'Length + M7'Length);
   Total : constant Natural := All_Messages'Length;

   procedure Finish (Code : Word) is
   begin
      -- 0x13333 for Code = 0, 0x5555 otherwise; then park forever.
      Finisher := (if Code = 0 then 16#1_3333# else 16#5555#);
      loop
         null;
      end loop;
   end Finish;

   procedure Put_Str (S : String) is
   begin
      for C of S loop
         -- The assembly reloads the poll budget for every byte.
         declare
            Budget : Natural := TX_BUDGET;
         begin
         loop
            exit when (UART_LSR and TX_RDY) /= 0;
            Budget := Budget - 1;
            if Budget = 0 then
               Finish (0);
            end if;
         end loop;
         UART_THR := Byte (Character'Pos (C));
         end;
      end loop;
   end Put_Str;

   procedure Log (Event : Word) is
   begin
      if Event > 8 then
         Finish (0);
      end if;
      declare
         Idx : constant Natural := Natural (Event);
         Stop : constant Natural :=
           (if Idx = 8 then Total else Offsets (Idx + 1));
      begin
         Put_Str (All_Messages (Offsets (Idx) + 1 .. Stop));
      end;
   end Log;

   procedure Read_Mip (V : out Word) is
   begin
      Asm ("csrr %0, mip", Outputs => Word'Asm_Output ("=r", V), Volatile => True);
   end Read_Mip;

   procedure Read_Mie (V : out Word) is
   begin
      Asm ("csrr %0, mie", Outputs => Word'Asm_Output ("=r", V), Volatile => True);
   end Read_Mie;

   procedure Arm_Timer (Ticks : Word) is
      Hi1, Lo, Hi2 : Word;
      New_Lo, New_Hi, Carry : Word;
   begin
      -- Stable read of mtime: hi/lo/hi; delta is bounded and positive.
      loop
         Hi1 := MTIME_HI;
         Lo := MTIME_LO;
         Hi2 := MTIME_HI;
         exit when Hi1 = Hi2;
      end loop;
      New_Lo := Lo + Ticks;
      Carry := (if New_Lo < Lo then 1 else 0);
      -- A deadline crossing 2^64 cannot be represented: fail closed.
      if Carry /= 0 then
         New_Hi := Hi1 + Carry;
         if New_Hi = 0 then
            Finish (0);
         end if;
      else
         New_Hi := Hi1;
      end if;
      -- Avoid transient early interrupts during a 64-bit write on RV32.
      MTIMECMP_HI := Word'Last;
      MTIMECMP_LO := New_Lo;
      MTIMECMP_HI := New_Hi;
      Asm ("fence iorw, iorw", Volatile => True);
      Asm ("csrs mie, %0", Inputs => Word'Asm_Input ("r", MTIE), Volatile => True);
   end Arm_Timer;

   procedure Ack_Timer is
   begin
      -- Mask first and disarm before the kernel wakes any task.
      Asm ("csrc mie, %0", Inputs => Word'Asm_Input ("r", MTIE), Volatile => True);
      MTIMECMP_HI := Word'Last;
      MTIMECMP_LO := Word'Last;
      Asm ("fence iorw, iorw", Volatile => True);
   end Ack_Timer;

   procedure Wait_Timer is
      Pending, Enabled : Word;
   begin
      -- MIE remains off in M-mode. Poll before WFI to avoid lost wakeups.
      loop
         Read_Mip (Pending);
         Read_Mie (Enabled);
         exit when (Pending and Enabled and MTIE) /= 0;
         Asm ("wfi", Volatile => True);
      end loop;
   end Wait_Timer;

   procedure Last_Chance_Handler is
   begin
      -- Unexpected internal failure: signal non-zero (0x5555 = fail in the
      -- QEMU test harness) instead of parking, which would hang QEMU.
      Finish (1);
   end Last_Chance_Handler;
end Qemu_Bsp;