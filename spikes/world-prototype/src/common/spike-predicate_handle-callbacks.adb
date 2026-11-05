package body Spike.Predicate_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Predicate : Predicate_Function) return Spike.Predicate_Handle.Handle is
   begin
      return Spike.Predicate_Handle.Handle (Predicate);
   end To_Handle;

   procedure Evaluate
     (Item              : Spike.Predicate_Handle.Handle;
      Context           : Spike.Context.Execution_Context;
      Status            : out Predicate_Status;
      Exception_Name    : out Spike.Text.Text_Type;
      Exception_Message : out Spike.Text.Text_Type) is
   begin
      Exception_Name := Spike.Text.Blank;
      Exception_Message := Spike.Text.Blank;

      if Item.all (Context) then
         Status := Spike.Predicate_Handle.Holds;
      else
         Status := Spike.Predicate_Handle.Not_Holds;
      end if;
   end Evaluate;

end Spike.Predicate_Handle.Callbacks;
