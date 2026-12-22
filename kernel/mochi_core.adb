package body Mochi_Core with SPARK_Mode is
   type Mask_Table is array (Task_Id) of Mask;
   Bits : constant Mask_Table := (0 => 1, 1 => 2, 2 => 4);
   -- Static policy: tasks 1 and 2 can initiate IPC only to supervisor 0.
   Allowed_Send : constant Mask_Table := (0 => 0, 1 => 1, 2 => 1);

   procedure A0 (D : in out Decision; T : Task_Id; Value : Word) is
   begin
      D.Updates (T).Write_A0 := True;
      D.Updates (T).A0 := Value;
   end A0;

   procedure A4 (D : in out Decision; T : Task_Id; Value : Word) is
   begin
      D.Updates (T).Write_A4 := True;
      D.Updates (T).A4 := Value;
   end A4;

   procedure Deliver_Event (S : in out State; D : in out Decision) is
   begin
      if S.Tasks (0).Status /= Receiving then
         return;
      end if;
      for T in Task_Id loop
         if (S.Pending_Fault and Bits (T)) /= 0 then
            S.Pending_Fault := S.Pending_Fault and not Bits (T);
            S.Tasks (0).Status := Ready;
            A0 (D, 0, Status_Event);
            D.Updates (0).Write_A1 := True; D.Updates (0).A1 := Word (T);
            D.Updates (0).Write_A2 := True; D.Updates (0).A2 := Event_Fault;
            D.Updates (0).Write_A3 := True;
            D.Updates (0).A3 := S.Tasks (T).Fault_Cause;
            A4 (D, 0, S.Tasks (T).Fault_Tval);
            return;
         elsif (S.Pending_Exit and Bits (T)) /= 0 then
            S.Pending_Exit := S.Pending_Exit and not Bits (T);
            S.Tasks (0).Status := Ready;
            A0 (D, 0, Status_Event);
            D.Updates (0).Write_A1 := True; D.Updates (0).A1 := Word (T);
            D.Updates (0).Write_A2 := True; D.Updates (0).A2 := Event_Exit;
            D.Updates (0).Write_A3 := True; D.Updates (0).A3 := S.Tasks (T).Exit_Code;
            A4 (D, 0, 0);
            return;
         end if;
      end loop;
   end Deliver_Event;

   procedure Kill (S : in out State; D : in out Decision;
                   T : Task_Id; Faulted : Boolean; Code : Word) is
   begin
      S.Tasks (T).Status := Dead;
      S.Tasks (T).Exit_Code := Code;
      if S.Timer_Armed and then S.Timer_Owner = T then
         S.Timer_Armed := False;
         D.Timer := Cancel_Timer;
      end if;
      for I in Task_Id loop
         if S.Tasks (I).Status = Reply_Wait and then S.Tasks (I).Peer = T then
            S.Tasks (I).Status := Ready;
            A0 (D, I, Status_Dead);
         end if;
      end loop;
      if T = 0 then
         D.Outcome := Stop_Failure;
      else
         if Faulted then
            S.Pending_Fault := S.Pending_Fault or Bits (T);
         else
            S.Pending_Exit := S.Pending_Exit or Bits (T);
         end if;
         Deliver_Event (S, D);
      end if;
   end Kill;

   procedure Reset (S : out State) is
   begin
      S := (Tasks => (others => (Status => Ready, Peer => 0, Exit_Code => 0,
                                 Fault_Cause => 0, Fault_Tval => 0)),
            Current => 0, Pending_Fault => 0, Pending_Exit => 0,
            Timer_Armed => False, Timer_Owner => 0);
   end Reset;

   procedure Step (S : in out State; Kind : Trap_Kind;
                   Operation, Arg1, Arg2 : Word; D : out Decision) is
      Target : Task_Id := 0;
   begin
      D := (Outcome => Resume, Next => S.Current,
            Timer => No_Timer_Action, Timer_Delta => 0,
            Updates => (others => (Write_A0 => False, Write_A1 => False,
                                    Write_A2 => False, Write_A3 => False,
                                    Write_A4 => False,
                                    A0 => 0, A1 => 0, A2 => 0, A3 => 0, A4 => 0)));
      case Kind is
         when System_Call =>
            case Operation is
               when 1 => -- receive one call or pending terminal event
                  S.Tasks (S.Current).Status := Receiving;
                  if S.Current = 0 then
                     Deliver_Event (S, D);
                  end if;
               when 2 => -- synchronous call: a1=target, a2=payload
                  if Arg1 > Word (Task_Id'Last) then
                     A0 (D, S.Current, Status_Bad);
                  else
                     Target := Task_Id (Arg1);
                     if (Allowed_Send (S.Current) and Bits (Target)) = 0 then
                        A0 (D, S.Current, Status_Denied);
                     elsif S.Tasks (Target).Status = Dead then
                        A0 (D, S.Current, Status_Dead);
                     elsif S.Tasks (Target).Status /= Receiving then
                        A0 (D, S.Current, Status_Busy);
                     else
                        S.Tasks (S.Current).Status := Reply_Wait;
                        S.Tasks (S.Current).Peer := Target;
                        S.Tasks (Target).Status := Ready;
                        A0 (D, Target, Status_Ok);
                        D.Updates (Target).Write_A1 := True;
                        D.Updates (Target).A1 := Word (S.Current);
                        D.Updates (Target).Write_A2 := True;
                        D.Updates (Target).A2 := Arg2;
                     end if;
                  end if;
               when 3 => -- reply: a1=client, a2=payload
                  if Arg1 > Word (Task_Id'Last) then
                     A0 (D, S.Current, Status_Bad);
                  else
                     Target := Task_Id (Arg1);
                     if S.Tasks (Target).Status /= Reply_Wait or else
                       S.Tasks (Target).Peer /= S.Current
                     then
                        A0 (D, S.Current, Status_Bad);
                     else
                        S.Tasks (Target).Status := Ready;
                        A0 (D, Target, Status_Ok);
                        D.Updates (Target).Write_A1 := True;
                        D.Updates (Target).A1 := Arg2;
                        A0 (D, S.Current, Status_Ok);
                     end if;
                  end if;
               when 4 => -- exit with status a1
                  Kill (S, D, S.Current, False, Arg1);
               when 5 => -- one bounded one-shot timer shared by all tasks
                  if Arg1 = 0 or else Arg1 > Max_Delay then
                     A0 (D, S.Current, Status_Bad);
                  elsif S.Timer_Armed then
                     A0 (D, S.Current, Status_Busy);
                  else
                     S.Tasks (S.Current).Status := Sleeping;
                     S.Timer_Armed := True;
                     S.Timer_Owner := S.Current;
                     D.Timer := Arm_Timer;
                     D.Timer_Delta := Arg1;
                  end if;
               when 6 => -- yield within strict fixed-priority policy
                  A0 (D, S.Current, Status_Ok);
               when 7 => -- QEMU demo control, reserved to supervisor task 0
                  if S.Current /= 0 then
                     A0 (D, S.Current, Status_Denied);
                  elsif Arg1 = 0 then
                     D.Outcome := Stop_Success;
                  else
                     D.Outcome := Stop_Failure;
                  end if;
               when others =>
                  A0 (D, S.Current, Status_Bad);
            end case;
         when Timer_Interrupt =>
            if S.Timer_Armed and then S.Tasks (S.Timer_Owner).Status = Sleeping then
               S.Timer_Armed := False;
               S.Tasks (S.Timer_Owner).Status := Ready;
               A0 (D, S.Timer_Owner, Status_Ok);
            else
               D.Outcome := Stop_Failure;
            end if;
         when User_Fault =>
            -- Arg1/Arg2 carry mcause/mtval from the platform for this kind.
            S.Tasks (S.Current).Fault_Cause := Arg1;
            S.Tasks (S.Current).Fault_Tval := Arg2;
            Kill (S, D, S.Current, True, 0);
         when Unexpected_Interrupt =>
            D.Outcome := Stop_Failure;
      end case;
      if D.Outcome /= Resume then
         return;
      end if;
      for T in Task_Id loop
         if S.Tasks (T).Status = Ready then
            S.Current := T;
            D.Next := T;
            return;
         end if;
      end loop;
      if S.Timer_Armed then
         D.Outcome := Idle;
      else
         D.Outcome := Stop_Failure;
      end if;
   end Step;
end Mochi_Core;
