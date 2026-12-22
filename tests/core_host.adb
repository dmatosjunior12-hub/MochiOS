with Ada.Text_IO; use Ada.Text_IO;
with Mochi_Core; use Mochi_Core;
procedure Core_Host is
   S : State;
   D : Decision;
   procedure Check (Condition : Boolean; Text : String) is
   begin
      if not Condition then
         raise Program_Error with Text;
      end if;
   end Check;
begin
   Reset (S);
   Step (S, System_Call, 1, 0, 0, D);
   Check (S.Tasks (0).Status = Receiving and then D.Next = 1, "receive");
   Step (S, System_Call, 2, 0, 16#1234#, D);
   Check (S.Tasks (1).Status = Reply_Wait and then D.Next = 0
          and then D.Updates (0).A1 = 1 and then D.Updates (0).A2 = 16#1234#,
          "call");
   Step (S, System_Call, 3, 1, 16#1235#, D);
   Check (S.Tasks (1).Status = Ready and then D.Updates (1).A1 = 16#1235#
          and then D.Updates (0).A0 = Status_Ok, "reply");
   Step (S, System_Call, 1, 0, 0, D);
   Step (S, User_Fault, 0, 13, 16#8000_0000#, D);
   Check (S.Tasks (1).Status = Dead and then D.Next = 0
          and then D.Updates (0).A0 = Status_Event and then D.Updates (0).A1 = 1
          and then D.Updates (0).A2 = Event_Fault
          and then D.Updates (0).A3 = 13
          and then D.Updates (0).A4 = 16#8000_0000#,
          "fault notification carries cause and tval");
   Step (S, System_Call, 5, 1000, 0, D);
   Check (D.Timer = Arm_Timer and then D.Next = 2 and then S.Timer_Armed
          and then S.Tasks (0).Status = Sleeping, "sleep");
   Step (S, Timer_Interrupt, 0, 0, 0, D);
   Check (not S.Timer_Armed and then D.Next = 0 and then D.Updates (0).A0 = Status_Ok,
          "timer wake");
   Step (S, System_Call, 1, 0, 0, D);
   Step (S, System_Call, 2, 0, 16#CAFE#, D);
   Check (D.Next = 0 and then D.Updates (0).A1 = 2 and then D.Updates (0).A2 = 16#CAFE#,
          "worker call");
   Step (S, System_Call, 3, 2, 16#D00D#, D);
   Check (D.Updates (2).A1 = 16#D00D#, "worker reply");
   Step (S, System_Call, 1, 0, 0, D);
   Step (S, System_Call, 4, 0, 0, D);
   Check (D.Next = 0 and then D.Updates (0).A1 = 2 and then
          D.Updates (0).A2 = Event_Exit and then D.Updates (0).A3 = 0
          and then D.Updates (0).Write_A4 and then D.Updates (0).A4 = 0,
          "exit notification");
   Step (S, System_Call, 7, 0, 0, D);
   Check (D.Outcome = Stop_Success, "shutdown");

   Reset (S); S.Current := 1;
   Step (S, System_Call, 2, 2, 9, D);
   Check (D.Updates (1).A0 = Status_Denied and then S.Tasks (1).Status = Ready,
          "capability denied");
   Reset (S); S.Current := 1;
   Step (S, System_Call, 2, 3, 9, D);
   Check (D.Updates (1).A0 = Status_Bad, "invalid target");
   Reset (S); S.Current := 1;
   Step (S, System_Call, 2, 0, 9, D);
   Check (D.Updates (1).A0 = Status_Busy, "busy server");
   Reset (S); S.Current := 1; S.Tasks (0).Status := Dead;
   Step (S, System_Call, 2, 0, 9, D);
   Check (D.Updates (1).A0 = Status_Dead, "dead server");
   Reset (S); S.Current := 2; S.Tasks (1).Status := Reply_Wait; S.Tasks (1).Peer := 0;
   Step (S, System_Call, 3, 1, 9, D);
   Check (D.Updates (2).A0 = Status_Bad and then S.Tasks (1).Status = Reply_Wait,
          "reply spoofing");
   Reset (S); S.Current := 2;
   Step (S, System_Call, 7, 0, 0, D);
   Check (D.Updates (2).A0 = Status_Denied and then D.Outcome = Resume,
          "shutdown capability");
   Reset (S); S.Current := 2; S.Tasks (0).Status := Receiving;
   S.Tasks (1).Status := Reply_Wait; S.Tasks (1).Peer := 2;
   Step (S, User_Fault, 0, 5, 16#0000_2000#, D);
   Check (S.Tasks (2).Status = Dead and then S.Tasks (1).Status = Ready
          and then D.Updates (1).A0 = Status_Dead
          and then D.Updates (0).A0 = Status_Event and then D.Updates (0).A1 = 2
          and then D.Updates (0).A3 = 5
          and then D.Updates (0).A4 = 16#0000_2000#,
          "fault unblocks peer and notifies supervisor");

   Reset (S); S.Tasks (0).Status := Sleeping; S.Timer_Armed := True; S.Timer_Owner := 0;
   S.Current := 1;
   Step (S, User_Fault, 0, 7, 16#0000_1000#, D);
   Step (S, System_Call, 4, 42, 0, D);
   Check (D.Outcome = Idle and then S.Pending_Fault = 2 and then S.Pending_Exit = 4,
          "queued events and idle");
   Step (S, Timer_Interrupt, 0, 0, 0, D);
   Check (D.Next = 0, "idle wake");
   Step (S, System_Call, 1, 0, 0, D);
   Check (D.Updates (0).A1 = 1 and then D.Updates (0).A2 = Event_Fault
          and then D.Updates (0).A3 = 7
          and then D.Updates (0).A4 = 16#0000_1000#,
          "queued fault first carries stored diagnostics");
   Step (S, System_Call, 1, 0, 0, D);
   Check (D.Updates (0).A1 = 2 and then D.Updates (0).A2 = Event_Exit
          and then D.Updates (0).A3 = 42, "queued exit status");

   Reset (S);
   Step (S, System_Call, 5, 0, 0, D);
   Check (D.Updates (0).A0 = Status_Bad, "zero sleep");
   Reset (S);
   Step (S, System_Call, 5, Max_Delay + 1, 0, D);
   Check (D.Updates (0).A0 = Status_Bad, "too long sleep");
   Reset (S); S.Timer_Armed := True; S.Timer_Owner := 1; S.Tasks (1).Status := Sleeping;
   Step (S, System_Call, 5, 50, 0, D);
   Check (D.Updates (0).A0 = Status_Busy, "single timer busy");
   Reset (S);
   Step (S, Timer_Interrupt, 0, 0, 0, D);
   Check (D.Outcome = Stop_Failure, "spurious timer");
   Reset (S);
   Step (S, Unexpected_Interrupt, 0, 0, 0, D);
   Check (D.Outcome = Stop_Failure, "unexpected interrupt");

   for T0 in Task_Status loop
      for T1 in Task_Status loop
         for T2 in Task_Status loop
            for Current in Task_Id loop
               for Kind in Trap_Kind loop
                  for Op in Word range 0 .. 7 loop
                     Reset (S);
                     S.Tasks (0).Status := T0; S.Tasks (1).Status := T1;
                     S.Tasks (2).Status := T2; S.Current := Current;
                     Step (S, Kind, Op, 1, 99, D);
                     Check (D.Outcome /= Resume or else
                            (D.Next = S.Current and then S.Tasks (D.Next).Status = Ready),
                            "enumerated scheduler invariant");
                     Check (D.Outcome /= Idle or else S.Timer_Armed,
                            "enumerated idle invariant");
                  end loop;
               end loop;
            end loop;
         end loop;
      end loop;
   end loop;
   Put_Line ("MochiOS: core compartilhado host ok (12000 combinacoes tipadas)");
end Core_Host;
