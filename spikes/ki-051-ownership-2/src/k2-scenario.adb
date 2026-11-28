with String_Types; use String_Types;
with K2.App; use K2.App;
with K2.Arenas; use K2.Arenas;
with K2.Roots;

package body K2.Scenario
  with SPARK_Mode
is

   procedure Run (R : out Results) is
      App             : Roots.Root_Command;
      Main, Serve_Cmd : Roots.Command_Handle;
      Verbose, Extra  : Flag_Handle;
      Port            : Ports.Option_Handle;
      Level           : Levels.Option_Handle;
      Context         : Handlers.Execution_Context;
      Status          : Handlers.Exit_Code;
      First_Id        : constant Root_Identity := Last_Issued + 1
      with Ghost;

      pragma Warnings (GNATprove, Off, "unused assignment", Reason => "handles kept to state the oracles");
      pragma Warnings (GNATprove, Off, "statement has no effect", Reason => "Destroy before the end of scope");
      pragma Warnings (GNATprove, Off, "is set by", Reason => "handles and contexts kept to state the oracles");
   begin
      R := (others => <>);

      --  a, b, c: declaration through the root. Verbose is slot 1 of the arena.
      Roots.Initialize (App, To_String_Type ("app"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Roots.Add_Subcommand (App, Main, To_String_Type ("serve"), Serve_Cmd);
      Ports.Add_Option (App, Serve_Cmd, To_String_Type ("port"), Port);
      Levels.Add_Option (App, Serve_Cmd, To_String_Type ("level"), Level);
      pragma Assert (Index_Of (Verbose.Ref) = 1 and then Identity_Of (Verbose.Ref) = First_Id);

      --  b: the arena grows past its first allocation (INITIAL_SLOTS = 4);
      --  c: the handles of both typed instances stay valid.
      for K in 1 .. 6 loop
         Roots.Add_Flag (App, Main, To_String_Type ("extra"), Extra);
         pragma Loop_Invariant (Roots.Owns (App, Main) and then Roots.Owns (App, Serve_Cmd));
         pragma Loop_Invariant (Roots.Values_View (App).Count = 3 + K);
         pragma Loop_Invariant (Serve_Valid (Roots.Values_View (App), (Verbose, Port, Level)));
         pragma Loop_Invariant (Roots.Bindings_Valid (App));
         pragma Loop_Invariant (Roots.Identity (App) = First_Id and then Last_Issued = First_Id);
      end loop;
      R.Capacity := Roots.Capacity (App);

      --  d: the handler and its captured handles, bound by value.
      Serve_Bindings.Bind (App, Serve_Cmd, (Verbose => Verbose, Port => Port, Level => Level), Serve'Access);

      --  e: Run, a function with side effects.
      Status :=
        Roots.Run
          (App,
           [(To_String_Type ("serve"), 0),
            (To_String_Type ("verbose"), 0),
            (To_String_Type ("port"), 8080),
            (To_String_Type ("level"), 2)],
           Context);
      R.Serve_Status := Status;
      R.Port := Context.Reported;
      R.Verbose := Context.Seen;

      --  A value outside Port_Type is rejected by the parser.
      Status := Roots.Run (App, [(To_String_Type ("serve"), 0), (To_String_Type ("port"), 70_000)], Context);
      R.Bad_Status := Status;

      --  d: a declaration after the binding keeps it valid (Lemma_Extends).
      Roots.Add_Flag (App, Main, To_String_Type ("late"), Extra);
      Status := Roots.Run (App, [(To_String_Type ("serve"), 0), (To_String_Type ("level"), 1)], Context);
      R.After_Add := Status;

      --  a: Destroy, then a new root at the same place. Its first flag is slot 1
      --  again, under a new identity: the old handle is rejected.
      Roots.Destroy (App);
      pragma Assert (not Owns_Flag (Roots.Values_View (App), Verbose));
      Roots.Initialize (App, To_String_Type ("app"), Main);
      Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Extra);
      pragma Assert (Index_Of (Extra.Ref) = Index_Of (Verbose.Ref));
      pragma Assert (Owns_Flag (Roots.Values_View (App), Extra));
      pragma Assert (not Owns_Flag (Roots.Values_View (App), Verbose));
      pragma Assert (not Ports.Owns (Roots.Values_View (App), Port));

      --  a: N more roots, each alive next to App then destroyed. Identities keep
      --  growing; no handle of App or of the first incarnation is theirs.
      for K in 1 .. ROOTS_IN_LOOP loop
         pragma Loop_Invariant (Last_Issued = First_Id + Root_Identity (K));
         pragma Loop_Invariant (Roots.Owns (App, Main) and then Owns_Flag (Roots.Values_View (App), Extra));
         pragma Loop_Invariant (Roots.Identity (App) = First_Id + 1);
         declare
            Tmp      : Roots.Root_Command;
            Tmp_Main : Roots.Command_Handle;
            Tmp_Flag : Flag_Handle;
         begin
            Roots.Initialize (Tmp, To_String_Type ("tmp"), Tmp_Main);
            Roots.Add_Flag (Tmp, Tmp_Main, To_String_Type ("verbose"), Tmp_Flag);
            pragma Assert (Index_Of (Tmp_Flag.Ref) = Index_Of (Verbose.Ref));
            pragma Assert (not Owns_Flag (Roots.Values_View (Tmp), Verbose));
            pragma Assert (not Owns_Flag (Roots.Values_View (Tmp), Extra));
            pragma Assert (not Owns_Flag (Roots.Values_View (App), Tmp_Flag));
            Roots.Destroy (Tmp);
         end;
      end loop;
      pragma Assert (not Owns_Flag (Roots.Values_View (App), Verbose));
      Roots.Destroy (App);
   end Run;

end K2.Scenario;
