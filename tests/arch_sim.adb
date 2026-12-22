package body Arch_Sim with SPARK_Mode => Off is
   subtype Word is Mochi.Word;
   use type Mochi.Word;
   type Reg_Table is array (0 .. 2, 0 .. 31) of Word;
   type Log_Table is array (1 .. 64) of Word;

   Regs     : Reg_Table := (others => (others => 0));
   Logs     : Log_Table := (others => 0);
   Log_N    : Natural := 0;
   Arms     : Natural := 0;
   Acks     : Natural := 0;
   Waits    : Natural := 0;
   Hw_Armed : Boolean := False;
   Finishes : Natural := 0;
   Fin_Code : Word := 0;

   procedure Reset_Sim is
   begin
      Regs := (others => (others => 0));
      Logs := (others => 0);
      Log_N := 0;
      Arms := 0;
      Acks := 0;
      Waits := 0;
      Hw_Armed := False;
      Finishes := 0;
      Fin_Code := 0;
   end Reset_Sim;

   procedure Set_Reg (Task_Id, Reg, Value : Word) is
   begin
      if Task_Id > 2 or else Reg > 31 then
         raise Program_Error with "set_reg: index out of range";
      end if;
      Regs (Natural (Task_Id), Natural (Reg)) := Value;
   end Set_Reg;

   function Reg (Task_Id, Reg : Word) return Word is
   begin
      if Task_Id > 2 or else Reg > 31 then
         raise Program_Error with "reg: index out of range";
      end if;
      return Regs (Natural (Task_Id), Natural (Reg));
   end Reg;

   function Log_Count return Natural is (Log_N);

   function Log_Value (Index : Positive) return Word is
   begin
      if Index > Log_N then
         raise Program_Error with "log_value: index out of range";
      end if;
      return Logs (Index);
   end Log_Value;

   function Arm_Count return Natural is (Arms);
   function Ack_Count return Natural is (Acks);
   function Wait_Count return Natural is (Waits);
   function Hw_Timer_Armed return Boolean is (Hw_Armed);
   function Finish_Count return Natural is (Finishes);
   function Finish_Code return Word is (Fin_Code);

   -- The symbols below are the platform imports declared in Mochi.

   function Arg (Task_Id, Reg : Word) return Word
     with Export, Convention => C, External_Name => "arch_arg";
   function Arg (Task_Id, Reg : Word) return Word is
   begin
      return Arch_Sim.Reg (Task_Id, Reg);
   end Arg;

   procedure Set_Arg (Task_Id, Reg, Value : Word)
     with Export, Convention => C, External_Name => "arch_set_arg";
   procedure Set_Arg (Task_Id, Reg, Value : Word) is
   begin
      Set_Reg (Task_Id, Reg, Value);
   end Set_Arg;

   procedure Log (Event : Word)
     with Export, Convention => C, External_Name => "arch_log";
   procedure Log (Event : Word) is
   begin
      if Event >= 9 then
         raise Program_Error with "arch_log: event out of range";
      end if;
      if Log_N = Log_Table'Last then
         raise Program_Error with "arch_log: log buffer full";
      end if;
      Log_N := Log_N + 1;
      Logs (Log_N) := Event;
   end Log;

   procedure Finish (Success : Word)
     with Export, Convention => C, External_Name => "arch_finish";
   procedure Finish (Success : Word) is
   begin
      Finishes := Finishes + 1;
      Fin_Code := Success;
      raise Sim_Finished;
   end Finish;

   procedure Arm_Timer (Ticks : Word)
     with Export, Convention => C, External_Name => "arch_arm_timer";
   procedure Arm_Timer (Ticks : Word) is
      pragma Unreferenced (Ticks);
   begin
      Arms := Arms + 1;
      Hw_Armed := True;
   end Arm_Timer;

   procedure Ack_Timer
     with Export, Convention => C, External_Name => "arch_ack_timer";
   procedure Ack_Timer is
   begin
      Acks := Acks + 1;
      Hw_Armed := False;
   end Ack_Timer;

   procedure Wait_Timer
     with Export, Convention => C, External_Name => "arch_wait_timer";
   procedure Wait_Timer is
   begin
      Waits := Waits + 1;
      -- A WFI without an armed compare would hang the real machine.
      if not Hw_Armed then
         raise Program_Error with "arch_wait_timer: no timer armed";
      end if;
   end Wait_Timer;
end Arch_Sim;
