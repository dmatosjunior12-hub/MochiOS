with Mochi_Core;
package body Mochi with SPARK_Mode is
   use type Mochi_Core.Word, Mochi_Core.Trap_Kind, Mochi_Core.Task_Status,
     Mochi_Core.Disposition;
   -- Platform imports are trusted and outside the scope of SPARK proofs.
   function Arg (Task_Id, Reg : Word) return Word
     with Import, Convention => C, External_Name => "arch_arg";
   procedure Set_Arg (Task_Id, Reg, Value : Word)
     with Import, Convention => C, External_Name => "arch_set_arg";
   procedure Log (Event : Word)
     with Import, Convention => C, External_Name => "arch_log";
   procedure Finish (Success : Word)
     with Import, Convention => C, External_Name => "arch_finish", No_Return;
   procedure Arm_Timer (Ticks : Word)
     with Import, Convention => C, External_Name => "arch_arm_timer";
   procedure Ack_Timer
     with Import, Convention => C, External_Name => "arch_ack_timer";
   procedure Wait_Timer
     with Import, Convention => C, External_Name => "arch_wait_timer";

   Machine : Mochi_Core.State :=
     (Tasks => (others => (Status => Mochi_Core.Ready, Peer => 0, Exit_Code => 0,
                           Fault_Cause => 0, Fault_Tval => 0)),
      Current => 0, Pending_Fault => 0, Pending_Exit => 0,
      Timer_Armed => False, Timer_Owner => 0);

   procedure Apply (D : Mochi_Core.Decision) is
   begin
      for T in Mochi_Core.Task_Id loop
         if D.Updates (T).Write_A0 then
            Set_Arg (Word (T), 10, Word (D.Updates (T).A0));
         end if;
         if D.Updates (T).Write_A1 then
            Set_Arg (Word (T), 11, Word (D.Updates (T).A1));
         end if;
         if D.Updates (T).Write_A2 then
            Set_Arg (Word (T), 12, Word (D.Updates (T).A2));
         end if;
         if D.Updates (T).Write_A3 then
            Set_Arg (Word (T), 13, Word (D.Updates (T).A3));
         end if;
         if D.Updates (T).Write_A4 then
            Set_Arg (Word (T), 14, Word (D.Updates (T).A4));
         end if;
      end loop;
      case D.Timer is
         when Mochi_Core.No_Timer_Action => null;
         when Mochi_Core.Arm_Timer => Arm_Timer (Word (D.Timer_Delta));
         when Mochi_Core.Cancel_Timer => Ack_Timer;
      end case;
   end Apply;

   procedure Init is
   begin
      Mochi_Core.Reset (Machine);
      Ack_Timer;
      Log (0);
   end Init;

   function Trap (Cause, Value : Word) return Word is
      Kind : Mochi_Core.Trap_Kind;
      D : Mochi_Core.Decision;
      Current : constant Word := Word (Machine.Current);
      Operation, A1, A2 : Word := 0;
   begin
      if Cause = 8 then
         Kind := Mochi_Core.System_Call;
         Operation := Arg (Current, 10);
         A1 := Arg (Current, 11);
         A2 := Arg (Current, 12);
      elsif Cause = 16#8000_0007# then
         -- Mask and disarm before waking any task to prevent IRQ storms.
         Ack_Timer;
         Kind := Mochi_Core.Timer_Interrupt;
      elsif (Cause and 16#8000_0000#) /= 0 then
         Kind := Mochi_Core.Unexpected_Interrupt;
      else
         -- User fault: carry mcause and mtval into the core for the event.
         Kind := Mochi_Core.User_Fault;
         A1 := Cause;
         A2 := Value;
      end if;
      Mochi_Core.Step (Machine, Kind, Mochi_Core.Word (Operation),
                       Mochi_Core.Word (A1), Mochi_Core.Word (A2), D);
      Apply (D);
      if Cause = 8 and then Current = 0 and then Operation = 3 and then A1 = 1
        and then D.Updates (1).Write_A0
        and then D.Updates (1).A0 = Mochi_Core.Status_Ok
      then
         Log (1);
      elsif Kind = Mochi_Core.User_Fault and then Current = 1 then
         Log (2);
      elsif Kind = Mochi_Core.Timer_Interrupt and then Current = 2 then
         Log (3);
      elsif Cause = 8 and then Current = 2 and then Operation = 2
        and then Machine.Tasks (2).Status = Mochi_Core.Reply_Wait
      then
         Log (4);
      elsif Cause = 8 and then Current = 2 and then Operation = 4 then
         Log (5);
      end if;
      while D.Outcome = Mochi_Core.Idle loop
         Log (8);
         -- Kernel stays in M-mode with MIE clear: poll a pending enabled MTI.
         Wait_Timer;
         Ack_Timer;
         Mochi_Core.Step (Machine, Mochi_Core.Timer_Interrupt, 0, 0, 0, D);
         Apply (D);
      end loop;
      case D.Outcome is
         when Mochi_Core.Resume => return Word (D.Next);
         when Mochi_Core.Idle => Finish (0);
         when Mochi_Core.Stop_Success => Log (6); Finish (1);
         when Mochi_Core.Stop_Failure => Log (7); Finish (0);
      end case;
   end Trap;
end Mochi;
