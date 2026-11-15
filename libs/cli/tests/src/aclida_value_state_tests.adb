-------------------------------------------------------------------------------
--  Aclida_Value_State_Tests - Occurrence state and value source matrix (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Value_State_Tests is

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package VP renames Aclida.CLI.Value_Providers;
   package VS renames Aclida.CLI.Value_Source;
   package VST renames Aclida.CLI.Value_State;

   type Level_Value is range 0 .. 9;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Level_Value);

   use type Root.Exit_Code;
   use type VS.Value_Source;
   use type VST.Value_State;

   function "+" (S : String) return String_Type renames To_String_Type;

   ENV_OPT   : constant String := "APP_OPT";
   ENV_LEVEL : constant String := "APP_LEVEL";
   ENV_FLAG  : constant String := "APP_VERBOSE";

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  A provider that binds --opt (long name "opt") to "from-provider".
   type Fixed_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Fixed_Provider) return String_Type
   is (To_String_Type ("fixed"));

   overriding
   function Lookup (Self : Fixed_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Lookup (Self : Fixed_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result is
      pragma Unreferenced (Self, Path);
   begin
      if Long_Name = To_String_Type ("opt") then
         return VP.Make_Found (To_String_Type ("from-provider"));
      end if;
      return VP.Make_Absent;
   end Lookup;

   function Str_Values (First : String) return String_Args.Value_Vector is
      V : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
   begin
      String_Args.Value_Vectors.Append (V, +First);
      return V;
   end Str_Values;

   --  --opt, no implicit value, no default, the given policy.
   function Plain (Policy : Occ.Occurrence_Declaration := Occ.Root_Default) return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"opt", Description => +"opt", Occurrences => Policy));

   --  A provider that answers Found with no value for --opt (ADR-0043 D18).
   type Empty_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Empty_Provider) return String_Type
   is (To_String_Type ("empty"));

   overriding
   function Lookup (Self : Empty_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Lookup (Self : Empty_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result is
      pragma Unreferenced (Self, Path);
   begin
      if Long_Name = To_String_Type ("opt") then
         return VP.Make_Found (VP.Empty_Values);
      end if;
      return VP.Make_Absent;
   end Lookup;

   --  --opt with the default "d", repeatable (no arity check on the source).
   function Repeatable_With_Default return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => +"opt", Description => +"opt", Default => +"d", Occurrences => Occ.Repeatable));

   --  --opt with the default "d" and no implicit value.
   function With_Default return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"opt", Description => +"opt", Default => +"d"));

   --  --opt with the implicit value "i" (a bare occurrence binds it).
   function With_Implicit return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => +"opt", Description => +"opt", Implicit_Values => Str_Values ("i")));

   --  --opt with the implicit value "i" and the default "d".
   function With_Implicit_And_Default return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => +"opt", Description => +"opt", Implicit_Value => +"i", Default => +"d"));

   --  --opt with the implicit value "i" under Last_Wins.
   function With_Implicit_Last_Wins return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => +"opt", Description => +"opt", Implicit_Value => +"i", Occurrences => Occ.Last_Wins));

   --  --opt taking one or more words (continuation values), repeatable.
   function Many_Words return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => +"opt", Description => +"opt", Arity_In => Ari.One_Plus, Occurrences => Occ.Repeatable));

   --  The argument vector of a line, plus one explicit empty argument at the end.
   function Argv_With_Empty (Line : String) return Str_Vec.Vector is
      V : Str_Vec.Vector := Argv (Line);
   begin
      Str_Vec.Append (V, To_String_Type (""));
      return V;
   end Argv_With_Empty;

   --  The contract of ADR-0043 (section 4, A1) on one argument handle.
   procedure Assert_Contract (Arg : Args.Argument_Access; Label : String) is
      Source : constant VS.Value_Source := Args.Get_Value_Source (Arg);
      State  : constant VST.Value_State := Args.State (Arg);
   begin
      Assert (State = VST.Absent or else Source = VS.CLI, Label & ": State /= Absent implies Source = CLI");
      Assert
        (not (Arg.Is_Set and then Source = VS.CLI) or else State /= VST.Absent,
         Label & ": a bound CLI value implies a counted occurrence");
      Assert
        (not (Arg.Is_Set and then State = VST.Absent)
         or else Source in VS.Environment | VS.Configuration_Provider | VS.Default,
         Label & ": an uncounted bound value comes from a lower source");
      Assert (not Arg.Is_Set or else Source /= VS.Unset, Label & ": Is_Set implies Source /= Unset");
      Assert (Source /= VS.Unset or else not Arg.Is_Set, Label & ": Source Unset implies not Is_Set");
   end Assert_Contract;

   procedure Assert_Option
     (Arg : Args.Argument_Access; State : VST.Value_State; Source : VS.Value_Source; Label : String) is
   begin
      Assert (Args.State (Arg) = State, Label & ": state must be " & State'Image & ", got " & Args.State (Arg)'Image);
      Assert
        (Args.Get_Value_Source (Arg) = Source,
         Label & ": source must be " & Source'Image & ", got " & Args.Get_Value_Source (Arg)'Image);
      Assert_Contract (Arg, Label);
   end Assert_Option;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Value_State_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_State_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Value_State_Test);
   overriding
   procedure Set_Up (T : in out Value_State_Test);
   overriding
   procedure Tear_Down (T : in out Value_State_Test);

   overriding
   function Name (T : Value_State_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Occurrence state and value source matrix (ADR-0043 L3)");
   end Name;

   procedure Clear_All is
   begin
      Clear_Env (ENV_OPT);
      Clear_Env (ENV_LEVEL);
      Clear_Env (ENV_FLAG);
   end Clear_All;

   overriding
   procedure Set_Up (T : in out Value_State_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_All;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Value_State_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_All;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Rows 1-3: no command-line occurrence (State Absent)
   ---------------------------------------------------------------------------

   --  Row 1: Absent x Environment.
   --  @relation(FUNC-SHELL-002-C)
   procedure Test_Row01_Absent_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_18_env_prefix_binding.1 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := Plain;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Opt);
      Set_Env (ENV_OPT, "e");
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "row 1: the run must succeed");
      Assert_Option (Opt, VST.Absent, VS.Environment, "row 1");
      Assert (Opt.Is_Set, "row 1: the environment value is bound");
      Assert (Values_Image (Opt) = "e", "row 1: the value is 'e', got '" & Values_Image (Opt) & "'");
   end Test_Row01_Absent_Environment;

   --  Row 2: Absent x Default.
   --  @relation(FUNC-ENV-004)
   procedure Test_Row02_Absent_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.47 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := With_Default;
   begin
      Root.Add_Option (App, Opt);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "row 2: the run must succeed");
      Assert_Option (Opt, VST.Absent, VS.Default, "row 2");
      Assert (Values_Image (Opt) = "d", "row 2: the value is the default 'd', got '" & Values_Image (Opt) & "'");
   end Test_Row02_Absent_Default;

   --  Row 3: Absent x Configuration_Provider.
   --  @relation(FUNC-SHELL-003-B)
   procedure Test_Row03_Absent_Configuration_Provider (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_20_shell.3
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Opt      : constant Args.Argument_Access := Plain;
      Provider : aliased Fixed_Provider;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, Provider'Unchecked_Access);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "row 3: the run must succeed");
      Assert_Option (Opt, VST.Absent, VS.Configuration_Provider, "row 3");
      Assert
        (Values_Image (Opt) = "from-provider", "row 3: the provider value is bound, got '" & Values_Image (Opt) & "'");
   end Test_Row03_Absent_Configuration_Provider;

   --  Row 3b: a provider answer with no value leaves the source Unset (ADR-0043 D18),
   --  so the declared default applies.
   --  @relation(FUNC-SHELL-003-F)
   procedure Test_Row03b_Provider_Found_Without_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_20_shell.3 llr_8_parse.47
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Opt      : constant Args.Argument_Access := Repeatable_With_Default;
      Provider : aliased Empty_Provider;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, Provider'Unchecked_Access);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "row 3b: the run must succeed");
      Assert_Option (Opt, VST.Absent, VS.Default, "row 3b");
      Assert (Values_Image (Opt) = "d", "row 3b: the default 'd' is bound, got '" & Values_Image (Opt) & "'");
   end Test_Row03b_Provider_Found_Without_Value;

   ---------------------------------------------------------------------------
   --  Rows 4-8: a bare occurrence (D8, D10, D12)
   ---------------------------------------------------------------------------

   --  Row 4: Bare with implicit value x CLI.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Row04_Bare_Implicit_Cli (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.45 llr_8_parse.46 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := With_Implicit;
   begin
      Root.Add_Option (App, Opt);
      Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "row 4: the run must succeed");
      Assert_Option (Opt, VST.Bare, VS.CLI, "row 4");
      Assert (Opt.Is_Set, "row 4: the implicit value is bound");
      Assert (Values_Image (Opt) = "i", "row 4: the implicit value 'i', got '" & Values_Image (Opt) & "'");
   end Test_Row04_Bare_Implicit_Cli;

   --  Row 5: Bare with implicit value x Environment: the environment is blocked.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-SHELL-002-C)
   procedure Test_Row05_Bare_Implicit_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.45 llr_8_parse.46 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := With_Implicit;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Opt);
      Set_Env (ENV_OPT, "e");
      Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "row 5: the run must succeed");
      Assert_Option (Opt, VST.Bare, VS.CLI, "row 5");
      Assert (Values_Image (Opt) = "i", "row 5: the environment is not applied, got '" & Values_Image (Opt) & "'");
   end Test_Row05_Bare_Implicit_Environment;

   --  Row 8: Bare with implicit value x Default: the declared default is blocked (D12).
   --  (Rows 6 and 7, and the bare-without-implicit default case, are not
   --  declarable: an optional-value option needs at least one implicit value,
   --  Option_Arity minimum >= 1, aclida-cli-arity.ads:225, and the factory
   --  checks the implicit count against the arity, aclida-cli-types-constrained-strings.ads:755.)
   --  @relation(FUNC-PARSE-029) @relation(FUNC-ENV-004)
   procedure Test_Row08_Bare_Implicit_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.46 llr_8_parse.47 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := With_Implicit_And_Default;
   begin
      Root.Add_Option (App, Opt);
      Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "row 8: the run must succeed");
      Assert_Option (Opt, VST.Bare, VS.CLI, "row 8");
      Assert (Values_Image (Opt) = "i", "row 8: the implicit value 'i' is bound, got '" & Values_Image (Opt) & "'");
   end Test_Row08_Bare_Implicit_Default;

   ---------------------------------------------------------------------------
   --  Rows 9-10: explicit empty and given values
   ---------------------------------------------------------------------------

   --  Row 9: Empty x CLI, and Empty x Environment (CLI wins).
   --  @relation(FUNC-PARSE-030)
   procedure Test_Row09_Empty_Cli_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := Plain;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Opt);
      Set_Env (ENV_OPT, "e");
      Assert (Root.Run (App, Argv ("--opt=")) = Root.Exit_Success, "row 9: the run must succeed");
      Assert_Option (Opt, VST.Empty, VS.CLI, "row 9");
      Assert
        (Values_Image (Opt) = "", "row 9: the empty value wins over the environment, got '" & Values_Image (Opt) & "'");
   end Test_Row09_Empty_Cli_And_Environment;

   --  Row 10: Given x CLI, Given x Environment (CLI wins), Given x Default (not applied).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-ENV-004)
   procedure Test_Row10_Given_Cli_Environment_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_20_shell.3 llr_8_parse.47
      pragma Unreferenced (T);
      App_Env : constant Root.Root_Command_Access := New_App;
      Opt_Env : constant Args.Argument_Access := Plain;
      App_Def : constant Root.Root_Command_Access := New_App;
      Opt_Def : constant Args.Argument_Access := With_Default;
   begin
      Root.Set_Env_Prefix (App_Env, +ENV_PREFIX);
      Root.Add_Option (App_Env, Opt_Env);
      Set_Env (ENV_OPT, "e");
      Assert (Root.Run (App_Env, Argv ("--opt v")) = Root.Exit_Success, "row 10: the run must succeed");
      Assert_Option (Opt_Env, VST.Given, VS.CLI, "row 10: given over environment");
      Assert (Values_Image (Opt_Env) = "v", "row 10: the CLI value 'v' wins, got '" & Values_Image (Opt_Env) & "'");

      Clear_All;
      Root.Add_Option (App_Def, Opt_Def);
      Assert (Root.Run (App_Def, Argv ("--opt v")) = Root.Exit_Success, "row 10: the default run must succeed");
      Assert_Option (Opt_Def, VST.Given, VS.CLI, "row 10: given over default");
      Assert (Values_Image (Opt_Def) = "v", "row 10: the default is not applied, got '" & Values_Image (Opt_Def) & "'");
   end Test_Row10_Given_Cli_Environment_Default;

   ---------------------------------------------------------------------------
   --  Row 11: Last_Wins
   ---------------------------------------------------------------------------

   --  Row 11: the last occurrence decides the state and the source.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-029)
   procedure Test_Row11_Last_Wins_States (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.34 llr_8_parse.46 llr_20_shell.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := With_Implicit_Last_Wins;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Opt);
      Set_Env (ENV_OPT, "e");

      --  D8, D12: a bare last occurrence replaces the earlier value with the
      --  implicit value, and the environment is blocked
      Assert (Root.Run (App, Argv ("--opt=a --opt")) = Root.Exit_Success, "row 11a: the run must succeed");
      Assert_Option (Opt, VST.Bare, VS.CLI, "row 11a");
      Assert (Values_Image (Opt) = "i", "row 11a: the implicit value replaces 'a', got '" & Values_Image (Opt) & "'");

      Assert (Root.Run (App, Argv ("--opt=a --opt=")) = Root.Exit_Success, "row 11b: the run must succeed");
      Assert_Option (Opt, VST.Empty, VS.CLI, "row 11b");

      Assert (Root.Run (App, Argv ("--opt= --opt=a")) = Root.Exit_Success, "row 11c: the run must succeed");
      Assert_Option (Opt, VST.Given, VS.CLI, "row 11c");
      Assert (Values_Image (Opt) = "a", "row 11c: the last value 'a', got '" & Values_Image (Opt) & "'");
   end Test_Row11_Last_Wins_States;

   ---------------------------------------------------------------------------
   --  Row 12: Repeatable (first occurrence) and continuation values
   ---------------------------------------------------------------------------

   --  Row 12: the first occurrence decides; continuation values do not change it.
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-015)
   procedure Test_Row12_Repeatable_First_Wins_And_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_8_parse.34 llr_20_shell.3
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Opt  : constant Args.Argument_Access := Plain (Occ.Repeatable);
      Many : constant Args.Argument_Access := Many_Words;
      App2 : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, Opt);
      Assert (Root.Run (App, Argv ("--opt= --opt v")) = Root.Exit_Success, "row 12a: the run must succeed");
      Assert_Option (Opt, VST.Empty, VS.CLI, "row 12a: the first occurrence is empty");
      Assert
        (String_Args.Value_Count (Opt) = 2,
         "row 12a: both occurrences bind values, got" & String_Args.Value_Count (Opt)'Image);

      Root.Add_Option (App2, Many);
      Assert (Root.Run (App2, Argv ("--opt a b")) = Root.Exit_Success, "row 12b: the run must succeed");
      Assert_Option (Many, VST.Given, VS.CLI, "row 12b: continuation keeps Given");
      Assert (String_Args.Value_Count (Many) = 2, "row 12b: two values, got" & String_Args.Value_Count (Many)'Image);
   end Test_Row12_Repeatable_First_Wins_And_Continuation;

   ---------------------------------------------------------------------------
   --  Row 13: a failing environment conversion stamps no source
   ---------------------------------------------------------------------------

   --  Row 13: the source is stamped only when a value is stored.
   --  @relation(FUNC-ENV-004)
   procedure Test_Row13_Failing_Environment_Conversion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_17_env.4
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Level : constant Args.Argument_Access := Int_Args.Create_Environment_Variable (Name => +ENV_LEVEL);
   begin
      Root.Add_Environment_Variable (App, Level);
      Set_Env (ENV_LEVEL, "abc");
      Assert (Root.Run (App, Argv ("")) /= Root.Exit_Success, "row 13: a rejected environment value fails the run");
      Assert
        (Args.Get_Value_Source (Level) = VS.Unset,
         "row 13: the source is Unset, got " & Args.Get_Value_Source (Level)'Image);
      Assert (not Level.Is_Set, "row 13: nothing is bound");
   end Test_Row13_Failing_Environment_Conversion;

   --  Row 13b (ADR-0043 D19): a delimiter-split environment value whose second
   --  field fails.  The first field is stored, so the source is Environment; the
   --  run reports the conversion error and the lower sources do not apply.
   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Row13b_Env_Split_Partly_Stored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_17_env.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Lvl : constant Args.Argument_Access :=
        Int_Args.Create_Option
          (Long_Name   => +"level",
           Description => +"level",
           Arity_In    => Ari.One_Plus,
           Delimiters  => Args.To_Delimiter_Set (","));
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Lvl);
      Set_Env (ENV_LEVEL, "3,abc");
      Assert (Root.Run (App, Argv ("")) /= Root.Exit_Success, "row 13b: the failing second field fails the run");
      Assert (Lvl.Is_Set, "row 13b: the stored first field binds the option");
      Assert
        (Int_Args.Value_Count (Lvl) = 1,
         "row 13b: one value is stored, got" & Int_Args.Value_Count (Lvl)'Image);
      Assert_Option (Lvl, VST.Absent, VS.Environment, "row 13b");
   end Test_Row13b_Env_Split_Partly_Stored;

   ---------------------------------------------------------------------------
   --  Row 14: flags (Given | Absent)
   ---------------------------------------------------------------------------

   --  Row 14: flags, either spelling is Given; environment and default are Absent.
   --  @relation(FUNC-PARSE-010) @relation(FUNC-SHELL-002-C)
   procedure Test_Row14_Flags (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_4_handler_captured_arg_access.7 llr_20_shell.3
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'v', Description => +"verbose");
      Handle  : constant Args.Argument_Access := Args.Argument_Access (Verbose);
      App_Env : constant Root.Root_Command_Access := New_App;
      Env_Fl  : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'v', Description => +"verbose");
      Env_H   : constant Args.Argument_Access := Args.Argument_Access (Env_Fl);
      App_Def : constant Root.Root_Command_Access := New_App;
      Def_Fl  : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'v', Description => +"verbose", Default_Value => True);
      Def_H   : constant Args.Argument_Access := Args.Argument_Access (Def_Fl);
   begin
      Root.Add_Flag (App, Verbose);
      Assert (Root.Run (App, Argv ("--verbose")) = Root.Exit_Success, "row 14a: the run must succeed");
      Assert (Args.State (Verbose) = VST.Given, "row 14a: --verbose is Given");
      Assert_Option (Handle, VST.Given, VS.CLI, "row 14a");

      Assert (Root.Run (App, Argv ("--no-verbose")) = Root.Exit_Success, "row 14b: the run must succeed");
      Assert (Args.State (Verbose) = VST.Given, "row 14b: --no-verbose is Given too");
      Assert (not Args.Get_Flag (Verbose), "row 14b: the flag is False");

      --  ADR-0043 D17: every flag carries a declared default (False unless
      --  declared True); absent, it takes the Default source with no value.
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "row 14f: the run must succeed");
      Assert_Option (Handle, VST.Absent, VS.Default, "row 14f: an absent flag takes the default source");
      Assert (not Handle.Is_Set, "row 14f: the default binds no value");

      Root.Set_Env_Prefix (App_Env, +ENV_PREFIX);
      Root.Add_Flag (App_Env, Env_Fl);
      Set_Env (ENV_FLAG, "1");
      Assert (Root.Run (App_Env, Argv ("")) = Root.Exit_Success, "row 14c: the run must succeed");
      Assert (Args.State (Env_Fl) = VST.Absent, "row 14c: an environment flag is Absent");
      Assert_Option (Env_H, VST.Absent, VS.Environment, "row 14c");
      Clear_All;

      Root.Add_Flag (App_Def, Def_Fl);
      --  Regression (ADR-0043 D9): a negated repeat resets the flag, and the
      --  state of a repeatable flag must still be Given.
      --@covers llr_4_handler_captured_arg_access.6
      declare
         Rep     : constant Args.Flag_Access :=
           Args.New_Flag
             (Long_Name => +"quiet", Short_Name => 'q', Description => +"quiet", Occurrences => Occ.Repeatable);
         App_Rep : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Flag (App_Rep, Rep);
         Assert (Root.Run (App_Rep, Argv ("--quiet --no-quiet")) = Root.Exit_Success, "row 14e: the run must succeed");
         Assert (Args.State (Rep) = VST.Given, "row 14e: a repeatable flag with a negated repeat stays Given");
         Assert_Option (Args.Argument_Access (Rep), VST.Given, VS.CLI, "row 14e");
      end;

      --  ADR-0043 D17: an absent flag with a declared True default reports
      --  Default; Get_Flag reads the default and no value is bound.
      Assert (Root.Run (App_Def, Argv ("")) = Root.Exit_Success, "row 14d: the run must succeed");
      Assert (Args.State (Def_Fl) = VST.Absent, "row 14d: a default flag is Absent");
      Assert_Option (Def_H, VST.Absent, VS.Default, "row 14d");
      Assert (Args.Get_Flag (Def_Fl), "row 14d: Get_Flag reads the declared True default");
      Assert (not Def_H.Is_Set, "row 14d: the default binds no value");
   end Test_Row14_Flags;

   ---------------------------------------------------------------------------
   --  Row 15: positionals (Given | Empty | Absent; never Bare)
   ---------------------------------------------------------------------------

   --  Row 15: a supplied positional is Given or Empty; a missing one is Absent.
   --  @relation(FUNC-HCAA-002)
   procedure Test_Row15_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.6 llr_20_shell.3
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Pos   : constant Args.Argument_Access := New_Pos ("file");
      Many  : constant Args.Argument_Access := New_Variadic_Pos ("files");
      App2  : constant Root.Root_Command_Access := New_App;
      Argv2 : Str_Vec.Vector := Argv ("a");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Pos);
      Assert (Root.Run (App, Argv ("v")) = Root.Exit_Success, "row 15a: the run must succeed");
      Assert_Option (Pos, VST.Given, VS.CLI, "row 15a");
      Assert (Pos.Is_Set, "row 15a: the positional is bound");

      Assert (Root.Run (App, Argv_With_Empty ("")) = Root.Exit_Success, "row 15b: the run must succeed");
      Assert_Option (Pos, VST.Empty, VS.CLI, "row 15b");

      --  Not supplied: the next run resets the state; no default, so Unset
      Assert (Root.Run (App, Argv ("")) /= Root.Exit_Success, "row 15c: a missing required positional fails the run");
      Assert_Option (Pos, VST.Absent, VS.Unset, "row 15c");

      Root.Set_Direct_Mode (App2);
      Root.Add_Argument (App2, Many);
      Str_Vec.Append (Argv2, To_String_Type (""));
      Assert (Root.Run (App2, Argv2) = Root.Exit_Success, "row 15d: the run must succeed");
      Assert_Option (Many, VST.Given, VS.CLI, "row 15d: the first value decides");
   end Test_Row15_Positionals;

   overriding
   procedure Register_Tests (T : in out Value_State_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Row01_Absent_Environment'Access, "row 1: Absent x Environment");
      Register_Routine (T, Test_Row02_Absent_Default'Access, "row 2: Absent x Default");
      Register_Routine (T, Test_Row03_Absent_Configuration_Provider'Access, "row 3: Absent x Configuration_Provider");
      Register_Routine
        (T, Test_Row03b_Provider_Found_Without_Value'Access, "row 3b: provider Found without value keeps the default");
      Register_Routine (T, Test_Row04_Bare_Implicit_Cli'Access, "row 4: Bare with implicit x CLI");
      Register_Routine (T, Test_Row05_Bare_Implicit_Environment'Access, "row 5: Bare with implicit x Environment");
      Register_Routine (T, Test_Row08_Bare_Implicit_Default'Access, "row 8: Bare with implicit x Default");
      Register_Routine (T, Test_Row09_Empty_Cli_And_Environment'Access, "row 9: Empty x CLI and Environment");
      Register_Routine
        (T, Test_Row10_Given_Cli_Environment_Default'Access, "row 10: Given x CLI, Environment, Default");
      Register_Routine (T, Test_Row11_Last_Wins_States'Access, "row 11: Last_Wins");
      Register_Routine
        (T, Test_Row12_Repeatable_First_Wins_And_Continuation'Access, "row 12: Repeatable and continuation");
      Register_Routine (T, Test_Row13_Failing_Environment_Conversion'Access, "row 13: failing environment conversion");
      Register_Routine
        (T, Test_Row13b_Env_Split_Partly_Stored'Access, "row 13b: split environment value partly stored");
      Register_Routine (T, Test_Row14_Flags'Access, "row 14: flags");
      Register_Routine (T, Test_Row15_Positionals'Access, "row 15: positionals");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_State_Test));
      return Result;
   end Suite;

end Aclida_Value_State_Tests;
