package body K2.Neg_Handler
  with SPARK_Mode
is

   procedure Reads_Library_Variable (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context) is
      pragma Unreferenced (Env);
   begin
      Context.Seen := Get_Flag (Values, Saved);                     --  expected: precondition might fail
   end Reads_Library_Variable;

   procedure Reads_Uncovered (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context) is
   begin
      Context.Seen := Get_Flag (Values, Env.Verbose);
      if Ports.Has_Value (Values, Env.Port) then                    --  expected: precondition might fail
         Context.Reported := Number (Ports.Get_Value (Values, Env.Port));
      end if;
   end Reads_Uncovered;

end K2.Neg_Handler;
