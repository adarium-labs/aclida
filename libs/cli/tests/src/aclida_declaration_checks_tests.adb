-------------------------------------------------------------------------------
--  Aclida_Declaration_Checks_Tests - Declaration checks at registration (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)

with Aclida.UTF_8.Substitution;
with Ada.Assertions;
with Ada.Exceptions;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Shortcuts;
with Aclida.Containers.String_Vectors;
with Aclida.Terminal;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Declaration_Checks_Tests is

   package Ari renames Aclida.CLI.Arity;
   package SC renames Aclida.CLI.Shortcuts;
   package Term renames Aclida.Terminal;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Fixture shared with the registration procedures below
   ---------------------------------------------------------------------------

   App    : Root.Root_Command_Access;
   Sub_Id : Cmd.Command_Id;

   procedure New_Fixture is
   begin
      App := New_App;
      Sub_Id := Add_Sub (App, "sub", Sub_Handler'Access);
   end New_Fixture;

   function New_Option (Long : String; Short : Character := ASCII.NUL; Max : Positive := 1) return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name   => +Long,
          Short_Name  => Character_Type'Val (Character'Pos (Short)),
          Description => +"option",
          Arity_In    => Ari.Exactly (Max)));

   function New_Switch (Long : String; Short : Character := ASCII.NUL) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name => +Long, Short_Name => Character_Type'Val (Character'Pos (Short)), Description => +"flag"));

   --  "o1", "o2", ... (distinct long names)
   function Nth_Name (N : Positive) return String is
      Img : constant String := N'Image;
   begin
      return "o" & Img (Img'First + 1 .. Img'Last);
   end Nth_Name;

   --  Run Register and report whether it failed its precondition.
   generic
      with procedure Register;
   function Fails_Precondition return Boolean;

   function Fails_Precondition return Boolean is
   begin
      Register;
      return False;
   exception
      when Ada.Assertions.Assertion_Error =>
         return True;
   end Fails_Precondition;

   --  The message of the Assertion_Error the registration raises, or "" when it
   --  raises none (the contract text is asserted exactly, not just its failure).
   generic
      with procedure Register;
   function Failure_Message return String;

   function Failure_Message return String is
   begin
      Register;
      return "";
   exception
      when E : Ada.Assertions.Assertion_Error =>
         return Ada.Exceptions.Exception_Message (E);
   end Failure_Message;

   --  Registrations exercised against the precondition
   procedure Sub_Option_X is
   begin
      Root.Add_Option (App, Sub_Id, New_Option ("x"));
   end Sub_Option_X;

   procedure Sub_Option_Short_Y is
   begin
      Root.Add_Option (App, Sub_Id, New_Option ("beta", Short => 'y'));
   end Sub_Option_Short_Y;

   procedure Sub_Option_X_Max_2 is
   begin
      Root.Add_Option (App, Sub_Id, New_Option ("x", Max => 2));
   end Sub_Option_X_Max_2;

   procedure One_More_Option is
   begin
      Root.Add_Option (App, New_Option ("extra"));
   end One_More_Option;

   procedure One_More_Flag is
   begin
      Root.Add_Flag (App, Sub_Id, New_Switch ("extra-flag"));
   end One_More_Flag;

   procedure One_More_Argument is
   begin
      Root.Add_Argument (App, Sub_Id, New_Pos ("extra-pos"));
   end One_More_Argument;

   procedure Sub_Positional_Name is
   begin
      Root.Add_Argument (App, Sub_Id, New_Pos ("name"));
   end Sub_Positional_Name;

   procedure Root_Positional_Name is
   begin
      Root.Add_Argument (App, New_Pos ("name"));
   end Root_Positional_Name;

   procedure Declare_Dash_Only_Option is
      Handle : constant Args.Argument_Access := New_Option ("---");
      pragma Unreferenced (Handle);
   begin
      null;
   end Declare_Dash_Only_Option;

   procedure Declare_Dash_Only_Short_Option is
      Handle : constant Args.Argument_Access := New_Option ("---", Short => 'y');
      pragma Unreferenced (Handle);
   begin
      null;
   end Declare_Dash_Only_Short_Option;

   procedure Declare_Dash_Only_Flag is
      Handle : constant Args.Flag_Access := New_Switch ("---");
      pragma Unreferenced (Handle);
   begin
      null;
   end Declare_Dash_Only_Flag;

   procedure Declare_Double_Dash_Option is
      Handle : constant Args.Argument_Access := New_Option ("--x");
      pragma Unreferenced (Handle);
   begin
      null;
   end Declare_Double_Dash_Option;

   procedure Rename_To_Dashes is
      Handle : constant Args.Argument_Access := New_Option ("mode");
   begin
      Args.Set_Name (Handle.all, +"---");
   end Rename_To_Dashes;

   procedure Rename_To_Name is
      Handle : constant Args.Argument_Access := New_Option ("mode");
   begin
      Args.Set_Name (Handle.all, +"mode2");
   end Rename_To_Name;

   function Rename_To_Dashes_Fails is new Fails_Precondition (Rename_To_Dashes);
   function Rename_To_Name_Fails is new Fails_Precondition (Rename_To_Name);
   function Dash_Only_Option_Fails is new Fails_Precondition (Declare_Dash_Only_Option);
   function Dash_Only_Short_Option_Fails is new Fails_Precondition (Declare_Dash_Only_Short_Option);
   function Dash_Only_Flag_Fails is new Fails_Precondition (Declare_Dash_Only_Flag);
   function Dash_Only_Option_Message is new Failure_Message (Declare_Dash_Only_Option);
   function Dash_Only_Flag_Message is new Failure_Message (Declare_Dash_Only_Flag);
   function Rename_To_Dashes_Message is new Failure_Message (Rename_To_Dashes);

   --  Exact text of the typed Create_Option precondition and of New_Flag's.
   Option_Contract_Message  : constant String :=
     "Create_Option: an option needs a non-dash name (give Long_Name or Short_Name)";
   Flag_Contract_Message    : constant String :=
     "New_Flag: an option needs a non-dash name (give Long_Name or Short_Name)";
   --  GNAT's dynamic-predicate failure text starts with this; the rest names a
   --  source position, which is not stable.
   Predicate_Failure_Prefix : constant String := "Dynamic_Predicate failed";
   function Double_Dash_Option_Fails is new Fails_Precondition (Declare_Double_Dash_Option);
   function Sub_Positional_Name_Fails is new Fails_Precondition (Sub_Positional_Name);
   function Root_Positional_Name_Fails is new Fails_Precondition (Root_Positional_Name);
   function Sub_Option_X_Fails is new Fails_Precondition (Sub_Option_X);
   function Sub_Option_Short_Y_Fails is new Fails_Precondition (Sub_Option_Short_Y);
   function Sub_Option_X_Max_2_Fails is new Fails_Precondition (Sub_Option_X_Max_2);
   function One_More_Option_Fails is new Fails_Precondition (One_More_Option);
   function One_More_Flag_Fails is new Fails_Precondition (One_More_Flag);
   function One_More_Argument_Fails is new Fails_Precondition (One_More_Argument);

   --  A command ID past the registry: the root and Sub_Id are the only commands.
   function Unregistered_Id return Cmd.Command_Id
   is (Cmd.Command_Id (Root.Command_Count (App) + 1));

   procedure Unregistered_Option is
   begin
      Root.Add_Option (App, Unregistered_Id, New_Option ("on-nothing"));
   end Unregistered_Option;

   procedure Unregistered_Flag is
   begin
      Root.Add_Flag (App, Unregistered_Id, New_Switch ("on-nothing"));
   end Unregistered_Flag;

   procedure Unregistered_Argument is
   begin
      Root.Add_Argument (App, Unregistered_Id, New_Pos ("on-nothing"));
   end Unregistered_Argument;

   function Unregistered_Option_Message is new Failure_Message (Unregistered_Option);
   function Unregistered_Flag_Message is new Failure_Message (Unregistered_Flag);
   function Unregistered_Argument_Message is new Failure_Message (Unregistered_Argument);

   --  The refusal names the command and the call that made it.
   function Unregistered_Text (Call : String) return String
   is (Call
       & ": command"
       & Cmd.Command_Id'Image (Unregistered_Id)
       & " is not a command of the root (use the ID Add_Subcommand returned)");

   --  Register MAX_DECLARATIONS options with distinct names on the root.
   procedure Fill_To_Capacity is
   begin
      for I in 1 .. Root.MAX_DECLARATIONS loop
         Root.Add_Option (App, New_Option (Nth_Name (I)));
      end loop;
   end Fill_To_Capacity;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Declaration_Checks_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Declaration_Checks_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Declaration_Checks_Test);
   overriding
   procedure Set_Up (T : in out Declaration_Checks_Test);
   overriding
   procedure Tear_Down (T : in out Declaration_Checks_Test);

   overriding
   function Name (T : Declaration_Checks_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Declaration checks at registration (FUNC-PARSE-028, KI-016)");
   end Name;

   overriding
   procedure Set_Up (T : in out Declaration_Checks_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Declaration_Checks_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  AC1 (amended, KI-024): a second declaration of one spelling on the
   --  same command fails the registration precondition, whatever the
   --  shapes, for long and short names; the same spelling on two commands
   --  is accepted, even with two shapes (classification by level).
   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)
   procedure Test_AC1_Conflicting_Declaration_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.42
      pragma Unreferenced (T);
   begin
      --  Flag on the root, then a value-taking option on the root
      New_Fixture;
      Root.Add_Flag (App, New_Switch ("x"));
      Assert
        (Root.Has_Conflicting_Declaration (App, New_Option ("x")),
         "028-AC1: an option --x conflicts with a flag --x on the same command");

      --  Option on sub, then a flag on sub
      New_Fixture;
      Root.Add_Option (App, Sub_Id, New_Option ("x"));
      Assert
        (Root.Has_Conflicting_Declaration (App, Sub_Id, Args.To_Argument_Access (New_Switch ("x"))),
         "028-AC1: a flag --x conflicts with an option --x on the same command");
      Assert (Sub_Option_X_Fails, "028-AC1: a second --x on sub must fail the precondition");

      --  Short names on one command
      New_Fixture;
      Root.Add_Flag (App, Sub_Id, New_Switch ("alpha", Short => 'y'));
      Assert (Sub_Option_Short_Y_Fails, "028-AC1: flag -y then option -y on sub must fail the precondition");

      --  Two commands, two shapes: accepted
      New_Fixture;
      Root.Add_Flag (App, New_Switch ("x"));
      Assert (not Sub_Option_X_Fails, "028-AC1: flag --x on the root, option --x on sub is accepted");
      New_Fixture;
      Root.Add_Option (App, New_Option ("x"));
      Assert (not Sub_Option_X_Max_2_Fails, "028-AC1: --x (max 1) on the root, --x (max 2) on sub is accepted");
   end Test_AC1_Conflicting_Declaration_Rejected;

   --  AC2: same-named declarations on two commands are accepted.
   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)
   procedure Test_AC2_Same_Shape_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.42
      pragma Unreferenced (T);
   begin
      New_Fixture;
      Root.Add_Option (App, New_Option ("x"));
      Assert
        (not Root.Has_Conflicting_Declaration (App, Sub_Id, New_Option ("x")),
         "028-AC2: an option --x on sub does not conflict with --x on the root");
      Assert (not Sub_Option_X_Fails, "028-AC2: option --x on sub after option --x on the root is accepted");

      New_Fixture;
      Root.Add_Flag (App, New_Switch ("x"));
      Assert
        (not Root.Has_Conflicting_Declaration (App, Sub_Id, Args.To_Argument_Access (New_Switch ("x"))),
         "028-AC2: flags --x on two commands do not conflict");
      Assert
        (not Root.Has_Conflicting_Declaration (App, New_Pos ("x")), "028-AC2: a positional argument never conflicts");
   end Test_AC2_Same_Shape_Accepted;

   --  AC3: MAX_DECLARATIONS registrations succeed; one more fails.
   --  @relation(FUNC-PARSE-028)
   procedure Test_AC3_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.43
      pragma Unreferenced (T);
   begin
      New_Fixture;
      Assert (Root.Has_Declaration_Capacity (App), "028-AC3: an empty root has capacity");
      Fill_To_Capacity;
      Assert (not Root.Has_Declaration_Capacity (App), "028-AC3: no capacity after MAX_DECLARATIONS registrations");
      Assert (One_More_Option_Fails, "028-AC3: one more Add_Option must fail the precondition");
      Assert (One_More_Flag_Fails, "028-AC3: one more Add_Flag must fail the precondition");
      Assert (One_More_Argument_Fails, "028-AC3: one more Add_Argument must fail the precondition");
   end Test_AC3_Capacity;

   --  AC3 with the built-ins: the MAX_DECLARATIONS declarations are all
   --  recognised while the built-in subcommands and the built-in shortcut
   --  tree are installed, first half before the run that installs them and
   --  second half after it, with a second shortcut registration in between.
   --  A dropped declaration would make its flag an unknown one (llr_8_parse.43,
   --  KI-048 P7e-15a).
   procedure Test_AC3_Capacity_With_Builtins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.43
      pragma Unreferenced (T);
      Half       : constant Natural := Root.MAX_DECLARATIONS / 2;
      Provider   : aliased SC.Static_Shortcut_Provider := SC.Make (+"app.static");
      Out_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv       : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (4);
      Every_Flag : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (65);
      Code       : Root.Exit_Code;
   begin
      New_Fixture;
      Root.Enable_Shortcuts (App);
      Root.Register_Builtin_Shortcut_Command (App, Provider'Unchecked_Access);
      for I in 1 .. Half loop
         Root.Add_Flag (App, New_Switch (Nth_Name (I)));
      end loop;

      Aclida.Containers.String_Vectors.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (+"--help")));
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "AC3 built-ins: the run installs help, completion and dump");

      Root.Register_Builtin_Shortcut_Command (App, Provider'Unchecked_Access);
      for I in Half + 1 .. Root.MAX_DECLARATIONS loop
         Root.Add_Flag (App, New_Switch (Nth_Name (I)));
      end loop;

      Every_Flag := Aclida.Containers.String_Vectors.Empty_Vector (65);
      for I in 1 .. Root.MAX_DECLARATIONS loop
         Aclida.Containers.String_Vectors.Append
           (Every_Flag, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (+("--" & Nth_Name (I)))));
      end loop;
      Code := Root.Run (App, Every_Flag, Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "AC3 built-ins: all MAX_DECLARATIONS declarations are recognised");
   end Test_AC3_Capacity_With_Builtins;

   --  A declaration on a command the root does not hold fails the precondition
   --  of each per-command Add_* and records nothing (human 2026-11-24).
   --  @relation(FUNC-PARSE-005)
   procedure Test_Unregistered_Command_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.43
      pragma Unreferenced (T);
   begin
      New_Fixture;
      Assert
        (Unregistered_Option_Message = Unregistered_Text ("Add_Option"),
         "Add_Option on a command the root does not hold must fail its precondition naming the command: "
         & Unregistered_Option_Message);
      Assert
        (Unregistered_Flag_Message = Unregistered_Text ("Add_Flag"),
         "Add_Flag on a command the root does not hold must fail its precondition naming the command: "
         & Unregistered_Flag_Message);
      Assert
        (Unregistered_Argument_Message = Unregistered_Text ("Add_Argument"),
         "Add_Argument on a command the root does not hold must fail its precondition naming the command: "
         & Unregistered_Argument_Message);
      Assert (Root.Has_Declaration_Capacity (App), "a refused declaration takes no capacity");
   end Test_Unregistered_Command_Refused;

   --  AC5: two positionals of the same name on one command fail the
   --  Add_Argument precondition; the same name on two commands is accepted.
   --  @relation(FUNC-PARSE-028)
   procedure Test_AC5_Duplicate_Positional_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.44
      pragma Unreferenced (T);
   begin
      New_Fixture;
      Root.Add_Argument (App, Sub_Id, New_Pos ("name"));
      Assert (Root.Has_Duplicate_Argument (App, Sub_Id, New_Pos ("name")), "028-AC5: 'name' is already on sub");
      Assert (Sub_Positional_Name_Fails, "028-AC5: a second 'name' on sub must fail the precondition");
      Assert (not Root.Has_Duplicate_Argument (App, New_Pos ("name")), "028-AC5: 'name' on sub is not on the root");
      Assert (not Root_Positional_Name_Fails, "028-AC5: 'name' on the root is accepted");
      Assert (Root_Positional_Name_Fails, "028-AC5: a second 'name' on the root must fail the precondition");
      Assert
        (not Root.Has_Duplicate_Argument (App, Sub_Id, New_Option ("name")),
         "028-AC5: an option is not a positional (False)");
   end Test_AC5_Duplicate_Positional_Rejected;

   --  llr_8_parse.5: a long name made only of dashes is refused at declaration,
   --  with or without a short name; a long name with a character after its
   --  dashes is accepted.
   --  @relation(FUNC-PARSE-004)
   procedure Test_Dash_Only_Long_Name_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.5
      pragma Unreferenced (T);
   begin
      Assert (Dash_Only_Option_Fails, "llr_8_parse.5: '---' must fail the Create_Option precondition");
      Assert (Dash_Only_Short_Option_Fails, "llr_8_parse.5: a short name does not rescue '---'");
      Assert (Dash_Only_Flag_Fails, "llr_8_parse.5: '---' must fail the New_Flag precondition");
      Assert (not Double_Dash_Option_Fails, "llr_8_parse.5: '--x' is accepted");
      Assert
        (Dash_Only_Option_Message = Option_Contract_Message,
         "llr_8_parse.5: the Create_Option refusal states the non-dash contract");
      Assert
        (Dash_Only_Flag_Message = Flag_Contract_Message,
         "llr_8_parse.5: the New_Flag refusal states the non-dash contract");
   end Test_Dash_Only_Long_Name_Refused;

   --  llr_8_parse.5: the name contract outlives the declaration. Set_Name takes
   --  a Declarable_Name, so a dash-only name is refused after declaration too.
   --  @relation(FUNC-PARSE-004)
   procedure Test_Set_Name_Refuses_Dash_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.5
      pragma Unreferenced (T);
   begin
      Assert (Rename_To_Dashes_Fails, "llr_8_parse.5: Set_Name must refuse '---' (Declarable_Name predicate)");
      Assert (not Rename_To_Name_Fails, "llr_8_parse.5: Set_Name accepts an ordinary name");
      declare
         Message : constant String := Rename_To_Dashes_Message;
      begin
         Assert
           (Message'Length >= Predicate_Failure_Prefix'Length
            and then Message (Message'First .. Message'First + Predicate_Failure_Prefix'Length - 1)
                     = Predicate_Failure_Prefix,
            "llr_8_parse.5: Set_Name refuses '---' through the Declarable_Name predicate");
      end;
   end Test_Set_Name_Refuses_Dash_Only;

   --  AC4: a full root still gets its built-in declarations at Run.
   --  @relation(FUNC-PARSE-028)
   procedure Test_AC4_Builtins_Fit_A_Full_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.43
      pragma Unreferenced (T);
   begin
      New_Fixture;
      Fill_To_Capacity;
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "028-AC4: a full root runs");
      declare
         Help_Id : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (App, +"help");
      begin
         Assert (Help_Id /= Cmd.No_Command, "028-AC4: the built-in help sub-command exists");
         Assert
           (Root.Get_Custom_Arg_Count (App, Cmd.Command_Id (Help_Id)) = 1,
            "028-AC4: the help command-path argument is registered");
      end;
   end Test_AC4_Builtins_Fit_A_Full_Root;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Declaration_Checks_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_AC1_Conflicting_Declaration_Rejected'Access,
          AUnit.Format ("028-AC1/027-AC8: conflicting same-named declaration fails the precondition")));
      Add_Routine
        (T, (Test_AC2_Same_Shape_Accepted'Access, AUnit.Format ("028-AC2: same-shape declarations accepted")));
      Add_Routine
        (T, (Test_AC3_Capacity'Access, AUnit.Format ("028-AC3: MAX_DECLARATIONS registrations, one more fails")));
      Add_Routine
        (T,
         (Test_AC3_Capacity_With_Builtins'Access,
          AUnit.Format ("028-AC3: MAX_DECLARATIONS declarations recognised with the built-ins installed")));
      Add_Routine
        (T,
         (Test_Unregistered_Command_Refused'Access,
          AUnit.Format ("llr_8_parse.43: a per-command Add_* on an unregistered command fails the precondition")));
      Add_Routine
        (T, (Test_AC4_Builtins_Fit_A_Full_Root'Access, AUnit.Format ("028-AC4: built-ins still fit a full root")));
      Add_Routine
        (T,
         (Test_AC5_Duplicate_Positional_Rejected'Access,
          AUnit.Format ("028-AC5: duplicate positional name on one command fails the precondition")));
      Add_Routine
        (T,
         (Test_Dash_Only_Long_Name_Refused'Access,
          AUnit.Format ("llr_8_parse.5: a long name made only of dashes is refused at declaration")));
      Add_Routine
        (T,
         (Test_Set_Name_Refuses_Dash_Only'Access,
          AUnit.Format ("llr_8_parse.5: Set_Name refuses a dash-only name after declaration")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Declaration_Checks_Test));
      return Result;
   end Suite;

end Aclida_Declaration_Checks_Tests;
