pragma Warnings (Off, "*No_Exception_Propagation*");
pragma Warnings (Off, "*may call Last_Chance_Handler*");
pragma Restrictions (No_Elaboration_Code, No_Exceptions);
package Mochi with SPARK_Mode is
   type Word is mod 2 ** 32 with Size => 32;

   procedure Init
     with Export, Convention => C, External_Name => "mochi_init";
   function Trap (Cause, Value : Word) return Word
     with Export, Convention => C, External_Name => "mochi_trap";
end Mochi;
