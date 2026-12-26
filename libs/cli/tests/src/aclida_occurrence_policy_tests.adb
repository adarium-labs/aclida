with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida_Occurrence_Policy_Tests - Option and flag occurrence policy (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-011)
--    @relation(FUNC-SHELL-014)

with Aclida_Registry_Test_Support;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Completion.Engine;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida_Parse_Support;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Occurrence_Policy_Tests is
   function To_Latin_1 (Text : String) return String
   is (Text);

   package Sup renames Aclida_Parse_Support;

   function Words_Of (A1, A2, A3, A4 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (4);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      Aclida.Containers.String_Vectors.Append (Result, A4);
      return Result;
   end Words_Of;

   package Occ renames Aclida.CLI.Occurrences;
   package Ari renames Aclida.CLI.Arity;
   package Comp renames Aclida.CLI.Completion;
   package Engine renames Aclida.CLI.Completion.Engine;

   use type Occ.Occurrence_Declaration;
   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Local fixtures
   ---------------------------------------------------------------------------

   --  --name / -n, arity exactly 1 (factory default), policy as given.
   function New_Name
     (Policy : Occ.Occurrence_Declaration := Occ.Root_Default; Long : String := "name"; Short : Character := 'n')
      return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name   => Long,
          Short_Name  => Wide_Wide_Character'Val (Character'Pos (Short)),
          Description => "A name",
          Occurrences => Policy));

   --  --verbose / -v flag with the given policy (negatable).
   function New_Verbose (Policy : Occ.Occurrence_Declaration := Occ.Root_Default) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Verbosity", Occurrences => Policy));

   --  --color flag with the given policy (negatable: --no-color).
   function New_Color (Policy : Occ.Occurrence_Declaration := Occ.Root_Default) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => "color", Description => "Colorize", Occurrences => Policy));

   --  The repeat parameter names the option as typed, quoted, with the long
   --  name after a short form (FUNC-DIAG-010).
   function Starts_With_Quoted (Param : String; Spelling : String) return Boolean
   is (Param'Length >= Spelling'Length + 2
       and then Param (Param'First .. Param'First + Spelling'Length + 1) = "'" & Spelling & "'");

   --  Assert the Single-policy usage error of FUNC-PARSE-025.
   procedure Assert_Repeat_Error (Code : Root.Exit_Code; Spelling : String; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert
        (Repeat_Calls = 1,
         Label & ": the repeat msgid must be emitted exactly once, got" & Natural'Image (Repeat_Calls));
      Assert
        (Starts_With_Quoted (To_Latin_1 (Repeat_Param), Spelling),
         Label & ": {0} must start with '" & Spelling & "', got " & To_Latin_1 (Repeat_Param));
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Repeat_Error;

   procedure Assert_Success (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Success, Label & ": exit code must be Exit_Success");
      Assert (Repeat_Calls = 0, Label & ": no repeat error may be reported");
   end Assert_Success;

   function Has_Item (Result : Comp.Completion_Result; Value : String) return Boolean is
   begin
      for I in 1 .. Comp.Item_Count (Result) loop
         if To_Latin_1 (Comp.Value_Of (Comp.Completion_Item_Vectors.Element (Result.Items, I))) = Value then
            return True;
         end if;
      end loop;
      return False;
   end Has_Item;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Occurrence_Policy_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Occurrence_Policy_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Occurrence_Policy_Test);
   overriding
   procedure Set_Up (T : in out Occurrence_Policy_Test);
   overriding
   procedure Tear_Down (T : in out Occurrence_Policy_Test);

   overriding
   function Name (T : Occurrence_Policy_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option/flag occurrence policy (FUNC-PARSE-025, ADR-0029)");
   end Name;

   overriding
   procedure Set_Up (T : in out Occurrence_Policy_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Occurrence_Policy_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_Env ("APP_NAME");
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: Aclida.CLI.Occurrences.Effective
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-025)
   procedure Test_Effective_Root_Default_Resolves_To_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
   begin
      for Root_Policy in Occ.Occurrence_Policy loop
         Assert
           (Occ.Effective (Occ.Root_Default, Root_Policy) = Root_Policy,
            "Root_Default must resolve to the root policy " & Root_Policy'Image);
      end loop;
   end Test_Effective_Root_Default_Resolves_To_Root;

   --  @relation(FUNC-PARSE-025)
   procedure Test_Effective_Explicit_Declaration_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
   begin
      for Declared in Occ.Occurrence_Policy loop
         for Root_Policy in Occ.Occurrence_Policy loop
            Assert
              (Occ.Effective (Declared, Root_Policy) = Declared,
               "Explicit " & Declared'Image & " must win over root " & Root_Policy'Image);
         end loop;
      end loop;
   end Test_Effective_Explicit_Declaration_Wins;

   --  The Arguments re-exports denote the core literals, and a factory call
   --  spelled with them records the same declaration.
   --  @relation(FUNC-PARSE-025)
   procedure Test_Arguments_Reexports_Equal_Core_Literals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Declared : constant Args.Occurrence_Declaration := Args.Repeatable;
      Opt      : constant Args.Argument_Access := New_Name (Args.Last_Wins);
   begin
      --  The comparisons are static by design (renamed literals).
      pragma
        Compile_Time_Error
          (not (Args.Root_Default = Occ.Root_Default), "Args.Root_Default must equal Occurrences.Root_Default");
      pragma Compile_Time_Error (not (Args.Single = Occ.Single), "Args.Single must equal Occurrences.Single");
      pragma
        Compile_Time_Error
          (not (Args.Repeatable = Occ.Repeatable), "Args.Repeatable must equal Occurrences.Repeatable");
      pragma
        Compile_Time_Error (not (Args.Last_Wins = Occ.Last_Wins), "Args.Last_Wins must equal Occurrences.Last_Wins");
      pragma
        Compile_Time_Error
          (not (Declared = Occ.Repeatable), "Args.Occurrence_Declaration is the core declaration type");
      Assert
        (Args.Get_Declared_Occurrences (Opt) = Occ.Last_Wins,
         "Occurrences => Args.Last_Wins must record the core Last_Wins literal");
   end Test_Arguments_Reexports_Equal_Core_Literals;

   ---------------------------------------------------------------------------
   --  Unit: Root_Command default policy, Arguments accessors
   ---------------------------------------------------------------------------

   --  FUNC-PARSE-025 "Root default": Single unless changed.
   --  @relation(FUNC-PARSE-025)
   procedure Test_Root_Default_Policy_Single_And_Settable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Assert (Root.Get_Default_Occurrence_Policy (App) = Occ.Single, "the root default policy must be Single");
      Root.Set_Default_Occurrence_Policy (App, Occ.Last_Wins);
      Assert (Root.Get_Default_Occurrence_Policy (App) = Occ.Last_Wins, "the setter must change the root default");
      Root.Set_Default_Occurrence_Policy (App, Occ.Repeatable);
      Assert (Root.Get_Default_Occurrence_Policy (App) = Occ.Repeatable, "the setter must be re-callable");
   end Test_Root_Default_Policy_Single_And_Settable;

   --  FUNC-PARSE-025 "Declaration": default Root_Default, factory parameter,
   --  Set_Occurrences.
   --  @relation(FUNC-PARSE-025)
   procedure Test_Declared_Occurrences_Default_And_Setter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Plain    : constant Args.Argument_Access := New_Name;
      Explicit : constant Args.Argument_Access := New_Name (Occ.Last_Wins);
   begin
      Assert
        (Args.Get_Declared_Occurrences (Plain) = Occ.Root_Default,
         "an option declared without a policy must record Root_Default");
      Assert
        (Args.Get_Declared_Occurrences (Explicit) = Occ.Last_Wins,
         "the Occurrences factory parameter must be recorded");
      Args.Set_Occurrences (Plain.all, Occ.Repeatable);
      Assert (Args.Get_Declared_Occurrences (Plain) = Occ.Repeatable, "Set_Occurrences must update the declaration");
   end Test_Declared_Occurrences_Default_And_Setter;

   --  @relation(FUNC-PARSE-025)
   procedure Test_New_Flag_Occurrences_Parameter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Plain     : constant Args.Flag_Access := New_Verbose;
      Counting  : constant Args.Flag_Access := New_Verbose (Occ.Repeatable);
      Plain_Arg : constant Args.Argument_Access := Args.To_Argument_Access (Plain);
      Count_Arg : constant Args.Argument_Access := Args.To_Argument_Access (Counting);
   begin
      Assert
        (Args.Get_Declared_Occurrences (Plain_Arg) = Occ.Root_Default,
         "a flag declared without a policy must record Root_Default");
      Assert
        (Args.Get_Declared_Occurrences (Count_Arg) = Occ.Repeatable, "New_Flag must record its Occurrences parameter");
   end Test_New_Flag_Occurrences_Parameter;

   --  @relation(FUNC-PARSE-025)
   procedure Test_Effective_Occurrences_Options_And_Flags (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Plain_Opt : constant Args.Argument_Access := New_Name;
      Last_Opt  : constant Args.Argument_Access := New_Name (Occ.Last_Wins);
      Plain_Flg : constant Args.Argument_Access := Args.To_Argument_Access (New_Verbose);
      Rep_Flg   : constant Args.Argument_Access := Args.To_Argument_Access (New_Verbose (Occ.Repeatable));
   begin
      for Root_Policy in Occ.Occurrence_Policy loop
         Assert
           (Args.Effective_Occurrences (Plain_Opt, Root_Policy) = Root_Policy,
            "an option without a policy must take the root default " & Root_Policy'Image);
         Assert
           (Args.Effective_Occurrences (Plain_Flg, Root_Policy) = Root_Policy,
            "a flag without a policy must take the root default " & Root_Policy'Image);
         Assert
           (Args.Effective_Occurrences (Last_Opt, Root_Policy) = Occ.Last_Wins,
            "an explicit Last_Wins option must keep Last_Wins under root " & Root_Policy'Image);
         Assert
           (Args.Effective_Occurrences (Rep_Flg, Root_Policy) = Occ.Repeatable,
            "an explicit Repeatable flag must keep Repeatable under root " & Root_Policy'Image);
      end loop;
   end Test_Effective_Occurrences_Options_And_Flags;

   --  Positional arguments are out of scope of the policy (FUNC-PARSE-025).
   --  @relation(FUNC-PARSE-025)
   procedure Test_Effective_Occurrences_Positional_Is_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: positionals being out of the occurrence-policy scope is not stated by a test-verified LLR
      pragma Unreferenced (T);
      Pos : constant Args.Argument_Access := New_Pos ("target");
   begin
      Args.Set_Occurrences (Pos.all, Occ.Repeatable);
      for Root_Policy in Occ.Occurrence_Policy loop
         Assert
           (Args.Effective_Occurrences (Pos, Root_Policy) = Occ.Single,
            "a positional argument is always Single (root " & Root_Policy'Image & ")");
         Assert
           (not Args.Is_Repeatable (Pos, Root_Policy),
            "a positional argument is never repeatable (root " & Root_Policy'Image & ")");
      end loop;
   end Test_Effective_Occurrences_Positional_Is_Single;

   --  FUNC-SHELL-014: a further occurrence is legal iff Repeatable or Last_Wins.
   --  @relation(FUNC-SHELL-014) @relation(FUNC-PARSE-025)
   procedure Test_Is_Repeatable_Follows_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33
      pragma Unreferenced (T);
      Single_Opt : constant Args.Argument_Access := New_Name (Occ.Single);
      Rep_Opt    : constant Args.Argument_Access := New_Name (Occ.Repeatable);
      Last_Opt   : constant Args.Argument_Access := New_Name (Occ.Last_Wins);
      Plain_Opt  : constant Args.Argument_Access := New_Name;
      Wide_Opt   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "files",
           Description => "Unbounded but Single",
           Arity_In    => Ari.One_Plus,
           Occurrences => Occ.Single);
      Plain_Flg  : constant Args.Argument_Access := Args.To_Argument_Access (New_Verbose);
      Last_Flg   : constant Args.Argument_Access := Args.To_Argument_Access (New_Verbose (Occ.Last_Wins));
   begin
      Assert (not Args.Is_Repeatable (Single_Opt, Occ.Repeatable), "explicit Single is never repeatable");
      Assert (Args.Is_Repeatable (Rep_Opt, Occ.Single), "Repeatable is repeatable");
      Assert (Args.Is_Repeatable (Last_Opt, Occ.Single), "Last_Wins allows a further occurrence");
      Assert (not Args.Is_Repeatable (Plain_Opt, Occ.Single), "Root_Default under a Single root is not repeatable");
      Assert (Args.Is_Repeatable (Plain_Opt, Occ.Last_Wins), "Root_Default under a Last_Wins root is repeatable");
      Assert (not Args.Is_Repeatable (Wide_Opt, Occ.Single), "the arity no longer makes an option repeatable");
      Assert (not Args.Is_Repeatable (Plain_Flg, Occ.Single), "a Root_Default flag under Single is not repeatable");
      Assert (Args.Is_Repeatable (Plain_Flg, Occ.Repeatable), "a Root_Default flag under Repeatable is repeatable");
      Assert (Args.Is_Repeatable (Last_Flg, Occ.Single), "a Last_Wins flag allows a further occurrence");
   end Test_Is_Repeatable_Follows_Policy;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-025 acceptance criteria (Single)
   ---------------------------------------------------------------------------

   --  AC1: app --name a --name b.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC1_Long_Repeat_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Name);
      Assert_Repeat_Error (Root.Run (App, Argv ("--name a --name b")), "--name", "AC1 --name a --name b");
      Assert (Repeat_Ctxt = +"error", "AC1: the repeat msgid travels with ctxt 'error'");
      Assert (Repeat_Param_Count = 1, "AC1: the repeat msgid carries exactly one parameter");
   end Test_AC1_Long_Repeat_Is_Usage_Error;

   --  AC2: app -n a -n b.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC2_Short_Repeat_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Name);
      Assert_Repeat_Error (Root.Run (App, Argv ("-n a -n b")), "-n", "AC2 -n a -n b");
   end Test_AC2_Short_Repeat_Is_Usage_Error;

   --  AC3: mixed spellings; {0} is the second spelling as typed.  An
   --  attached value is not part of the spelling.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC3_Mixed_Spellings_Report_Second (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Name);
         Assert_Repeat_Error (Root.Run (App, Argv ("--name a -n b")), "-n", "AC3 --name a -n b");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Name);
         Assert_Repeat_Error (Root.Run (App, Argv ("-n a --name b")), "--name", "AC3 -n a --name b");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Name);
         Assert_Repeat_Error (Root.Run (App, Argv ("-n a --name=b")), "--name", "AC3 -n a --name=b");
      end;
   end Test_AC3_Mixed_Spellings_Report_Second;

   --  AC4: repeated Single flag, long and short (bundled).
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC4_Single_Flag_Repeat_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Flag (App, New_Verbose (Occ.Single));
         Assert_Repeat_Error (Root.Run (App, Argv ("--verbose --verbose")), "--verbose", "AC4 --verbose --verbose");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Flag (App, New_Verbose (Occ.Single));
         Assert_Repeat_Error (Root.Run (App, Argv ("-vv")), "-v", "AC4 -vv");
      end;
      Reset_Spies;
      declare
         --  Root_Default under the framework default Single behaves the same.
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Flag (App, New_Verbose);
         Assert_Repeat_Error (Root.Run (App, Argv ("-v -v")), "-v", "AC4 -v -v (root default)");
      end;
   end Test_AC4_Single_Flag_Repeat_Is_Usage_Error;

   --  AC5 (Single): app --color --no-color.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC5_Single_Negated_Repeat_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag (App, New_Color (Occ.Single));
      Assert_Repeat_Error (Root.Run (App, Argv ("--color --no-color")), "--no-color", "AC5 --color --no-color");
   end Test_AC5_Single_Negated_Repeat_Is_Usage_Error;

   --  AC5 (Last_Wins) + AC17: the last spelling decides.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC5_AC17_Last_Wins_Flag_Last_Spelling_Decides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Color : constant Args.Flag_Access := New_Color (Occ.Last_Wins);
      begin
         Root.Add_Flag (App, Color);
         Assert_Success (Root.Run (App, Argv ("--color --no-color")), "AC5 Last_Wins --color --no-color");
         Assert (not Args.Get_Flag (Color), "AC5/AC17: --color --no-color leaves the flag negated (False)");
         Assert (Args.Get_Flag_Count (Color) = 0, "AC17: --color --no-color gives count 0");
      end;
      Reset_Spies;
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Color : constant Args.Flag_Access := New_Color (Occ.Last_Wins);
      begin
         Root.Add_Flag (App, Color);
         Assert_Success (Root.Run (App, Argv ("--no-color --color")), "AC5 Last_Wins --no-color --color");
         Assert (Args.Get_Flag (Color), "AC5/AC17: --no-color --color leaves the flag set (True)");
         Assert (Args.Get_Flag_Count (Color) = 1, "AC17: --no-color --color gives count 1");
      end;
   end Test_AC5_AC17_Last_Wins_Flag_Last_Spelling_Decides;

   --  AC6: inherited option given at the parent level and after `sub`.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC6_Inherited_Option_Counts_Twice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      --  Single
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, New_Name (Occ.Single));
         Assert_Repeat_Error (Root.Run (App, Argv ("--name a sub --name b")), "--name", "AC6 Single");
      end;
      --  Repeatable
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Opt    : constant Args.Argument_Access := New_Name (Occ.Repeatable);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("--name a sub --name b")), "AC6 Repeatable");
         Assert (Sub_Ran, "AC6 Repeatable: the sub handler runs");
         Assert (Values_Image (Opt) = "a, b", "AC6 Repeatable: handler sees 'a, b', got '" & Values_Image (Opt) & "'");
      end;
      --  Last_Wins
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Opt    : constant Args.Argument_Access := New_Name (Occ.Last_Wins);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("--name a sub --name b")), "AC6 Last_Wins");
         Assert (Sub_Ran, "AC6 Last_Wins: the sub handler runs");
         Assert (Values_Image (Opt) = "b", "AC6 Last_Wins: handler sees 'b', got '" & Values_Image (Opt) & "'");
      end;
   end Test_AC6_Inherited_Option_Counts_Twice;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-025 acceptance criteria (Repeatable / Last_Wins)
   ---------------------------------------------------------------------------

   --  AC7: Repeatable with arity exactly 1 is not greedy.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-011)
   procedure Test_AC7_Repeatable_Exactly_One_Not_Greedy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.13 llr_8_parse.31 llr_8_parse.34
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access :=
           String_Args.Create_Option
             (Long_Name => "no-section", Description => "Skip a section", Occurrences => Occ.Repeatable);
         Pos : constant Args.Argument_Access := New_Pos ("page");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Opt);
         Root.Add_Argument (App, Pos);
         Assert_Success (Root.Run (App, Argv ("--no-section A B")), "AC7 --no-section A B");
         Assert (Values_Image (Opt) = "A", "AC7: the option receives 'A' only, got '" & Values_Image (Opt) & "'");
         Assert
           (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "B",
            "AC7: 'B' is bound to the positional argument");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access :=
           String_Args.Create_Option
             (Long_Name => "no-section", Description => "Skip a section", Occurrences => Occ.Repeatable);
      begin
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("--no-section A --no-section B")), "AC7 two occurrences");
         Assert (Values_Image (Opt) = "A, B", "AC7: the option receives 'A, B', got '" & Values_Image (Opt) & "'");
      end;
   end Test_AC7_Repeatable_Exactly_One_Not_Greedy;

   --  AC8: Last_Wins replaces all values of earlier occurrences.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC8_Last_Wins_Replaces_All_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pair : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "pair", Description => "A pair", Arity_In => Ari.Exactly (2), Occurrences => Occ.Last_Wins);
   begin
      Root.Add_Option (App, Pair);
      Assert_Success (Root.Run (App, Argv ("--pair a b --pair c d")), "AC8");
      Assert (String_Args.Value_Count (Pair) = 2, "AC8: value count must be 2 (last occurrence)");
      Assert (Values_Image (Pair) = "c, d", "AC8: the handler sees 'c, d', got '" & Values_Image (Pair) & "'");
   end Test_AC8_Last_Wins_Replaces_All_Values;

   --  AC9: an environment value is not an occurrence; the CLI replaces it.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-SHELL-002-H)
   procedure Test_AC9_Environment_Is_Not_An_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      Set_Env ("APP_NAME", "e");
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Name (Occ.Single);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("--name a")), "AC9 Single --name a with APP_NAME=e");
         Assert (Values_Image (Opt) = "a", "AC9: the CLI value replaces env, got '" & Values_Image (Opt) & "'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Name (Occ.Single);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("")), "AC9 Single app alone with APP_NAME=e");
         Assert (Values_Image (Opt) = "e", "AC9: app alone binds the env value, got '" & Values_Image (Opt) & "'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Name (Occ.Repeatable);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Success (Root.Run (App, Argv ("--name a")), "AC9 Repeatable --name a with APP_NAME=e");
         Assert
           (Values_Image (Opt) = "a", "AC9: env is not merged into a Repeatable, got '" & Values_Image (Opt) & "'");
      end;
      Clear_Env ("APP_NAME");
   end Test_AC9_Environment_Is_Not_An_Occurrence;

   --  AC10: the root default applies to options without an explicit policy.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC10_Root_Default_Last_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33 llr_8_parse.34
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Name;
      begin
         Root.Add_Option (App, Opt);
         --  Setter called AFTER registration: resolution is lazy.
         Root.Set_Default_Occurrence_Policy (App, Occ.Last_Wins);
         Assert_Success (Root.Run (App, Argv ("--name a --name b")), "AC10 root Last_Wins");
         Assert (Values_Image (Opt) = "b", "AC10: binds 'b', got '" & Values_Image (Opt) & "'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Set_Default_Occurrence_Policy (App, Occ.Last_Wins);
         Root.Add_Option (App, New_Name (Occ.Single));
         Assert_Repeat_Error (Root.Run (App, Argv ("--name a --name b")), "--name", "AC10 explicit Single");
      end;
   end Test_AC10_Root_Default_Last_Wins;

   --  AC11: the help flag wins over the repeat error.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC11_Help_Wins_Over_Repeat (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.52
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, New_Name);
      Code := Root.Run (App, Argv ("--name a --name b --help"));
      Assert (Code = Root.Exit_Success, "AC11: help is printed and the run succeeds");
      Assert (Repeat_Calls = 0, "AC11: the occurrence error is not reported");
      Assert (No_Handler_Ran, "AC11: help, not the handler");
   end Test_AC11_Help_Wins_Over_Repeat;

   --  AC12: each Repeatable occurrence stays greedy up to the next option.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-011)
   procedure Test_AC12_Repeatable_Variadic_Occurrences_Accumulate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.13 llr_8_parse.34
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Files : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "files", Description => "Files", Arity_In => Ari.One_Plus, Occurrences => Occ.Repeatable);
   begin
      Root.Add_Option (App, Files);
      Assert_Success (Root.Run (App, Argv ("--files a b --files c")), "AC12");
      Assert (Values_Image (Files) = "a, b, c", "AC12: receives 'a, b, c', got '" & Values_Image (Files) & "'");
   end Test_AC12_Repeatable_Variadic_Occurrences_Accumulate;

   --  AC13: -vvv on Repeatable counts 3; on Last_Wins counts 1.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC13_Counting_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      declare
         App     : constant Root.Root_Command_Access := New_App;
         Verbose : constant Args.Flag_Access := New_Verbose (Occ.Repeatable);
      begin
         Root.Add_Flag (App, Verbose);
         Assert_Success (Root.Run (App, Argv ("-vvv")), "AC13 Repeatable -vvv");
         Assert
           (Args.Get_Flag_Count (Verbose) = 3,
            "AC13: -vvv on a Repeatable flag counts 3, got" & Args.Get_Flag_Count (Verbose)'Image);
         Assert (Args.Get_Flag (Verbose), "AC13: the Repeatable flag is set");
      end;
      Reset_Spies;
      declare
         App     : constant Root.Root_Command_Access := New_App;
         Verbose : constant Args.Flag_Access := New_Verbose (Occ.Last_Wins);
      begin
         Root.Add_Flag (App, Verbose);
         Assert_Success (Root.Run (App, Argv ("-vvv")), "AC13 Last_Wins -vvv");
         Assert
           (Args.Get_Flag_Count (Verbose) = 1,
            "AC13: -vvv on a Last_Wins flag counts 1, got" & Args.Get_Flag_Count (Verbose)'Image);
         Assert (Args.Get_Flag (Verbose), "AC13: the Last_Wins flag is set");
      end;
   end Test_AC13_Counting_Flag;

   --  AC14: the new msgid goes through the translation callback.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC14_Repeat_Msgid_Routed_Through_Callback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Code : Root.Exit_Code;
   begin
      Rewrite_Repeat := True;
      Root.Add_Option (App, New_Name);
      Code := Root.Run (App, Argv ("--name a -n b"));
      Assert (Code = Root.Exit_Usage_Error, "AC14: a rewritten diagnostic is still a usage error");
      Assert (Repeat_Calls = 1, "AC14: the callback receives the repeat msgid once");
      Assert (Repeat_Ctxt = +"error", "AC14: ctxt 'error'");
      Assert (Repeat_Param_Count = 1, "AC14: exactly one parameter");
      Assert (Repeat_Param = +"'-n' ('--name')", "AC14: the parameter is the spelling '-n' and the long name");
      Assert (No_Handler_Ran, "AC14: no handler runs");
   end Test_AC14_Repeat_Msgid_Routed_Through_Callback;

   --  AC15: a surplus positional is reported before the repeat.
   --  @relation(FUNC-PARSE-025)
   procedure Test_AC15_Surplus_Reported_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Code : Root.Exit_Code;
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Option (App, New_Name);
      Code := Root.Run (App, Argv ("extra --name a --name b"));
      Assert (Code = Root.Exit_Usage_Error, "AC15: usage error");
      Assert (Unexpected_Calls = 1 and then Unexpected_Param = +"extra", "AC15: Unexpected argument 'extra'");
      Assert (Repeat_Calls = 0, "AC15: the repeat error is not reported (surplus first)");
      Assert (No_Handler_Ran, "AC15: no handler runs");
   end Test_AC15_Surplus_Reported_First;

   --  AC16: negation resets a Repeatable count.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC16_Negation_Resets_Repeatable_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      declare
         App     : constant Root.Root_Command_Access := New_App;
         Verbose : constant Args.Flag_Access := New_Verbose (Occ.Repeatable);
      begin
         Root.Add_Flag (App, Verbose);
         Assert_Success (Root.Run (App, Argv ("-vv --no-verbose -v")), "AC16 -vv --no-verbose -v");
         Assert
           (Args.Get_Flag_Count (Verbose) = 1,
            "AC16: count 1 after -vv --no-verbose -v, got" & Args.Get_Flag_Count (Verbose)'Image);
         Assert (Args.Get_Flag (Verbose), "AC16: flag set after the last positive occurrence");
      end;
      Reset_Spies;
      declare
         App     : constant Root.Root_Command_Access := New_App;
         Verbose : constant Args.Flag_Access := New_Verbose (Occ.Repeatable);
      begin
         Root.Add_Flag (App, Verbose);
         Assert_Success (Root.Run (App, Argv ("-vv --no-verbose")), "AC16 -vv --no-verbose");
         Assert
           (Args.Get_Flag_Count (Verbose) = 0,
            "AC16: count 0 after -vv --no-verbose, got" & Args.Get_Flag_Count (Verbose)'Image);
         Assert (not Args.Get_Flag (Verbose), "AC16: flag not set after --no-verbose");
      end;
   end Test_AC16_Negation_Resets_Repeatable_Count;

   --  AC18: lone spellings on a Single flag.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   procedure Test_AC18_Single_Flag_Lone_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12 llr_8_parse.35
      pragma Unreferenced (T);
   begin
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Color : constant Args.Flag_Access := New_Color (Occ.Single);
      begin
         Root.Add_Flag (App, Color);
         Assert_Success (Root.Run (App, Argv ("--color")), "AC18 --color");
         Assert (Args.Get_Flag (Color) and then Args.Get_Flag_Count (Color) = 1, "AC18: --color gives True, count 1");
      end;
      Reset_Spies;
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Color : constant Args.Flag_Access := New_Color (Occ.Single);
      begin
         Root.Add_Flag (App, Color);
         Assert_Success (Root.Run (App, Argv ("--no-color")), "AC18 --no-color");
         Assert
           (not Args.Get_Flag (Color) and then Args.Get_Flag_Count (Color) = 0,
            "AC18: --no-color gives False, count 0");
      end;
   end Test_AC18_Single_Flag_Lone_Spellings;

   --  AC19: two distinct declarations at two levels are not a repeat.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-027)
   procedure Test_AC19_Distinct_Declarations_Not_A_Repeat (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.35 llr_8_parse.39
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      App_Name : constant Args.Argument_Access := New_Name (Occ.Single);
      Sub_Name : constant Args.Argument_Access := New_Name (Occ.Single);
   begin
      Root.Add_Option (App, App_Name);
      Root.Add_Option (App, Sub_Id, Sub_Name);
      Assert_Success (Root.Run (App, Argv ("--name a sub --name b")), "AC19");
      Assert (Sub_Ran, "AC19: the sub handler runs");
      Assert (Values_Image (App_Name) = "a", "AC19: the app handle holds 'a', got '" & Values_Image (App_Name) & "'");
      Assert (Values_Image (Sub_Name) = "b", "AC19: the sub handle holds 'b', got '" & Values_Image (Sub_Name) & "'");
   end Test_AC19_Distinct_Declarations_Not_A_Repeat;

   --  FUNC-PARSE-025 "Every spelling": an alias spelling counts as the same
   --  option (here the long and short names of one declaration, Repeatable).
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-011)
   procedure Test_Repeatable_Mixed_Spellings_Accumulate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.13 llr_8_parse.34
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Name (Occ.Repeatable);
   begin
      Root.Add_Option (App, Opt);
      Assert_Success (Root.Run (App, Argv ("--name a -n b --name=c")), "mixed spellings, Repeatable");
      Assert (Values_Image (Opt) = "a, b, c", "all spellings accumulate in order, got '" & Values_Image (Opt) & "'");
   end Test_Repeatable_Mixed_Spellings_Accumulate;

   --  A single occurrence under the default policy is accepted.
   --  @relation(FUNC-PARSE-025)
   procedure Test_Single_Occurrence_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.33 llr_8_parse.35
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Opt     : constant Args.Argument_Access := New_Name;
      Verbose : constant Args.Flag_Access := New_Verbose;
   begin
      Root.Add_Option (App, Opt);
      Root.Add_Flag (App, Verbose);
      Assert_Success (Root.Run (App, Argv ("--name a -v")), "one occurrence each");
      Assert (Root_Ran, "the handler runs");
      Assert (Values_Image (Opt) = "a", "binds 'a'");
      Assert (Args.Get_Flag (Verbose) and then Args.Get_Flag_Count (Verbose) = 1, "-v once: True, count 1");
   end Test_Single_Occurrence_Accepted;

   ---------------------------------------------------------------------------
   --  Completion: already-used filter follows the policy (FUNC-SHELL-014)
   ---------------------------------------------------------------------------

   --  Handle resolved by Policy_Lookup (set by each test).
   Lookup_Name_Handle : Args.Nullable_Argument_Access := null;

   function Policy_Lookup (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
   begin
      if To_Latin_1 (Long_Name) = "name" then
         return Lookup_Name_Handle;
      end if;
      return null;
   end Policy_Lookup;

   --  Registry: root "myapp" with --name (value, variadic max 3) and --quiet.
   --  Registry is empty on entry (a fresh Scoped_Registry).
   procedure Build_Completion_Registry (Registry : in out Cmd.Command_Registry; Root_Id : out Cmd.Command_Id) is
      Root_Command : Cmd.Command := Cmd.Make_Root_Command ("myapp", "Completion fixture");
   begin
      Cmd.Add_Option
        (Root_Command, Sup.Def_Option ('n', +"name", True, +"A name", Is_Variadic => True, Max_Values => 3));
      Cmd.Add_Option (Root_Command, Sup.Def_Flag ('q', +"quiet", +"Quiet"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
   end Build_Completion_Registry;

   function Complete_After_Name
     (Declared : Occ.Occurrence_Declaration; Default_Policy : Occ.Occurrence_Policy; With_Lookup : Boolean)
      return Comp.Completion_Result
   is
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "--name", "x", "--");
   begin
      Build_Completion_Registry (Registry, Root_Id);
      Lookup_Name_Handle :=
        Args.Nullable_Argument_Access
          (String_Args.Create_Option
             (Long_Name => "name", Short_Name => 'n', Description => "A name", Occurrences => Declared));
      if With_Lookup then
         return Engine.Generate_Completions (Registry, Root_Id, Words, 4, Policy_Lookup'Access, Default_Policy);
      else
         return Engine.Generate_Completions (Registry, Root_Id, Words, 4, null, Default_Policy);
      end if;
   end Complete_After_Name;

   --  A Single option is not re-suggested, whatever its arity.
   --  @relation(FUNC-SHELL-014)
   procedure Test_Completion_Single_Not_Resuggested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Result : constant Comp.Completion_Result := Complete_After_Name (Occ.Single, Occ.Single, With_Lookup => True);
   begin
      Assert (Has_Item (Result, "--quiet"), "unused options are still suggested");
      Assert (not Has_Item (Result, "--name"), "a used Single option (arity max 3) must not be re-suggested");
   end Test_Completion_Single_Not_Resuggested;

   --  Repeatable and Last_Wins options are re-suggested (a further
   --  occurrence is legal).
   --  @relation(FUNC-SHELL-014)
   procedure Test_Completion_Repeatable_And_Last_Wins_Resuggested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      Assert
        (Has_Item (Complete_After_Name (Occ.Repeatable, Occ.Single, With_Lookup => True), "--name"),
         "a used Repeatable option must be re-suggested");
      Assert
        (Has_Item (Complete_After_Name (Occ.Last_Wins, Occ.Single, With_Lookup => True), "--name"),
         "a used Last_Wins option must be re-suggested");
   end Test_Completion_Repeatable_And_Last_Wins_Resuggested;

   --  The root default resolves a Root_Default declaration.
   --  @relation(FUNC-SHELL-014)
   procedure Test_Completion_Root_Default_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      Assert
        (not Has_Item (Complete_After_Name (Occ.Root_Default, Occ.Single, With_Lookup => True), "--name"),
         "Root_Default under a Single root must not be re-suggested");
      Assert
        (Has_Item (Complete_After_Name (Occ.Root_Default, Occ.Last_Wins, With_Lookup => True), "--name"),
         "Root_Default under a Last_Wins root must be re-suggested");
   end Test_Completion_Root_Default_Policy;

   --  Without metadata, an option is repeatable iff the root default is not
   --  Single (the arity no longer decides).
   --  @relation(FUNC-SHELL-014)
   procedure Test_Completion_Without_Lookup_Uses_Default_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      Assert
        (not Has_Item (Complete_After_Name (Occ.Root_Default, Occ.Single, With_Lookup => False), "--name"),
         "no lookup + Single default: a used variadic option must not be re-suggested");
      Assert
        (Has_Item (Complete_After_Name (Occ.Root_Default, Occ.Repeatable, With_Lookup => False), "--name"),
         "no lookup + Repeatable default: a used option must be re-suggested");
   end Test_Completion_Without_Lookup_Uses_Default_Policy;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Occurrence_Policy_Test) is
      use AUnit.Test_Cases;
   begin
      --  Unit
      Add_Routine
        (T,
         (Test_Effective_Root_Default_Resolves_To_Root'Access,
          AUnit.Format ("Effective: Root_Default resolves to the root policy")));
      Add_Routine
        (T,
         (Test_Effective_Explicit_Declaration_Wins'Access, AUnit.Format ("Effective: an explicit declaration wins")));
      Add_Routine
        (T,
         (Test_Arguments_Reexports_Equal_Core_Literals'Access,
          AUnit.Format ("Arguments re-exports equal the Occurrences literals")));
      Add_Routine
        (T,
         (Test_Root_Default_Policy_Single_And_Settable'Access, AUnit.Format ("Root default policy: Single, settable")));
      Add_Routine
        (T,
         (Test_Declared_Occurrences_Default_And_Setter'Access,
          AUnit.Format ("Option declaration: Root_Default by default, factory + setter")));
      Add_Routine
        (T, (Test_New_Flag_Occurrences_Parameter'Access, AUnit.Format ("New_Flag records its Occurrences parameter")));
      Add_Routine
        (T,
         (Test_Effective_Occurrences_Options_And_Flags'Access,
          AUnit.Format ("Effective_Occurrences: options and flags")));
      Add_Routine
        (T,
         (Test_Effective_Occurrences_Positional_Is_Single'Access,
          AUnit.Format ("Effective_Occurrences: positionals are Single")));
      Add_Routine
        (T, (Test_Is_Repeatable_Follows_Policy'Access, AUnit.Format ("Is_Repeatable follows the effective policy")));
      --  Run: FUNC-PARSE-025
      Add_Routine
        (T,
         (Test_AC1_Long_Repeat_Is_Usage_Error'Access,
          AUnit.Format ("025-AC1: --name a --name b -> repeat error '--name'")));
      Add_Routine
        (T, (Test_AC2_Short_Repeat_Is_Usage_Error'Access, AUnit.Format ("025-AC2: -n a -n b -> repeat error '-n'")));
      Add_Routine
        (T,
         (Test_AC3_Mixed_Spellings_Report_Second'Access,
          AUnit.Format ("025-AC3: mixed spellings report the second spelling")));
      Add_Routine
        (T,
         (Test_AC4_Single_Flag_Repeat_Is_Usage_Error'Access,
          AUnit.Format ("025-AC4: repeated Single flag (--verbose, -vv)")));
      Add_Routine
        (T,
         (Test_AC5_Single_Negated_Repeat_Is_Usage_Error'Access,
          AUnit.Format ("025-AC5: --color --no-color on Single -> '--no-color'")));
      Add_Routine
        (T,
         (Test_AC5_AC17_Last_Wins_Flag_Last_Spelling_Decides'Access,
          AUnit.Format ("025-AC5/AC17: Last_Wins flag, last spelling decides")));
      Add_Routine
        (T,
         (Test_AC6_Inherited_Option_Counts_Twice'Access,
          AUnit.Format ("025-AC6: inherited option at two levels, three policies")));
      Add_Routine
        (T,
         (Test_AC7_Repeatable_Exactly_One_Not_Greedy'Access,
          AUnit.Format ("025-AC7: Repeatable arity 1 is not greedy")));
      Add_Routine
        (T, (Test_AC8_Last_Wins_Replaces_All_Values'Access, AUnit.Format ("025-AC8: Last_Wins replaces all values")));
      Add_Routine
        (T,
         (Test_AC9_Environment_Is_Not_An_Occurrence'Access,
          AUnit.Format ("025-AC9: env is not an occurrence, CLI replaces it")));
      Add_Routine
        (T,
         (Test_AC10_Root_Default_Last_Wins'Access,
          AUnit.Format ("025-AC10: root default Last_Wins; explicit Single still errors")));
      Add_Routine
        (T, (Test_AC11_Help_Wins_Over_Repeat'Access, AUnit.Format ("025-AC11: --help wins over the repeat error")));
      Add_Routine
        (T,
         (Test_AC12_Repeatable_Variadic_Occurrences_Accumulate'Access,
          AUnit.Format ("025-AC12: Repeatable 1+ occurrences accumulate")));
      Add_Routine
        (T, (Test_AC13_Counting_Flag'Access, AUnit.Format ("025-AC13: -vvv counts 3 (Repeatable) / 1 (Last_Wins)")));
      Add_Routine
        (T,
         (Test_AC14_Repeat_Msgid_Routed_Through_Callback'Access,
          AUnit.Format ("025-AC14: repeat msgid goes through the callback")));
      Add_Routine
        (T,
         (Test_AC15_Surplus_Reported_First'Access,
          AUnit.Format ("025-AC15: surplus positional reported before the repeat")));
      Add_Routine
        (T,
         (Test_AC16_Negation_Resets_Repeatable_Count'Access,
          AUnit.Format ("025-AC16: --no-x resets a Repeatable count")));
      Add_Routine
        (T, (Test_AC18_Single_Flag_Lone_Spellings'Access, AUnit.Format ("025-AC18: Single flag lone spellings")));
      Add_Routine
        (T,
         (Test_AC19_Distinct_Declarations_Not_A_Repeat'Access,
          AUnit.Format ("025-AC19: distinct declarations at two levels")));
      Add_Routine
        (T,
         (Test_Repeatable_Mixed_Spellings_Accumulate'Access,
          AUnit.Format ("025: every spelling is an occurrence of the same option")));
      Add_Routine
        (T,
         (Test_Single_Occurrence_Accepted'Access,
          AUnit.Format ("025: one occurrence under the default policy is accepted")));
      --  Completion
      Add_Routine
        (T,
         (Test_Completion_Single_Not_Resuggested'Access,
          AUnit.Format ("SHELL-014: used Single option not re-suggested")));
      Add_Routine
        (T,
         (Test_Completion_Repeatable_And_Last_Wins_Resuggested'Access,
          AUnit.Format ("SHELL-014: used Repeatable / Last_Wins option re-suggested")));
      Add_Routine
        (T,
         (Test_Completion_Root_Default_Policy'Access,
          AUnit.Format ("SHELL-014: Root_Default resolved against Default_Policy")));
      Add_Routine
        (T,
         (Test_Completion_Without_Lookup_Uses_Default_Policy'Access,
          AUnit.Format ("SHELL-014: without lookup, Default_Policy decides")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Occurrence_Policy_Test));
      return Result;
   end Suite;

end Aclida_Occurrence_Policy_Tests;
