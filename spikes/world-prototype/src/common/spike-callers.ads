--  Spike.Callers: SPARK callers of Predicate_Handle.Callbacks.Evaluate.
--  Mirrors the shipped path: Check (procedure, calls Evaluate) and the
--  caller chain above it. Top_Explicit and Top_Implicit differ only in
--  whether the middle and top levels declare their Global.
with Spike.Context;
with Spike.Predicate_Handle;
with Spike.User_Code;

package Spike.Callers
  with SPARK_Mode
is

   --  Level 1: the procedure that calls Evaluate (shipped: Prerequisites.Check).
   procedure Check
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item), Global => (In_Out => Spike.User_Code.World);

   --  Level 2 and 3, explicit Global at every level.
   procedure Check_Pair_Explicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item), Global => (In_Out => Spike.User_Code.World);

   procedure Top_Explicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item), Global => (In_Out => Spike.User_Code.World);

   --  Level 2 and 3, no Global: the effect is inferred from the callee.
   procedure Check_Pair_Implicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item);

   procedure Top_Implicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   with Pre => not Spike.Predicate_Handle.Is_Null (Item);

end Spike.Callers;
