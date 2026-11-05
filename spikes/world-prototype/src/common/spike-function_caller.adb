with Spike.Callers;

package body Spike.Function_Caller
  with SPARK_Mode
is

   function Passed_Fn
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context) return Boolean
   is
      Result : Boolean;
   begin
      Spike.Callers.Check (Item, Context, Result);
      return Result;
   end Passed_Fn;

end Spike.Function_Caller;
