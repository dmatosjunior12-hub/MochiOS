with Mochi;
-- Platform simulation for the host adapter test: records every arch_* call
-- made by the Mochi adapter and exposes the simulated register files.
package Arch_Sim with SPARK_Mode => Off is
   Sim_Finished : exception;
   procedure Reset_Sim;
   procedure Set_Reg (Task_Id, Reg, Value : Mochi.Word);
   function Reg (Task_Id, Reg : Mochi.Word) return Mochi.Word;
   function Log_Count return Natural;
   function Log_Value (Index : Positive) return Mochi.Word;
   function Arm_Count return Natural;
   function Ack_Count return Natural;
   function Wait_Count return Natural;
   function Hw_Timer_Armed return Boolean;
   function Finish_Count return Natural;
   function Finish_Code return Mochi.Word;
end Arch_Sim;
