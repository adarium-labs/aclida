package body K2.Handlers
  with SPARK_Mode
is

   procedure Invoke (Binding : Abstract_Binding; Values : Arena; Context : in out Execution_Context) is
      pragma Unreferenced (Binding, Values, Context);
   begin
      null;
   end Invoke;

end K2.Handlers;
