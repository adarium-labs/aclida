-------------------------------------------------------------------------------
--  Aclida_Option_Level_Binding_Tests - Option binding by command level (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-027)

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Parsing.Parser;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Option_Level_Binding_Tests is

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package Par renames Aclida.CLI.Parsing.Parser;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Local fixtures
   ---------------------------------------------------------------------------

   --  --x (long spelling), arity exactly 1.
   function New_X
     (Policy : Occ.Occurrence_Declaration := Occ.Single; Inheritable : Boolean := True) return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => +"x", Description => +"x option", Inheritable => Inheritable, Occurrences => Policy));

   --  -x (short spelling only), arity exactly 1.
   function New_Short_X return Args.Argument_Access
   is (String_Args.Create_Option (Short_Name => 'x', Description => +"short x", Occurrences => Occ.Single));

   --  --subopt, arity exactly 1.
   function New_Subopt return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"subopt", Description => +"sub-only option"));

   procedure Assert_Out_Of_Scope (Code : Root.Exit_Code; Spelling : String; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert
        (Unknown_Option_Calls = 1,
         Label & ": 'Unknown option' must be reported once, got" & Natural'Image (Unknown_Option_Calls));
      Assert
        (To_Latin_1 (Unknown_Option_Param) = Spelling,
         Label & ": {0} must be '" & Spelling & "', got '" & To_Latin_1 (Unknown_Option_Param) & "'");
      Assert (Unknown_Option_Ctxt = +"error", Label & ": ctxt 'error'");
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Out_Of_Scope;

   procedure Assert_Clean_Success (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Success, Label & ": exit code must be Exit_Success");
      Assert (Repeat_Calls = 0, Label & ": no repeat error");
      Assert (Unknown_Option_Calls = 0, Label & ": no unknown-option error");
   end Assert_Clean_Success;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Level_Binding_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Level_Binding_Test) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Level_Binding_Test);
   overriding procedure Set_Up (T : in out Level_Binding_Test);
   overriding procedure Tear_Down (T : in out Level_Binding_Test);

   overriding function Name (T : Level_Binding_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option binding by command level (FUNC-PARSE-027)");
   end Name;

   overriding procedure Set_Up (T : in out Level_Binding_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   overriding procedure Tear_Down (T : in out Level_Binding_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Binding
   ---------------------------------------------------------------------------

   --  AC1 (+ AC9): distinct declarations; context view resolves to sub.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC1_AC9_Distinct_Declarations_Bind_Per_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      App_X  : constant Args.Argument_Access := New_X;
      Sub_X  : constant Args.Argument_Access := New_X;
   begin
      Root.Add_Option (App, App_X);
      Root.Add_Option (App, Sub_Id, Sub_X);
      Assert_Clean_Success (Root.Run (App, Argv ("--x a sub --x b")), "027-AC1");
      Assert (Sub_Ran, "027-AC1: the sub handler runs");
      Assert (Values_Image (App_X) = "a", "027-AC1: the app handle holds 'a', got '" & Values_Image (App_X) & "'");
      Assert (Values_Image (Sub_X) = "b", "027-AC1: the sub handle holds 'b', got '" & Values_Image (Sub_X) & "'");
      --  AC9: Local_Priority view resolves to the sub entry.
      Assert (View_X_Found and then View_X_Value = +"b", "027-AC9: the Local_Priority view of x is 'b' (sub)");
      Assert (Local_X_Found and then Local_X_Value = +"b", "027-AC9: the sub-level entry holds 'b'");
      Assert (Root_Level_X_Found and then Root_Level_X_Value = +"a", "027-AC9: the root-level entry holds 'a'");
   end Test_AC1_AC9_Distinct_Declarations_Bind_Per_Level;

   --  AC2: only app declares --x: both occurrences bind to the app handle.
   --  @relation(FUNC-PARSE-027) @relation(FUNC-PARSE-025)
   procedure Test_AC2_Inherited_Declaration_Receives_Both (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         App_X  : constant Args.Argument_Access := New_X (Occ.Repeatable);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, App_X);
         Assert_Clean_Success (Root.Run (App, Argv ("--x a sub --x b")), "027-AC2 Repeatable");
         Assert
           (Values_Image (App_X) = "a, b", "027-AC2: the app handle gets both, got '" & Values_Image (App_X) & "'");
      end;
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Code   : Root.Exit_Code;
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, New_X (Occ.Single));
         Code := Root.Run (App, Argv ("--x a sub --x b"));
         Assert (Code = Root.Exit_Usage_Error, "027-AC2 Single: two occurrences of one handle -> usage error");
         Assert (Repeat_Calls = 1 and then Repeat_Param = +"--x", "027-AC2 Single: repeat error on '--x'");
         Assert (No_Handler_Ran, "027-AC2 Single: no handler runs");
      end;
   end Test_AC2_Inherited_Declaration_Receives_Both;

   --  AC3: each level binds its own declaration only.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC3_Own_Level_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         App_X  : constant Args.Argument_Access := New_X;
         Sub_X  : constant Args.Argument_Access := New_X;
      begin
         Root.Add_Option (App, App_X);
         Root.Add_Option (App, Sub_Id, Sub_X);
         Assert_Clean_Success (Root.Run (App, Argv ("sub --x b")), "027-AC3 app sub --x b");
         Assert (Values_Image (Sub_X) = "b", "027-AC3: the sub handle holds 'b'");
         Assert (not String_Args.Has_Value (App_X), "027-AC3: the app handle is not set");
      end;
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         App_X  : constant Args.Argument_Access := New_X;
         Sub_X  : constant Args.Argument_Access := New_X;
      begin
         Root.Add_Option (App, App_X);
         Root.Add_Option (App, Sub_Id, Sub_X);
         Assert_Clean_Success (Root.Run (App, Argv ("--x a sub")), "027-AC3 app --x a sub");
         Assert (Values_Image (App_X) = "a", "027-AC3: the app handle holds 'a'");
         Assert (not String_Args.Has_Value (Sub_X), "027-AC3: the sub handle is not set");
      end;
   end Test_AC3_Own_Level_Wins;

   --  AC4: nearest ancestor declaration wins.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC4_Nearest_Ancestor_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Sub2_Id : constant Cmd.Command_Id := Add_Nested (App, Sub_Id, "sub2", Sub2_Handler'Access);
      App_X   : constant Args.Argument_Access := New_X;
      Sub_X   : constant Args.Argument_Access := New_X;
      pragma Unreferenced (Sub2_Id);
   begin
      Root.Add_Option (App, App_X);
      Root.Add_Option (App, Sub_Id, Sub_X);
      Assert_Clean_Success (Root.Run (App, Argv ("sub sub2 --x c")), "027-AC4");
      Assert (Sub2_Ran, "027-AC4: the sub2 handler runs");
      Assert (Values_Image (Sub_X) = "c", "027-AC4: 'c' binds to the sub handle");
      Assert (not String_Args.Has_Value (App_X), "027-AC4: the app handle is not set");
   end Test_AC4_Nearest_Ancestor_Wins;

   --  AC5: short spellings bind the same way.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC5_Short_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      App_X  : constant Args.Argument_Access := New_Short_X;
      Sub_X  : constant Args.Argument_Access := New_Short_X;
   begin
      Root.Add_Option (App, App_X);
      Root.Add_Option (App, Sub_Id, Sub_X);
      Assert_Clean_Success (Root.Run (App, Argv ("-x a sub -x b")), "027-AC5");
      Assert (Values_Image (App_X) = "a", "027-AC5: the app handle holds 'a'");
      Assert (Values_Image (Sub_X) = "b", "027-AC5: the sub handle holds 'b'");
   end Test_AC5_Short_Spellings;

   --  AC6: a non-inheritable ancestor declaration is not visible below.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC6_Non_Inheritable_Not_Visible_Below (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, New_X (Inheritable => False));
         Assert_Out_Of_Scope (Root.Run (App, Argv ("sub --x b")), "x", "027-AC6 app sub --x b");
      end;
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         App_X  : constant Args.Argument_Access := New_X (Inheritable => False);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, App_X);
         Assert_Clean_Success (Root.Run (App, Argv ("--x a sub")), "027-AC6 app --x a sub");
         Assert (Values_Image (App_X) = "a", "027-AC6: own level binds 'a'");
      end;
   end Test_AC6_Non_Inheritable_Not_Visible_Below;

   --  AC7: after "--", --x is an operand.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC7_Delimiter_Operand_Never_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      App_X : constant Args.Argument_Access := New_X;
      Pos   : constant Args.Argument_Access := New_Pos ("word");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Option (App, App_X);
      Root.Add_Argument (App, Pos);
      Assert_Clean_Success (Root.Run (App, Argv ("-- --x")), "027-AC7");
      Assert (not String_Args.Has_Value (App_X), "027-AC7: --x is never bound to the option");
      Assert (Values_Image (Pos) = "--x", "027-AC7: --x is an operand");
   end Test_AC7_Delimiter_Operand_Never_Bound;

   --  AC8: inconsistent spelling shapes are a configuration error.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC8_Inconsistent_Shapes_Fail_Before_Parsing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Code : Root.Exit_Code;
   begin
      --  Flag vs value-taking option.
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Flag (App, Args.New_Flag (Long_Name => +"x", Description => +"x flag"));
         Root.Add_Option (App, Sub_Id, New_X);
         Code := Root.Run (App, Argv ("sub --x b"));
         Assert (Code /= Root.Exit_Success, "027-AC8 flag/option: the run must fail");
         Assert (Code /= Root.Exit_Usage_Error, "027-AC8 flag/option: a configuration error, not a usage error");
         Assert (No_Handler_Ran, "027-AC8 flag/option: no handler runs");
      end;
      --  Different per-occurrence arity maximum.
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Option (App, New_X);
         Root.Add_Option
           (App, Sub_Id, String_Args.Create_Option (Long_Name => +"x", Arity_In => Ari.Exactly (2)));
         Code := Root.Run (App, Argv ("--x a"));
         Assert (Code /= Root.Exit_Success, "027-AC8 max 1/max 2: the run must fail");
         Assert (Code /= Root.Exit_Usage_Error, "027-AC8 max 1/max 2: a configuration error, not a usage error");
         Assert (No_Handler_Ran, "027-AC8 max 1/max 2: no handler runs");
      end;
   end Test_AC8_Inconsistent_Shapes_Fail_Before_Parsing;

   ---------------------------------------------------------------------------
   --  Out-of-scope occurrences
   ---------------------------------------------------------------------------

   --  AC10: an option typed before its sub-command word.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC10_Option_Before_Its_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Option (App, Sub_Id, New_Subopt);
         Assert_Out_Of_Scope (Root.Run (App, Argv ("--subopt v sub")), "subopt", "027-AC10 Strict");
      end;
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Subopt : constant Args.Argument_Access := New_Subopt;
      begin
         Root.Add_Option (App, Sub_Id, Subopt);
         Assert_Clean_Success (Root.Run (App, Argv ("sub --subopt v")), "027-AC10 own level");
         Assert (Values_Image (Subopt) = "v", "027-AC10: app sub --subopt v binds 'v'");
      end;
   end Test_AC10_Option_Before_Its_Subcommand;

   --  AC11 helper: app --subopt v sub under Mode.
   procedure Check_Out_Of_Scope_Lenient (Line : String; On_Sibling : Boolean; Mode : Par.Unknown_Parameter_Mode;
                                         Label : String)
   is
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Other_Id : constant Cmd.Command_Id := Add_Sub (App, "other", Other_Handler'Access);
      Opt      : constant Args.Argument_Access :=
        (if On_Sibling then New_X else New_Subopt);
      Pos      : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => +"word", Arity_In => Ari.Optional);
      Code     : Root.Exit_Code;
      Spelling : constant String := (if On_Sibling then "x" else "subopt");
      Value    : constant String := (if On_Sibling then "b" else "v");
   begin
      Root.Set_Unknown_Parameter_Mode (App, Mode);
      Root.Add_Option (App, (if On_Sibling then Other_Id else Sub_Id), Opt);
      Root.Add_Argument (App, Sub_Id, Pos);
      Code := Root.Run (App, Argv (Line));
      Assert (Code = Root.Exit_Success, Label & ": the run succeeds");
      Assert (Sub_Ran, Label & ": the sub handler runs");
      Assert (Unknown_Option_Calls = 0, Label & ": no unknown-option error");
      Assert (not String_Args.Has_Value (Opt), Label & ": the out-of-scope option is not set");
      Assert (not String_Args.Has_Value (Pos), Label & ": its value is not bound to a positional argument");
      case Mode is
         when Par.Mode_Collector =>
            Assert (Handler_Unknown_Count >= 1, Label & ": the occurrence is collected");
            Assert
              (To_Latin_1 (Handler_Unknown_Name) = Spelling,
               Label & ": collected name '" & Spelling & "', got '" & To_Latin_1 (Handler_Unknown_Name) & "'");
            Assert
              (To_Latin_1 (Handler_Unknown_Value) = Value,
               Label & ": collected value '" & Value & "', got '" & To_Latin_1 (Handler_Unknown_Value) & "'");
         when Par.Mode_Permissive =>
            Assert (Handler_Unknown_Count = 0, Label & ": the occurrence is ignored (not collected)");
         when Par.Mode_Strict =>
            null;
      end case;
   end Check_Out_Of_Scope_Lenient;

   --  AC11: Permissive ignores, Collector collects.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC11_Permissive_And_Collector (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Out_Of_Scope_Lenient ("--subopt v sub", False, Par.Mode_Permissive, "027-AC11 Permissive");
      Reset_Spies;
      Check_Out_Of_Scope_Lenient ("--subopt v sub", False, Par.Mode_Collector, "027-AC11 Collector");
   end Test_AC11_Permissive_And_Collector;

   --  AC12: an option declared only on a sibling command.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC12_Sibling_Option_Out_Of_Scope (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App      : constant Root.Root_Command_Access := New_App;
         Sub_Id   : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Other_Id : constant Cmd.Command_Id := Add_Sub (App, "other", Other_Handler'Access);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, Other_Id, New_X);
         Assert_Out_Of_Scope (Root.Run (App, Argv ("sub --x b")), "x", "027-AC12 Strict");
      end;
      Reset_Spies;
      Check_Out_Of_Scope_Lenient ("sub --x b", True, Par.Mode_Permissive, "027-AC12 Permissive");
      Reset_Spies;
      Check_Out_Of_Scope_Lenient ("sub --x b", True, Par.Mode_Collector, "027-AC12 Collector");
   end Test_AC12_Sibling_Option_Out_Of_Scope;

   --  AC13: precedence against --help (same as a genuinely unknown option).
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC13_Precedence_Against_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Code : Root.Exit_Code;
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Option (App, Sub_Id, New_Subopt);
         Assert_Out_Of_Scope (Root.Run (App, Argv ("--subopt v sub --help")), "subopt", "027-AC13 out-of-scope");
      end;
      Reset_Spies;
      declare
         --  Reference: a genuinely unknown option in the same position.
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Option (App, Sub_Id, New_Subopt);
         Assert_Out_Of_Scope (Root.Run (App, Argv ("--bogus v sub --help")), "bogus", "027-AC13 genuine unknown");
      end;
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      begin
         Root.Add_Option (App, Sub_Id, New_Subopt);
         Code := Root.Run (App, Argv ("--help --subopt v sub"));
         Assert (Code = Root.Exit_Success, "027-AC13: app --help --subopt v sub prints the help");
         Assert (Unknown_Option_Calls = 0, "027-AC13: pre-parse help wins, no unknown-option error");
         Assert (No_Handler_Ran, "027-AC13: help, not a handler");
      end;
   end Test_AC13_Precedence_Against_Help;

   --  AC14: built-ins are in scope at every level.
   --  @relation(FUNC-PARSE-027)
   procedure Test_AC14_Builtins_In_Scope_Everywhere (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      procedure Check (Line : String) is
         App     : constant Root.Root_Command_Access := New_App;
         Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Sub2_Id : constant Cmd.Command_Id := Add_Nested (App, Sub_Id, "sub2", Sub2_Handler'Access);
         Code    : Root.Exit_Code;
         pragma Unreferenced (Sub2_Id);
      begin
         Reset_Spies;
         Root.Set_Version (App, +"1.2.3");
         Code := Root.Run (App, Argv (Line));
         Assert (Code = Root.Exit_Success, "027-AC14 app " & Line & ": succeeds");
         Assert (Unknown_Option_Calls = 0, "027-AC14 app " & Line & ": no unknown-option error");
         Assert (No_Handler_Ran, "027-AC14 app " & Line & ": built-in output, no handler");
      end Check;
   begin
      Check ("sub -h");
      Check ("sub sub2 --help");
      Check ("sub --version");
   end Test_AC14_Builtins_In_Scope_Everywhere;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding procedure Register_Tests (T : in out Level_Binding_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_AC1_AC9_Distinct_Declarations_Bind_Per_Level'Access,
                       AUnit.Format ("027-AC1/AC9: distinct declarations bind per level; context origin")));
      Add_Routine (T, (Test_AC2_Inherited_Declaration_Receives_Both'Access,
                       AUnit.Format ("027-AC2: inherited declaration receives both occurrences")));
      Add_Routine (T, (Test_AC3_Own_Level_Wins'Access,
                       AUnit.Format ("027-AC3: each level binds its own declaration")));
      Add_Routine (T, (Test_AC4_Nearest_Ancestor_Wins'Access,
                       AUnit.Format ("027-AC4: nearest ancestor declaration wins")));
      Add_Routine (T, (Test_AC5_Short_Spellings'Access,
                       AUnit.Format ("027-AC5: short spellings bind per level")));
      Add_Routine (T, (Test_AC6_Non_Inheritable_Not_Visible_Below'Access,
                       AUnit.Format ("027-AC6: Inheritable => False not visible below")));
      Add_Routine (T, (Test_AC7_Delimiter_Operand_Never_Bound'Access,
                       AUnit.Format ("027-AC7: app -- --x is an operand")));
      Add_Routine (T, (Test_AC8_Inconsistent_Shapes_Fail_Before_Parsing'Access,
                       AUnit.Format ("027-AC8: inconsistent spelling shapes -> configuration error")));
      Add_Routine (T, (Test_AC10_Option_Before_Its_Subcommand'Access,
                       AUnit.Format ("027-AC10: option before its sub-command word is unknown (Strict)")));
      Add_Routine (T, (Test_AC11_Permissive_And_Collector'Access,
                       AUnit.Format ("027-AC11: Permissive ignores, Collector collects")));
      Add_Routine (T, (Test_AC12_Sibling_Option_Out_Of_Scope'Access,
                       AUnit.Format ("027-AC12: sibling-only option is out of scope")));
      Add_Routine (T, (Test_AC13_Precedence_Against_Help'Access,
                       AUnit.Format ("027-AC13: out-of-scope precedence equals unknown option")));
      Add_Routine (T, (Test_AC14_Builtins_In_Scope_Everywhere'Access,
                       AUnit.Format ("027-AC14: built-in -h/--help/--version in scope at every level")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Level_Binding_Test);
      return Result;
   end Suite;

end Aclida_Option_Level_Binding_Tests;
