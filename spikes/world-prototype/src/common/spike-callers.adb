with Spike.Predicate_Handle.Callbacks;
with Spike.Text;

package body Spike.Callers
  with SPARK_Mode
is

   use type Spike.Predicate_Handle.Predicate_Status;

   procedure Check
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   is
      Status            : Spike.Predicate_Handle.Predicate_Status;
      Exception_Name    : Spike.Text.Text_Type := Spike.Text.Blank;
      Exception_Message : Spike.Text.Text_Type := Spike.Text.Blank;
   begin
      Spike.Predicate_Handle.Callbacks.Evaluate
        (Item, Context, Status, Exception_Name, Exception_Message);
      Passed := Status = Spike.Predicate_Handle.Holds;
   end Check;

   procedure Check_Pair_Explicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   is
      First, Second : Boolean;
   begin
      Check (Item, Context, First);
      Check (Item, Context, Second);
      Passed := First and then Second;
   end Check_Pair_Explicit;

   procedure Top_Explicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   is
   begin
      Check_Pair_Explicit (Item, Context, Passed);
   end Top_Explicit;

   procedure Check_Pair_Implicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   is
      First, Second : Boolean;
   begin
      Check (Item, Context, First);
      Check (Item, Context, Second);
      Passed := First and then Second;
   end Check_Pair_Implicit;

   procedure Top_Implicit
     (Item    : Spike.Predicate_Handle.Handle;
      Context : Spike.Context.Execution_Context;
      Passed  : out Boolean)
   is
   begin
      Check_Pair_Implicit (Item, Context, Passed);
   end Top_Implicit;

end Spike.Callers;
