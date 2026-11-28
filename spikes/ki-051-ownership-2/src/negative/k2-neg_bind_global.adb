with K2.Neg_Handler;

package body K2.Neg_Bind_Global
  with SPARK_Mode
is

   procedure Bind_It (Root : in out Roots.Root_Command; Cmd : Roots.Command_Handle; Env : Serve_Env) is
   begin
      Serve_Bindings.Bind (Root, Cmd, Env, K2.Neg_Handler.Reads_Library_Variable'Access);  --  expected: error
   end Bind_It;

end K2.Neg_Bind_Global;
