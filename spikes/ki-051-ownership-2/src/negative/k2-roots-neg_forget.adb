package body K2.Roots.Neg_Forget
  with SPARK_Mode
is

   procedure Bad_Destroy (Root : in out Root_Command) is
   begin
      Arenas.Clear (Root.Arena);
      Root.Command_Count := 0;                                      --  bindings never freed
   end Bad_Destroy;                                                 --  expected: postcondition might fail

end K2.Roots.Neg_Forget;
