with String_Types; use String_Types;
with Ki051.Conditions;

package body Ki051.Scenario
  with SPARK_Mode
is

   procedure Run (Verbose_Set, Force_Set, Output_Set, Rules_Ok : out Boolean) is
      App   : Roots.Root_Command;
      Other : Roots.Root_Command;

      Main, Remote, Other_Main : Roots.Command_Handle;
      Verbose, Force           : Roots.Flag_Handle;
      Output                   : Roots.Value_Handle;

      Left, Right, Negated, Rule : Conditions.Condition_Ptr;

      --  A moved-from pointer is null after the call and never read again;
      --  the final Destroy is what the leak check at the end of scope needs.
      pragma Warnings (GNATprove, Off, "is set by", Reason => "moved-from pointer, null after the move");
      pragma Warnings (GNATprove, Off, "statement has no effect", Reason => "Destroy before the end of scope");
   begin
      --  Declaration: the root issues every handle.
      Roots.Initialize (App, To_String_Type ("app"), Main);
      Roots.Add_Subcommand (App, Main, To_String_Type ("remote"), Remote);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Roots.Add_Flag (App, Remote, To_String_Type ("force"), Force);
      Roots.Add_Value (App, Remote, To_String_Type ("output"), Output);

      --  A rule "verbose and not force", built from handles; the tree moves
      --  into the root.
      Left := Roots.Present (App, Verbose);
      Right := Roots.Present (App, Force);
      Conditions.Make_Not (Right, Negated);
      Conditions.Make_And (Left, Negated, Rule);
      Roots.Add_Rule (App, Rule);

      --  What the parser records during Run.
      Roots.Record_Flag (App, Verbose);
      Roots.Record_Value (App, Output, To_String_Type ("out.txt"));

      --  What a handler reads through its captured handles.
      Verbose_Set := Roots.Get_Flag (App, Verbose);
      Force_Set := Roots.Get_Flag (App, Force);
      Output_Set := Roots.Has_Value (App, Output);
      Rules_Ok := Roots.Rules_Hold (App);
      pragma Assert (Verbose_Set and then not Force_Set and then Output_Set);

      --  A second root: the first root's handles are not its handles.
      Roots.Initialize (Other, To_String_Type ("other"), Other_Main);
      pragma Assert (Roots.Owns (App, Verbose));
      pragma Assert (not Roots.Owns (Other, Verbose));
      pragma Assert (not Roots.Owns (Other, Output));
      pragma Assert (not Roots.Owns (App, Other_Main));

      --  After Destroy no handle of the root is usable any more.
      Roots.Destroy (App);
      pragma Assert (not Roots.Owns (App, Verbose));
      pragma Assert (not Roots.Owns (App, Main));
      Roots.Destroy (Other);
   end Run;

end Ki051.Scenario;
