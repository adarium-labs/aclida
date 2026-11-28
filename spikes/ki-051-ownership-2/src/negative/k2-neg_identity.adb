with String_Types; use String_Types;
with K2.Arenas; use K2.Arenas;
with K2.Roots;

package body K2.Neg_Identity
  with SPARK_Mode
is

   pragma Warnings (GNATprove, Off, "statement has no effect", Reason => "Destroy before the end of scope");
   pragma Warnings (GNATprove, Off, "unused assignment", Reason => "probe");
   pragma Warnings (GNATprove, Off, "is set by", Reason => "probe");

   procedure No_Knowledge is
      App  : Roots.Root_Command;
      Main : Roots.Command_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("a"), Main);           --  expected: precondition might fail
      Roots.Destroy (App);
   end No_Knowledge;

   procedure Last_Identity is
      App  : Roots.Root_Command;
      Main : Roots.Command_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("a"), Main);           --  proved: the last identity
      Roots.Destroy (App);
      Roots.Initialize (App, To_String_Type ("a"), Main);           --  expected: precondition might fail
      Roots.Destroy (App);
   end Last_Identity;

   procedure Old_Handle_After_Reinit (Seen : out Boolean) is
      App        : Roots.Root_Command;
      Main       : Roots.Command_Handle;
      Old, Fresh : Flag_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("a"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Old);
      Roots.Destroy (App);
      Roots.Initialize (App, To_String_Type ("a"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Fresh);   --  same slot 1
      Seen := Roots.Get_Flag (App, Old);                                --  expected: precondition might fail
      Roots.Destroy (App);
   end Old_Handle_After_Reinit;

   procedure Capacity_Unknown is
      App  : Roots.Root_Command;
      Main : Roots.Command_Handle;
      Flag : Flag_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("a"), Main);
      for K in 1 .. MAX_ARGUMENTS loop
         Roots.Add_Flag (App, Main, To_String_Type ("f"), Flag);
         pragma Loop_Invariant (Roots.Owns (App, Main) and then Roots.Values_View (App).Count = K);
      end loop;
      Roots.Add_Flag (App, Main, To_String_Type ("one too many"), Flag);  --  expected: precondition might fail
      Roots.Destroy (App);
   end Capacity_Unknown;

end K2.Neg_Identity;
