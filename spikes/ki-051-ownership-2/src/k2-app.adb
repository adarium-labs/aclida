package body K2.App
  with SPARK_Mode
is

   procedure Serve (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context) is
   begin
      Context.Seen := Get_Flag (Values, Env.Verbose);
      Context.Reported :=
        (if Ports.Has_Value (Values, Env.Port) then Number (Ports.Get_Value (Values, Env.Port)) else 0);
      Context.Status :=
        (if Levels.Has_Value (Values, Env.Level) then Handlers.Exit_Code (Levels.Get_Value (Values, Env.Level)) else 0);
   end Serve;

end K2.App;
