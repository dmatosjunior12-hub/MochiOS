pragma Warnings (Off, "*No_Exception_Propagation*");
pragma Warnings (Off, "*may call Last_Chance_Handler*");
pragma Restrictions (No_Elaboration_Code);
package Mochi_Core with SPARK_Mode is
   -- v0.4 experimental profile: three static tasks, one hart, RV32 payload.
   type Word is mod 2 ** 32 with Size => 32;
   type Mask is mod 2 ** 8 with Size => 8;
   subtype Task_Id is Natural range 0 .. 2;
   type Task_Status is (Ready, Receiving, Reply_Wait, Sleeping, Dead);
   type Task_Record is record
      Status : Task_Status := Ready;
      Peer : Task_Id := 0;
      Exit_Code : Word := 0;
      -- Fault diagnostics captured at kill time and delivered with the event.
      Fault_Cause : Word := 0;
      Fault_Tval : Word := 0;
   end record;
   type Task_Table is array (Task_Id) of Task_Record;
   type State is record
      Tasks : Task_Table;
      Current : Task_Id := 0;
      Pending_Fault : Mask := 0;
      Pending_Exit : Mask := 0;
      Timer_Armed : Boolean := False;
      Timer_Owner : Task_Id := 0;
   end record;
   type Trap_Kind is (System_Call, Timer_Interrupt, User_Fault, Unexpected_Interrupt);
   type Disposition is (Resume, Idle, Stop_Success, Stop_Failure);
   type Timer_Action is (No_Timer_Action, Arm_Timer, Cancel_Timer);
   type Reg_Update is record
      Write_A0, Write_A1, Write_A2, Write_A3, Write_A4 : Boolean := False;
      A0, A1, A2, A3, A4 : Word := 0;
   end record;
   type Update_Table is array (Task_Id) of Reg_Update;
   type Decision is record
      Outcome : Disposition := Resume;
      Next : Task_Id := 0;
      Timer : Timer_Action := No_Timer_Action;
      Timer_Delta : Word := 0;
      Updates : Update_Table;
   end record;

   Status_Ok     : constant Word := 0;
   Status_Busy   : constant Word := 1;
   Status_Bad    : constant Word := 2;
   Status_Denied : constant Word := 3;
   Status_Dead   : constant Word := 4;
   Status_Event  : constant Word := 16#100#;
   Event_Fault   : constant Word := 1;
   Event_Exit    : constant Word := 2;
   Max_Delay     : constant Word := 10_000_000;

   procedure Reset (S : out State)
     with Global => null, Depends => (S => null),
          Post => S.Current = 0 and then not S.Timer_Armed
            and then S.Pending_Fault = 0 and then S.Pending_Exit = 0;
   procedure Step (S : in out State; Kind : Trap_Kind;
                   Operation, Arg1, Arg2 : Word; D : out Decision)
     with Global => null,
          Depends => (S => (S, Kind, Operation, Arg1, Arg2),
                      D => (S, Kind, Operation, Arg1, Arg2)),
          Post => (if D.Outcome = Resume then
                     D.Next = S.Current and then S.Tasks (D.Next).Status = Ready);
end Mochi_Core;
