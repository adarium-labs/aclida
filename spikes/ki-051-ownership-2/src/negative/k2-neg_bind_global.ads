--  Negative probe, oracle d (ADR-0042): binding a handler that reads a
--  library-level variable. Expected: GNATprove rejects 'Access of a
--  subprogram with a global input for Handler_Access (error).
with K2.App; use K2.App;
with K2.Roots;

package K2.Neg_Bind_Global
  with SPARK_Mode
is

   procedure Bind_It (Root : in out Roots.Root_Command; Cmd : Roots.Command_Handle; Env : Serve_Env)
   with
     Global => null,
     Pre    =>
       Roots.Owns (Root, Cmd)
       and then Roots.Bindings_Valid (Root)
       and then Serve_Valid (Roots.Values_View (Root), Env);

end K2.Neg_Bind_Global;
