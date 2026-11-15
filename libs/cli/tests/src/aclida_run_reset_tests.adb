-------------------------------------------------------------------------------
--  Aclida_Run_Reset_Tests - Per-run state reset of a Root_Command (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-CMD-011) @relation(FUNC-PARSE-026) @relation(FUNC-SHELL-002-C)

with Ada.Assertions;
with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Value_Source;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Run_Reset_Tests is

   package Integ renames Aclida_Integration_Support;
   package Occ renames Aclida.CLI.Occurrences;
   package Par renames Aclida.CLI.Parsing.Parser;
   package VS renames Aclida.CLI.Value_Source;

   use type Args.Flag_Access;
   use type Root.Exit_Code;
   use type VS.Value_Source;

   function "+" (S : String) return String_Type renames To_String_Type;

   ENV_NAME  : constant String := "APP_NAME";
   ENV_TOKEN : constant String := "APP_RESET_TOKEN";

   --  --name / -n, arity exactly 1, optional.
   function New_Name return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"name", Short_Name => 'n', Description => +"A name"));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Run_Reset_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Run_Reset_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Run_Reset_Test);
   overriding
   procedure Set_Up (T : in out Run_Reset_Test);
   overriding
   procedure Tear_Down (T : in out Run_Reset_Test);

   overriding
   function Name (T : Run_Reset_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Per-run state reset: two runs on one root (KI-009)");
   end Name;

   overriding
   procedure Set_Up (T : in out Run_Reset_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_Env (ENV_NAME);
      Clear_Env (ENV_TOKEN);
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Run_Reset_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_Env (ENV_NAME);
      Clear_Env (ENV_TOKEN);
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  A Required option supplied in run 1 and missing in run 2 is reported
   --  in run 2.
   --  @relation(FUNC-CMD-011) @relation(FUNC-PARSE-026)
   procedure Test_Required_Option_Missing_In_Second_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.37 llr_8_parse.38
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"output", Description => +"Output", Required => True);
   begin
      Root.Add_Option (App, Opt);

      Assert (Root.Run (App, Argv ("--output a")) = Root.Exit_Success, "run 1: --output a must succeed");
      Assert (Required_Calls = 0, "run 1: no required-option error");

      Reset_Spies;
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Usage_Error, "run 2: a missing --output is a usage error");
      Assert (Required_Calls = 1, "run 2: the required-option error must be reported, got" & Required_Calls'Image);
      Assert (No_Handler_Ran, "run 2: no handler may run");
   end Test_Required_Option_Missing_In_Second_Run;

   --  An option value and its Value_Source do not survive into the next run.
   --  @relation(FUNC-CMD-011) @relation(FUNC-SHELL-002-C)
   procedure Test_Option_Value_And_Source_Cleared (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: per-run reset of an option value and its value source is not governed by a test-verified LLR
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Name;
   begin
      Root.Add_Option (App, Opt);

      Assert (Root.Run (App, Argv ("--name a")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Values_Image (Opt) = "a", "run 1: --name is 'a', got '" & Values_Image (Opt) & "'");
      Assert (Args.Get_Value_Source (Opt) = VS.CLI, "run 1: the source is CLI");

      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 2 must succeed");
      Assert (not Opt.Is_Set, "run 2: --name must be unset, got '" & Values_Image (Opt) & "'");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Unset,
         "run 2: the source must be Unset, got " & Args.Get_Value_Source (Opt)'Image);

      Assert (Root.Run (App, Argv ("--name b")) = Root.Exit_Success, "run 3 must succeed");
      Assert (Values_Image (Opt) = "b", "run 3: only 'b' is bound, got '" & Values_Image (Opt) & "'");
   end Test_Option_Value_And_Source_Cleared;

   --  A value read from the environment in run 1 is gone in run 2 once the
   --  variable is unset.
   --  @relation(FUNC-CMD-011) @relation(FUNC-SHELL-002-C)
   procedure Test_Environment_Value_Cleared (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: per-run reset of an environment-sourced value is not governed by a test-verified LLR
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Name;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Opt);

      Set_Env (ENV_NAME, "e");
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Values_Image (Opt) = "e", "run 1: --name comes from APP_NAME, got '" & Values_Image (Opt) & "'");
      Assert (Args.Get_Value_Source (Opt) = VS.Environment, "run 1: the source is Environment");

      Clear_Env (ENV_NAME);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 2 must succeed");
      Assert (not Opt.Is_Set, "run 2: --name must be unset, got '" & Values_Image (Opt) & "'");
      Assert (Args.Get_Value_Source (Opt) = VS.Unset, "run 2: the source must be Unset");
   end Test_Environment_Value_Cleared;

   --  A standalone environment variable entity is cleared too.
   --  @relation(FUNC-CMD-011) @relation(FUNC-ENV-013)
   procedure Test_Standalone_Environment_Entity_Cleared (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.26 llr_17_env.27
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Token : constant Args.Argument_Access := String_Args.Create_Environment_Variable (Name => +ENV_TOKEN);
   begin
      Root.Add_Environment_Variable (App, Token);

      Set_Env (ENV_TOKEN, "secret");
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Token.Is_Set, "run 1: the entity is bound from the environment");

      Clear_Env (ENV_TOKEN);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 2 must succeed");
      Assert (not Token.Is_Set, "run 2: the entity must be unset");
      Assert (Args.Get_Value_Source (Token) = VS.Unset, "run 2: the source must be Unset");
   end Test_Standalone_Environment_Entity_Cleared;

   --  A declared default is declaration data: it survives the per-run reset
   --  (the IR dump, run after the reset, still shows it).
   --  @relation(FUNC-CMD-011) @relation(FUNC-ENV-004)
   procedure Test_Declared_Default_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.4
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Mirror : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => +ENV_TOKEN, Default => +"dflt");
   begin
      Root.Add_Environment_Variable (App, Mirror);
      for Run_Number in 1 .. 2 loop
         Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run" & Run_Number'Image & " must succeed");
         Assert (Mirror.Default_Count = 1, "run" & Run_Number'Image & ": the declared default is kept");
         Assert
           (To_Latin_1 (Mirror.Get_Default_Value_As_String) = "dflt",
            "run" & Run_Number'Image & ": the default is still 'dflt'");
         --  FUNC-ENV-004: an unset variable with a default records the
         --  Default source and reads as set (KI-028).
         Assert
           (Args.Get_Value_Source (Mirror) = VS.Default,
            "run" & Run_Number'Image & ": the source is Default, got " & Args.Get_Value_Source (Mirror)'Image);
         Assert (Mirror.Is_Set, "run" & Run_Number'Image & ": the entity reads as set from its default");
      end loop;
   end Test_Declared_Default_Kept;

   --  Flag counts and values restart from zero on every run.
   --  @relation(FUNC-CMD-011) @relation(FUNC-PARSE-025)
   procedure Test_Flag_Count_And_Value_Cleared (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.35
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name => +"verbose", Short_Name => 'v', Description => +"Verbosity", Occurrences => Occ.Repeatable);
      Handle  : constant Args.Argument_Access := Args.Argument_Access (Verbose);
   begin
      Root.Add_Flag (App, Verbose);

      Assert (Root.Run (App, Argv ("-vv")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Args.Get_Flag_Count (Verbose) = 2, "run 1: -vv counts 2");

      Assert (Root.Run (App, Argv ("-v")) = Root.Exit_Success, "run 2 must succeed");
      Assert (Args.Get_Flag_Count (Verbose) = 1, "run 2: -v counts 1, got" & Args.Get_Flag_Count (Verbose)'Image);

      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 3 must succeed");
      Assert (Args.Get_Flag_Count (Verbose) = 0, "run 3: no occurrence counts 0");
      Assert (not Handle.Is_Set, "run 3: the flag must be unset");
      --  ADR-0043 D17: an absent flag takes the Default source
      Assert (Args.Get_Value_Source (Handle) = VS.Default, "run 3: the source must be Default");
   end Test_Flag_Count_And_Value_Cleared;

   --  Positional values do not accumulate across runs.
   --  @relation(FUNC-CMD-011)
   procedure Test_Positional_Values_Cleared (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: per-run reset of positional values is not governed by a test-verified LLR
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Files : constant Args.Argument_Access := New_Variadic_Pos ("files");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Files);

      Assert (Root.Run (App, Argv ("a b")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Values_Image (Files) = "a, b", "run 1: files are 'a, b', got '" & Values_Image (Files) & "'");

      Assert (Root.Run (App, Argv ("c")) = Root.Exit_Success, "run 2 must succeed");
      Assert (Values_Image (Files) = "c", "run 2: files are 'c', got '" & Values_Image (Files) & "'");

      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 3 must succeed");
      Assert (Values_Image (Files) = "", "run 3: no file, got '" & Values_Image (Files) & "'");
   end Test_Positional_Values_Cleared;

   --  P2(a) W5-Q1 (llr_1_cmd.6, llr_1_cmd.13, llr_1_cmd.14, llr_12_help.30):
   --  a root without sub-commands of its own never registers the built-in
   --  help/version sub-commands, run after run; the words bind to the
   --  positional and the help does not list the help command.
   procedure Test_Lean_Root_Builtins_Every_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_1_cmd.13 llr_1_cmd.14 llr_12_help.30
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Name : constant Args.Argument_Access := New_Variadic_Pos ("name");
   begin
      Root.Clear_Translation_Function (App);
      Root.Disable_Completion (App);
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Name);
      for Run_Number in 1 .. 2 loop
         Reset_Spies;
         Assert (Root.Run (App, Argv ("version")) = Root.Exit_Success, "run" & Run_Number'Image & " must succeed");
         Assert (Root_Ran, "run" & Run_Number'Image & ": the root handler runs");
         Assert
           (Values_Image (Name) = "version",
            "run" & Run_Number'Image & ": version is a value, got " & Values_Image (Name));
         Assert
           (Root.Find_Subcommand (App, +"help") = Cmd.No_Command
            and then Root.Find_Subcommand (App, +"version") = Cmd.No_Command,
            "run" & Run_Number'Image & ": no built-in help/version sub-command");
         Reset_Spies;
         declare
            Help_Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
         begin
            Assert
              (Help_Run.Code = Root.Exit_Success and then not Root_Ran,
               "run" & Run_Number'Image & ": --help is the built-in");
            Assert
              (Ada.Strings.Fixed.Index (Help_Run.Stdout, "Display help for a command") = 0,
               "run" & Run_Number'Image & ": the help lists no help command, got [" & Help_Run.Stdout & "]");
         end;
      end loop;
   end Test_Lean_Root_Builtins_Every_Run;

   --  P2(b) W5-Q1 (llr_1_cmd.6): the registration condition is re-evaluated
   --  on every Run, so a sub-command added after a first leafless Run makes
   --  the built-ins appear, and a third Run registers each one exactly once.
   procedure Test_Builtins_Appear_After_Subcommand_Added (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_1_cmd.13 llr_1_cmd.14 llr_12_help.30
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Name   : constant Args.Argument_Access := New_Variadic_Pos ("name");
      Deploy : Cmd.Command_Id;
      Before : Natural;
   begin
      Root.Clear_Translation_Function (App);
      Root.Disable_Completion (App);
      Root.Set_Version (App, +"1.0");
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Name);

      --  Run 1: leafless, no built-in.
      Assert (Root.Run (App, Argv ("version")) = Root.Exit_Success, "run 1 must succeed");
      Assert (Values_Image (Name) = "version", "run 1: version binds, got " & Values_Image (Name));
      Assert (Root.Find_Subcommand (App, +"help") = Cmd.No_Command, "run 1: no built-in help sub-command");

      --  The application now declares its own sub-command.
      Deploy := Add_Sub (App, "deploy", Sub_Handler'Access);
      pragma Unreferenced (Deploy);

      --  Run 2: help and version now run the built-ins.
      Reset_Spies;
      declare
         Version_Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "version");
      begin
         Assert (Version_Run.Code = Root.Exit_Success and then No_Handler_Ran, "run 2: version runs the built-in");
         Assert (Version_Run.Stdout = "app 1.0" & Integ.LF, "run 2: version text, got [" & Version_Run.Stdout & "]");
      end;
      Before := Root.Subcommand_Count (App);
      Reset_Spies;
      declare
         Help_Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "help");
      begin
         Assert (Help_Run.Code = Root.Exit_Success and then No_Handler_Ran, "run 2: help runs the built-in");
      end;

      --  Run 3: nothing is registered again.
      Reset_Spies;
      declare
         Help_Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Help_Run.Code = Root.Exit_Success, "run 3: --help succeeds");
         Assert
           (Ada.Strings.Fixed.Count (Help_Run.Stdout, "Display help for a command") = 1,
            "run 3: the help lists the help command once, got [" & Help_Run.Stdout & "]");
      end;
      Assert
        (Root.Subcommand_Count (App) = Before,
         "run 3: no built-in is registered again, got"
         & Root.Subcommand_Count (App)'Image
         & " instead of"
         & Before'Image);
   end Test_Builtins_Appear_After_Subcommand_Added;

   --  Item A (llr_8_parse.15): a sub-command declared after the first Run
   --  receives the built-in --help flag, exactly once.
   procedure Test_Subcommand_Added_After_Run_Gets_Help_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Deploy : Cmd.Command_Id;
   begin
      Root.Clear_Translation_Function (App);

      --  First Run: the tree has only the root.  Completion stays enabled:
      --  its engine reads the per-command option definitions.
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");

      --  The application declares a sub-command after that Run.
      Deploy := Add_Sub (App, "deploy", Sub_Handler'Access);
      pragma Unreferenced (Deploy);

      --  Second Run: deploy's help works and does not run the handler.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy --help");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Sub_Ran, "run 2: deploy --help prints help: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, "--help") > 0,
            "run 2: deploy's help lists --help, got [" & Run.Stdout & "]");
      end;

      --  The per-command definition is what completion and the IR read.
      Reset_Spies;
      declare
         Complete : constant Integ.Captured_Run := Integ.Run_Captured (App, "__complete -- deploy --he");
      begin
         Assert
           (Ada.Strings.Fixed.Index (Complete.Stdout, Integ.LF & "--help") > 0,
            "run 2: completion offers --help for deploy, got [" & Complete.Stdout & "]");
      end;

      --  Third Run: exactly one --help row.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy --help");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Sub_Ran, "run 3: deploy --help prints help");
         Assert
           (Ada.Strings.Fixed.Count (Run.Stdout, "--help") = 1,
            "run 3: deploy's help lists --help once, got [" & Run.Stdout & "]");
      end;
   end Test_Subcommand_Added_After_Run_Gets_Help_Flag;

   --  Follow-up D (llr_1_cmd.15): declared before the first Run, the app -h
   --  wins, the built-in falls back to -? and --help still prints help.
   procedure Test_Help_Spelling_Declared_Before_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Host : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Flag (App, Host);

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "app -h runs the handler: " & Run.Stderr);
         Assert (Args.Is_Set (Host), "app -h sets the app flag");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") = 0, "app -h prints no help");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "app --help prints help");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, "-?, --help") > 0,
            "fallback row -?, --help, got [" & Run.Stdout & "]");
      end;
   end Test_Help_Spelling_Declared_Before_Run;

   --  Follow-up D (llr_1_cmd.15): declared after a first Run, the app -h must
   --  win exactly as in the before-Run case; no stale built-in -h, one row.
   procedure Test_Help_Spelling_Declared_After_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Host : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
   begin
      Root.Clear_Translation_Function (App);

      --  Run 1: no app -h, -h prints help.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "run 1: -h prints help");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") > 0, "run 1: help text");
      end;

      Root.Add_Flag (App, Host);

      for Run_Number in 2 .. 3 loop
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
         begin
            Assert
              (Run.Code = Root.Exit_Success and then Root_Ran,
               "run" & Run_Number'Image & ": app -h runs the handler: " & Run.Stderr);
            Assert (Args.Is_Set (Host), "run" & Run_Number'Image & ": the app flag is set");
            Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") = 0, "run" & Run_Number'Image & ": no help");
         end;

         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
         begin
            Assert
              (Run.Code = Root.Exit_Success and then not Root_Ran, "run" & Run_Number'Image & ": --help prints help");
            Assert
              (Ada.Strings.Fixed.Count (Run.Stdout, "-?, --help") = 1,
               "run" & Run_Number'Image & ": one fallback help row, got [" & Run.Stdout & "]");
            Assert
              (Ada.Strings.Fixed.Index (Run.Stdout, "-h, --help") = 0,
               "run" & Run_Number'Image & ": no stale -h help row");
         end;
      end loop;
   end Test_Help_Spelling_Declared_After_Run;

   --  Follow-up D (llr_1_cmd.15): no app declaration, three Runs: -h and
   --  --help print help with one help row on each Run.
   procedure Test_Help_Spelling_Builtin_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      for Run_Number in 1 .. 3 loop
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
         begin
            Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "run" & Run_Number'Image & ": -h prints help");
            Assert
              (Ada.Strings.Fixed.Count (Run.Stdout, "-h, --help") = 1,
               "run" & Run_Number'Image & ": one -h help row, got [" & Run.Stdout & "]");
         end;
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
         begin
            Assert
              (Run.Code = Root.Exit_Success and then not Root_Ran, "run" & Run_Number'Image & ": --help prints help");
         end;
      end loop;
   end Test_Help_Spelling_Builtin_Only;

   --  Follow-up D (llr_1_cmd.15): the same re-resolution for the root-only
   --  --version/-V spelling.
   procedure Test_Version_Spelling_Declared_After_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'V', Description => +"Verbose");
   begin
      Root.Clear_Translation_Function (App);
      Root.Set_Version (App, +"1.0");

      --  Run 1: no app -V, -V prints the version.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "run 1: -V prints the version");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "run 1: version text, got [" & Run.Stdout & "]");
      end;

      Root.Add_Flag (App, Verbose);

      for Run_Number in 2 .. 3 loop
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
         begin
            Assert
              (Run.Code = Root.Exit_Success and then Root_Ran,
               "run" & Run_Number'Image & ": app -V runs the handler: " & Run.Stderr);
            Assert (Args.Is_Set (Verbose), "run" & Run_Number'Image & ": the app flag is set");
         end;
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
         begin
            Assert
              (Run.Code = Root.Exit_Success and then not Root_Ran,
               "run" & Run_Number'Image & ": --version prints the version");
            Assert
              (Run.Stdout = "app 1.0" & Integ.LF,
               "run" & Run_Number'Image & ": version text, got [" & Run.Stdout & "]");
         end;
      end loop;
   end Test_Version_Spelling_Declared_After_Run;

   --  Follow-up D review: the built-in help/version handles keep one identity
   --  for the lifetime of the root; a spelling change never frees or replaces
   --  them.
   procedure Check_Handle_Stable
     (App : Root.Root_Command_Access; H : Args.Flag_Access; V : Args.Flag_Access; Label : String) is
   begin
      Assert (H /= null and then V /= null, Label & ": handles exist");
      Assert (H = Root.Get_Help_Flag (App), Label & ": same help access value");
      Assert (V = Root.Get_Version_Flag (App), Label & ": same version access value");
      Assert (Args.Get_Short_Name (H) = 'h', Label & ": help handle own short is the default 'h'");
      Assert (Args.Get_Long_Name (H) = +"help", Label & ": help handle long name");
      Assert (Args.Get_Short_Name (V) = 'V', Label & ": version handle own short is the default 'V'");
      Assert (Args.Get_Long_Name (V) = +"version", Label & ": version handle long name");
      --  Public API reads the object: a use-after-free would crash or lie.
      Assert (not Args.Is_Set (H), Label & ": the help flag is not set by the built-in dispatch");
      Assert (Args.Get_Flag_Count (V) = 0, Label & ": the version flag has no occurrence");
   end Check_Handle_Stable;

   --  Follow-up D review (llr_1_cmd.15): declared after the first Run, an app
   --  -h/-V does not free the stable built-in handles.
   procedure Test_Builtin_Handles_Stable_Declared_After_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Host    : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'V', Description => +"Verbose");
      H       : Args.Flag_Access;
      V       : Args.Flag_Access;
   begin
      Root.Clear_Translation_Function (App);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      H := Root.Get_Help_Flag (App);
      V := Root.Get_Version_Flag (App);
      Check_Handle_Stable (App, H, V, "after run 1");

      Root.Add_Flag (App, Host);
      Root.Add_Flag (App, Verbose);

      for Run_Number in 2 .. 3 loop
         Assert (Root.Run (App, Argv ("--help")) = Root.Exit_Success, "run" & Run_Number'Image & " --help");
         Check_Handle_Stable (App, H, V, "run" & Run_Number'Image);
         Assert (Root.Run (App, Argv ("--version")) = Root.Exit_Success, "run" & Run_Number'Image & " --version");
         Check_Handle_Stable (App, H, V, "run" & Run_Number'Image);
      end loop;

      --  The late declarations win at the root level.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "root -h runs the app flag");
         Assert (Args.Is_Set (Host), "the app -h flag is set");
      end;
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "root -V runs the app flag");
         Assert (Args.Is_Set (Verbose), "the app -V flag is set");
      end;
   end Test_Builtin_Handles_Stable_Declared_After_Run;

   --  Follow-up D review: declared before the first Run, the same handles are
   --  stable and usable.
   procedure Test_Builtin_Handles_Stable_Declared_Before_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Host    : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'V', Description => +"Verbose");
      H       : Args.Flag_Access;
      V       : Args.Flag_Access;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Flag (App, Host);
      Root.Add_Flag (App, Verbose);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      H := Root.Get_Help_Flag (App);
      V := Root.Get_Version_Flag (App);
      Check_Handle_Stable (App, H, V, "before Run");
      Assert (Root.Run (App, Argv ("--help")) = Root.Exit_Success, "run 2 --help");
      Check_Handle_Stable (App, H, V, "run 2");
   end Test_Builtin_Handles_Stable_Declared_Before_Run;

   --  Follow-up D review: Builtin_Help_Short_Name's precondition rejects a
   --  Command_Id that is not registered on the given root.
   procedure Test_Help_Short_Name_Rejects_Foreign_Id (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App_A    : constant Root.Root_Command_Access := New_App;
      App_B    : constant Root.Root_Command_Access := New_App;
      Sub_B    : constant Cmd.Command_Id := Add_Sub (App_B, "sub", Sub_Handler'Access);
      Rejected : Boolean := False;
   begin
      begin
         declare
            Ignored : constant Character_Type := Root.Builtin_Help_Short_Name (App_A, Sub_B);
         begin
            pragma Unreferenced (Ignored);
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Rejected := True;
      end;
      Assert (Rejected, "a sub-command Id from another root must be rejected");
   end Test_Help_Short_Name_Rejects_Foreign_Id;

   --  Follow-up D review (llr_1_cmd.15): a sub-command's -h affects only its
   --  own level.  Root -h keeps printing the root help; deploy -h sets
   --  deploy's flag; deploy --help prints deploy's help with the fallback.
   procedure Check_Subcommand_H_At_Deploy (App : Root.Root_Command_Access; Host : Args.Flag_Access; Label : String) is
   begin
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, Label & ": root -h prints help");
         Assert
           (Ada.Strings.Fixed.Count (Run.Stdout, "-h, --help") = 1,
            Label & ": root help row -h, --help, got [" & Run.Stdout & "]");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "-?, --help") = 0, Label & ": root help row is not the fallback");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy -h");
      begin
         Assert
           (Run.Code = Root.Exit_Success and then Sub_Ran and then not Root_Ran,
            Label & ": deploy -h runs deploy: " & Run.Stderr);
         Assert (Args.Is_Set (Host), Label & ": deploy -h sets the app flag");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") = 0, Label & ": deploy -h prints no help");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy --help");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Sub_Ran, Label & ": deploy --help prints help");
         Assert
           (Ada.Strings.Fixed.Count (Run.Stdout, "-?, --help") = 1,
            Label & ": deploy fallback row, got [" & Run.Stdout & "]");
      end;
   end Check_Subcommand_H_At_Deploy;

   procedure Test_Subcommand_H_Declared_After_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Deploy : constant Cmd.Command_Id := Add_Sub (App, "deploy", Sub_Handler'Access);
      Host   : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
   begin
      Root.Clear_Translation_Function (App);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      Root.Add_Flag (App, Deploy, Host);
      Check_Subcommand_H_At_Deploy (App, Host, "after Run");
   end Test_Subcommand_H_Declared_After_Run;

   procedure Test_Subcommand_H_Declared_Before_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Deploy : constant Cmd.Command_Id := Add_Sub (App, "deploy", Sub_Handler'Access);
      Host   : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"host", Short_Name => 'h', Description => +"Host");
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Flag (App, Deploy, Host);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      Check_Subcommand_H_At_Deploy (App, Host, "before Run");
   end Test_Subcommand_H_Declared_Before_Run;

   --  Follow-up D review: an application Option_Def carrying the old public
   --  sentinel Tag value is not the framework's built-in help definition and
   --  must be left untouched by the per-Run pass.
   procedure Test_Forged_Tag_Option_Untouched (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub    : Cmd.Command := Cmd.Make_Command (+"deploy", +"Deploy");
      D      : Par.Option_Def := Par.Def_Flag ('z', +"forged", +"Forged");
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Clear_Translation_Function (App);
      D.Tag := Natural'Last;
      Cmd.Add_Option (Sub, D);
      Root.Add_Subcommand (App, Sub, Sub_Id, Sub_Handler'Access);

      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1");
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 2");

      declare
         Regist  : constant Cmd.Command_Registry := Root.Get_Registry (App);
         Reg_Sub : constant Cmd.Command := Cmd.Get_Command (Regist, Sub_Id);
         Found   : Boolean := False;
      begin
         for I in 1 .. Par.Option_Length (Reg_Sub.Options) loop
            declare
               E : constant Par.Option_Def := Par.Option_Vectors.Element (Reg_Sub.Options, I);
            begin
               if E.Long_Name = +"forged" then
                  Found := True;
                  Assert (E.Short_Name = 'z', "the forged def keeps its short name");
                  Assert (E.Tag = Natural'Last, "the forged def keeps its tag");
               end if;
            end;
         end loop;
         Assert (Found, "the forged def is still present");
      end;
   end Test_Forged_Tag_Option_Untouched;

   --  The built-in surface installed by Run (help / version / completion /
   --  dump sub-commands and their captured arguments) is installed once.
   --  @relation(FUNC-CMD-011)
   procedure Test_Builtins_Installed_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: repeat-run built-in installation idempotence is not governed by a test-verified LLR (llr_1_cmd.11
      --  covers the root entry point, not reset)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      --  A root with an application sub-command registers the built-in help
      --  sub-command (W5-Q1, llr_1_cmd.13).
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Option (App, New_Name);

      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      declare
         Subcommands : constant Natural := Root.Subcommand_Count (App);
         Help_Id     : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (App, +"help");
      begin
         Assert (Help_Id /= Cmd.No_Command, "run 1: the built-in help sub-command exists");
         Assert (Root.Run (App, Argv ("--name a")) = Root.Exit_Success, "run 2 must succeed");
         Assert
           (Root.Subcommand_Count (App) = Subcommands,
            "run 2: no built-in sub-command may be added again, got"
            & Root.Subcommand_Count (App)'Image
            & " instead of"
            & Subcommands'Image);
         Assert
           (Root.Get_Custom_Arg_Count (App, Cmd.Command_Id (Help_Id)) = 1,
            "run 2: the help command-path argument is registered once, got"
            & Root.Get_Custom_Arg_Count (App, Cmd.Command_Id (Help_Id))'Image);
      end;
   end Test_Builtins_Installed_Once;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Run_Reset_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_Required_Option_Missing_In_Second_Run'Access,
          AUnit.Format ("Required option supplied in run 1, missing in run 2")));
      Add_Routine
        (T, (Test_Option_Value_And_Source_Cleared'Access, AUnit.Format ("Option value and Value_Source cleared")));
      Add_Routine (T, (Test_Environment_Value_Cleared'Access, AUnit.Format ("Environment value cleared")));
      Add_Routine
        (T,
         (Test_Standalone_Environment_Entity_Cleared'Access,
          AUnit.Format ("Standalone environment variable entity cleared")));
      Add_Routine
        (T, (Test_Declared_Default_Kept'Access, AUnit.Format ("Declared environment default kept across runs")));
      Add_Routine (T, (Test_Flag_Count_And_Value_Cleared'Access, AUnit.Format ("Flag count and value cleared")));
      Add_Routine (T, (Test_Positional_Values_Cleared'Access, AUnit.Format ("Positional values cleared")));
      Add_Routine
        (T,
         (Test_Lean_Root_Builtins_Every_Run'Access,
          AUnit.Format ("A leafless root keeps the built-in words across runs")));
      Add_Routine
        (T,
         (Test_Builtins_Appear_After_Subcommand_Added'Access,
          AUnit.Format ("A sub-command added after a run registers the built-ins")));
      Add_Routine
        (T,
         (Test_Subcommand_Added_After_Run_Gets_Help_Flag'Access,
          AUnit.Format ("A sub-command added after a run gets its help flag")));
      Add_Routine
        (T, (Test_Help_Spelling_Declared_Before_Run'Access, AUnit.Format ("-h declared before the first run wins")));
      Add_Routine
        (T, (Test_Help_Spelling_Declared_After_Run'Access, AUnit.Format ("-h declared after a run is re-resolved")));
      Add_Routine (T, (Test_Help_Spelling_Builtin_Only'Access, AUnit.Format ("-h/-help built-in only across runs")));
      Add_Routine
        (T, (Test_Version_Spelling_Declared_After_Run'Access, AUnit.Format ("-V declared after a run is re-resolved")));
      Add_Routine
        (T,
         (Test_Builtin_Handles_Stable_Declared_After_Run'Access,
          AUnit.Format ("built-in handles stay stable (declared after a run)")));
      Add_Routine
        (T,
         (Test_Builtin_Handles_Stable_Declared_Before_Run'Access,
          AUnit.Format ("built-in handles stay stable (declared before the run)")));
      Add_Routine
        (T,
         (Test_Help_Short_Name_Rejects_Foreign_Id'Access,
          AUnit.Format ("Builtin_Help_Short_Name rejects a foreign command Id")));
      Add_Routine
        (T, (Test_Subcommand_H_Declared_After_Run'Access, AUnit.Format ("a sub-command -h declared after a run")));
      Add_Routine
        (T,
         (Test_Subcommand_H_Declared_Before_Run'Access,
          AUnit.Format ("a sub-command -h declared before the first run")));
      Add_Routine
        (T, (Test_Forged_Tag_Option_Untouched'Access, AUnit.Format ("a forged Tag option is not the built-in help")));
      Add_Routine (T, (Test_Builtins_Installed_Once'Access, AUnit.Format ("Built-in surface installed once")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Run_Reset_Test));
      return Result;
   end Suite;

end Aclida_Run_Reset_Tests;
