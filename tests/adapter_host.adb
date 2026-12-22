with Ada.Text_IO; use Ada.Text_IO;
with Mochi;
with Arch_Sim;
-- Integration test for the Mochi adapter against the simulated platform
-- (Arch_Sim): covers IPC, fault and timer logging, register plumbing,
-- the idle poll loop and all three finish paths without QEMU.
procedure Adapter_Host is
   subtype Word is Mochi.Word;
   use type Mochi.Word;

   procedure Check (Condition : Boolean; Text : String) is
   begin
      if not Condition then
         raise Program_Error with Text;
      end if;
   end Check;

   procedure Set3 (T, A0, A1, A2 : Word) is
   begin
      Arch_Sim.Set_Reg (T, 10, A0);
      Arch_Sim.Set_Reg (T, 11, A1);
      Arch_Sim.Set_Reg (T, 12, A2);
   end Set3;

   function Next (Cause : Word; Value : Word := 0) return Word is
   begin
      return Mochi.Trap (Cause, Value);
   exception
      when Arch_Sim.Sim_Finished =>
         raise Program_Error with "finish inesperado";
   end Next;

   procedure Expect_Next (Cause, Expected : Word; Text : String;
                          Value : Word := 0) is
   begin
      Check (Next (Cause, Value) = Expected, Text);
   end Expect_Next;

   procedure Expect_End (Cause, Code : Word; Text : String) is
   begin
      declare
         R : constant Word := Mochi.Trap (Cause, 0);
         pragma Unreferenced (R);
      begin
         null;
      end;
      raise Program_Error with Text & ": nao finalizou";
   exception
      when Arch_Sim.Sim_Finished =>
         Check (Arch_Sim.Finish_Code = Code, Text & ": codigo de finish");
         Check (Arch_Sim.Finish_Count = 1, Text & ": contagem de finish");
   end Expect_End;

   procedure Check_Reg (T, R, V : Word; Text : String) is
   begin
      Check (Arch_Sim.Reg (T, R) = V, Text);
   end Check_Reg;

   procedure Check_Log (Index : Positive; Value : Word; Text : String) is
   begin
      Check (Index <= Arch_Sim.Log_Count, Text & ": quantidade de logs");
      Check (Arch_Sim.Log_Value (Index) = Value, Text & ": valor do log");
   end Check_Log;
begin
   -- Scenario A: the main IPC flow, mirroring the QEMU demo (7 events).
   Arch_Sim.Reset_Sim;
   Mochi.Init;
   Check_Log (1, 0, "init");
   Check (not Arch_Sim.Hw_Timer_Armed, "init ack");

   Set3 (0, 1, 0, 0);
   Expect_Next (8, 1, "receive do supervisor");

   Set3 (1, 2, 0, 16#1234#);
   Expect_Next (8, 0, "call do client");
   Check_Reg (0, 11, 1, "request a1");
   Check_Reg (0, 12, 16#1234#, "request a2");
   Check_Reg (0, 10, 0, "request a0");

   Set3 (0, 3, 1, 16#1235#);
   Expect_Next (8, 0, "reply ao client");
   Check_Log (2, 1, "log reply");
   Check_Reg (1, 11, 16#1235#, "reply payload");
   Check_Reg (1, 10, 0, "reply status");
   Check_Reg (0, 10, 0, "reply a0 supervisor");

   Set3 (0, 1, 0, 0);
   Expect_Next (8, 1, "receive apos reply");

   Expect_Next (11, 0, "fault do client", 16#8000_0000#);
   Check_Log (3, 2, "log fault");
   Check_Reg (0, 10, 16#100#, "fault event");
   Check_Reg (0, 11, 1, "fault task");
   Check_Reg (0, 12, 1, "fault kind");
   Check_Reg (0, 13, 11, "fault cause");
   Check_Reg (0, 14, 16#8000_0000#, "fault tval");

   Set3 (0, 5, 100_000, 0);
   Expect_Next (8, 2, "sleep do supervisor");
   Check (Arch_Sim.Arm_Count = 1, "arm timer chamado");
   Check (Arch_Sim.Hw_Timer_Armed, "hardware armado");

   Expect_Next (16#8000_0007#, 0, "timer irq");
   Check_Log (4, 3, "log timer");
   Check (not Arch_Sim.Hw_Timer_Armed, "ack no irq");
   Check_Reg (0, 10, 0, "wake status");

   Set3 (0, 1, 0, 0);
   Expect_Next (8, 2, "receive do worker");

   Set3 (2, 2, 0, 16#CAFE#);
   Expect_Next (8, 0, "call do worker");
   Check_Log (5, 4, "log worker call");
   Check_Reg (0, 11, 2, "worker request a1");
   Check_Reg (0, 12, 16#CAFE#, "worker request a2");

   Set3 (0, 3, 2, 16#D00D#);
   Expect_Next (8, 0, "reply ao worker");
   Check_Reg (2, 11, 16#D00D#, "worker reply payload");
   Check_Reg (2, 10, 0, "worker reply status");

   Set3 (0, 1, 0, 0);
   Expect_Next (8, 2, "receive do exit");

   Set3 (2, 4, 0, 0);
   Expect_Next (8, 0, "exit do worker");
   Check_Log (6, 5, "log exit");
   Check_Reg (0, 10, 16#100#, "exit event");
   Check_Reg (0, 11, 2, "exit task");
   Check_Reg (0, 12, 2, "exit kind");
   Check_Reg (0, 13, 0, "exit code");

   Set3 (0, 7, 0, 0);
   Expect_End (8, 1, "shutdown sucesso");
   Check_Log (7, 6, "log shutdown");
   Check (Arch_Sim.Ack_Count >= 2, "acks acumulados");

   -- Scenario B: both worker tasks exit while the supervisor sleeps, so
   -- the adapter must poll WFI until the timer wakes it (Idle path).
   Arch_Sim.Reset_Sim;
   Mochi.Init;

   Set3 (0, 5, 500, 0);
   Expect_Next (8, 1, "sleep do supervisor (idle)");
   Check (Arch_Sim.Hw_Timer_Armed, "hardware armado (idle)");

   Set3 (1, 5, 700, 0);
   Expect_Next (8, 1, "segundo sleep e busy");
   Check_Reg (1, 10, 1, "busy no peer");

   Set3 (1, 4, 0, 0);
   Expect_Next (8, 2, "exit do client");

   Set3 (2, 4, 0, 0);
   Expect_Next (8, 0, "idle acordado pelo timer");
   Check_Log (2, 5, "log exit do worker");
   Check_Log (3, 8, "log idle");
   Check (Arch_Sim.Wait_Count = 1, "um WFI");
   Check (not Arch_Sim.Hw_Timer_Armed, "ack apos WFI");
   Check_Reg (0, 10, 0, "wake status (idle)");

   Set3 (0, 7, 0, 0);
   Expect_End (8, 1, "shutdown apos idle");
   Check_Log (4, 6, "log shutdown apos idle");

   -- Scenario C: finish failure paths.
   Arch_Sim.Reset_Sim;
   Mochi.Init;
   Set3 (0, 7, 1, 0);
   Expect_End (8, 0, "shutdown com falha");
   Check_Log (2, 7, "log stop failure");

   Arch_Sim.Reset_Sim;
   Mochi.Init;
   Expect_End (16#8000_0007#, 0, "timer spurio");
   Check_Log (2, 7, "log timer spurio");
   Check (Arch_Sim.Ack_Count = 2, "ack do timer spurio");

   Arch_Sim.Reset_Sim;
   Mochi.Init;
   Expect_End (16#8000_0010#, 0, "interrupto inesperada");
   Check_Log (2, 7, "log interrupto inesperada");

   Put_Line ("MochiOS: adaptador host ok (3 cenarios, 7 eventos no fluxo principal)");
end Adapter_Host;
