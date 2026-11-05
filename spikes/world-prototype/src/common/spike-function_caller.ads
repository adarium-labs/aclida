--  Spike.Function_Caller: the function caller the gate must test. Shipped
--  Evaluate_All is a function over the same path (prerequisites.adb:381),
--  so this is its stand-in: a SPARK function that needs the predicate result.
with Spike.Context;
with Spike.Predicate_Handle;

package Spike.Function_Caller
  with SPARK_Mode
is

   function Passed_Fn
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context) return Boolean
   with Pre => not Spike.Predicate_Handle.Is_Null (Item);

end Spike.Function_Caller;
