with String_Types; use String_Types;
with Ki051.Conditions;

package body Ki051.Negative
  with SPARK_Mode
is

   procedure Leak_Without_Destroy is
      App     : Roots.Root_Command;
      Main    : Roots.Command_Handle;
      Verbose : Roots.Flag_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("leak"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
   end Leak_Without_Destroy;

   procedure Read_After_Destroy (Seen : out Boolean) is
      App     : Roots.Root_Command;
      Main    : Roots.Command_Handle;
      Verbose : Roots.Flag_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("stale"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Roots.Destroy (App);
      Seen := Roots.Get_Flag (App, Verbose);
   end Read_After_Destroy;

   procedure Read_On_Other_Root (Seen : out Boolean) is
      App, Other              : Roots.Root_Command;
      Main, Other_Main, Extra : Roots.Command_Handle;
      Verbose, Other_Flag     : Roots.Flag_Handle;
   begin
      Roots.Initialize (App, To_String_Type ("app"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Roots.Initialize (Other, To_String_Type ("other"), Other_Main);
      Roots.Add_Flag (Other, Other_Main, To_String_Type ("verbose"), Other_Flag);
      Roots.Add_Subcommand (Other, Other_Main, To_String_Type ("extra"), Extra);
      Seen := Roots.Get_Flag (Other, Verbose);
      Roots.Destroy (App);
      Roots.Destroy (Other);
   end Read_On_Other_Root;

   procedure Leak_Rule is
      App     : Roots.Root_Command;
      Main    : Roots.Command_Handle;
      Verbose : Roots.Flag_Handle;
      Rule    : Conditions.Condition_Ptr;
   begin
      Roots.Initialize (App, To_String_Type ("rule"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Rule := Roots.Present (App, Verbose);
      Roots.Destroy (App);
   end Leak_Rule;

end Ki051.Negative;
