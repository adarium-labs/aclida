with Ada.Unchecked_Deallocation;

package body K2.Roots.Bindings
  with SPARK_Mode
is

   procedure Free_Binding is new Ada.Unchecked_Deallocation (Abstract_Binding'Class, Binding_Ptr);

   --  Part of boundary B-CB-1 (reached only from K2.Roots.Invoke_Handler):
   --  the call into user code. Under -gnata the precondition of
   --  Handler_Access is checked here (Assertion_Error if the environment is
   --  not owned); without assertions it is not evaluated.
   procedure Invoke (B : Binding; Values : Arena; Context : in out Execution_Context)
   with SPARK_Mode => Off
   is
   begin
      B.Handler (Values, B.Env, Context);
   end Invoke;

   procedure Bind (Root : in out Root_Command; Cmd : Command_Handle; Env : Env_Type; Handler : Handler_Access) is
   begin
      Free_Binding (Root.Bindings (Cmd.Index));
      Root.Bindings (Cmd.Index) := new Binding'(Env => Env, Handler => Handler);
   end Bind;

end K2.Roots.Bindings;
