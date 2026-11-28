package body K2.Run_Driver
  with SPARK_Mode => Off
is

   --  Boundary B-CB-2 (trusted): 15 lines, no decision of its own.
   function Run
     (Root : in out Roots.Root_Command; Tokens : Token_List; Context : in out Execution_Context) return Exit_Code
   is
      use type Roots.Action_Kind;
      Act     : Roots.Run_Action;
      Outcome : Handler_Outcome;
   begin
      Roots.Prepare_Run (Root, Tokens, Act);
      if Act.Kind = Roots.Call_Handler then
         Roots.Invoke_Handler (Root, Act, Context, Outcome);
      end if;
      return Roots.Run_Status (Act, Outcome, Context);
   end Run;

end K2.Run_Driver;
