-------------------------------------------------------------------------------
--  Aclida_Root_Command_Branch_Tests - Root_Command branches without a
--  requirement before KI-048 P7d-L2 (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Ada.Strings.Fixed;

with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.Errors;

with Aclida_Integration_Support;

package body Aclida_Root_Command_Branch_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Booleans renames Aclida.CLI.Types.Constrained.Booleans;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package SC renames Aclida.CLI.Shortcuts;
   package Integ renames Aclida_Integration_Support;
   package Root renames Aclida.CLI.Commands.Root_Command;

   use type Root.Exit_Code;
   use type Root.Field_Placement;

   LF : constant String := Integ.LF;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  Counters and captured values, library level (access-to-subprogram values).
   Handler_Calls     : Natural := 0;
   Path_App          : Root.Root_Command_Access := null;
   Context_Path      : String_Type := +"";
   Command_Path_Text : String_Type := +"";

   procedure Count_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Calls := Handler_Calls + 1;
   end Count_Handler;

   --  Records the path text both ways: through the context overload of
   --  Get_Path_String and through the command-path overload.
   procedure Capture_Path (Context : in out Ctx.Execution_Context) is
   begin
      Context_Path := Root.Get_Path_String (Path_App, Context);
      Command_Path_Text := Root.Get_Path_String (Path_App, Ctx.Get_Command_Path (Context));
   end Capture_Path;

   --  A shortcut provider whose Lookup answers every token with Failed.
   type Failing_Shortcut is new SC.Shortcut_Provider with null record;

   overriding
   function Name (Self : Failing_Shortcut) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Lookup (Self : Failing_Shortcut; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;
   overriding
   function List (Self : Failing_Shortcut) return SC.Entries;
   overriding
   procedure Add
      (Self      : in out Failing_Shortcut;
       Token     : Aclida.UTF_8.UTF_8_String;
       Expansion : SC.Token_Vector;
       Result    : out SC.Result_Type);
   overriding
   procedure Remove (Self : in out Failing_Shortcut; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Failing_Shortcut) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "failing";
   end Name;

   overriding
   function Lookup (Self : Failing_Shortcut; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
   begin
      return SC.Make_Failed (Aclida.Errors.Make_Error ("failing lookup"));
   end Lookup;

   overriding
   function List (Self : Failing_Shortcut) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
      (Self      : in out Failing_Shortcut;
       Token     : Aclida.UTF_8.UTF_8_String;
       Expansion : SC.Token_Vector;
       Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Add;

   overriding
   procedure Remove (Self : in out Failing_Shortcut; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type) is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Remove;

   --  Library level: the registry keeps a non-owning reference.
   Failing_Provider : aliased Failing_Shortcut;

   --  An application named "app" with no translation function, so that the
   --  texts asserted below are the framework's own English.
   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Branch test application");
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------
   type Branch_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Branch_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Branch_Test);
   overriding
   procedure Set_Up (T : in out Branch_Test);
   overriding
   procedure Tear_Down (T : in out Branch_Test);

   overriding
   function Name (T : Branch_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Root_Command branches without a requirement before P7d-L2");
   end Name;

   overriding
   procedure Set_Up (T : in out Branch_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Use_No_Color;
      Handler_Calls := 0;
      Path_App := null;
      Context_Path := +"";
      Command_Path_Text := +"";
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Branch_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.56: --version and -V print the name and the version.
   ---------------------------------------------------------------------------
   procedure Test_Version_Flag_Prints_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.56
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Set_Version (App, +"2.0.0");
      Root.Set_Handler (App, Count_Handler'Access);
      declare
         Long_Run  : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
         Short_Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
      begin
         Assert (Long_Run.Code = Root.Exit_Success, "--version exits 0, got" & Long_Run.Code'Image);
         Assert
           (Long_Run.Stdout = "app 2.0.0" & LF,
            "--version writes the name and the version on stdout, got: [" & Long_Run.Stdout & "]");
         Assert (Short_Run.Code = Root.Exit_Success, "-V exits 0, got" & Short_Run.Code'Image);
         Assert
           (Short_Run.Stdout = "app 2.0.0" & LF,
            "-V writes the name and the version on stdout, got: [" & Short_Run.Stdout & "]");
         Assert (Handler_Calls = 0, "a version request runs no handler, got" & Handler_Calls'Image);
      end;
   end Test_Version_Flag_Prints_Version;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.57: without a version the output is "<name> (no version set)".
   ---------------------------------------------------------------------------
   procedure Test_Version_Flag_Without_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.57
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Set_Handler (App, Count_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success, "--version without a version exits 0, got" & Run.Code'Image);
         Assert
           (Run.Stdout = "app (no version set)" & LF,
            "the output names the application and says no version is set, got: [" & Run.Stdout & "]");
         Assert (Handler_Calls = 0, "the version request runs no handler, got" & Handler_Calls'Image);
      end;
   end Test_Version_Flag_Without_Version;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.59: a bundled -V is answered as llr_1_cmd.56 and .57.
   ---------------------------------------------------------------------------
   procedure Test_Bundled_Version_Short_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.59
      pragma Unreferenced (T);
      Versioned : constant Root.Root_Command_Access := New_Plain_App;
      Bare      : constant Root.Root_Command_Access := New_Plain_App;
      Quiet_V   : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "quiet", Short_Name => 'q', Description => "quiet output");
      Quiet_B   : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "quiet", Short_Name => 'q', Description => "quiet output");
   begin
      Root.Add_Flag (Versioned, Quiet_V);
      Root.Set_Version (Versioned, +"2.0.0");
      Root.Set_Handler (Versioned, Count_Handler'Access);
      Root.Add_Flag (Bare, Quiet_B);
      Root.Set_Handler (Bare, Count_Handler'Access);
      declare
         Run      : constant Integ.Captured_Run := Integ.Run_Captured (Versioned, "-qV");
         Bare_Run : constant Integ.Captured_Run := Integ.Run_Captured (Bare, "-qV");
      begin
         Assert (Run.Code = Root.Exit_Success, "-qV exits 0, got" & Run.Code'Image);
         Assert
           (Run.Stdout = "app 2.0.0" & LF, "-qV writes the name and the version on stdout, got: [" & Run.Stdout & "]");
         Assert (Bare_Run.Code = Root.Exit_Success, "-qV without a version exits 0, got" & Bare_Run.Code'Image);
         Assert
           (Bare_Run.Stdout = "app (no version set)" & LF,
            "-qV without a version says no version is set, got: [" & Bare_Run.Stdout & "]");
         Assert (Handler_Calls = 0, "a bundled version request runs no handler, got" & Handler_Calls'Image);
      end;
   end Test_Bundled_Version_Short_Spelling;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.60: a null Handler registers the sub-command like one added
   --  without a handler.
   ---------------------------------------------------------------------------
   procedure Test_Null_Handler_Subcommand_Like_No_Handler (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.60
      pragma Unreferenced (T);
      Plain_App : constant Root.Root_Command_Access := New_Plain_App;
      Null_App  : constant Root.Root_Command_Access := New_Plain_App;
      Plain_Sub : Cmd.Command := Cmd.Make_Command ("sub", "A sub-command");
      Null_Sub  : Cmd.Command := Cmd.Make_Command ("sub", "A sub-command");
   begin
      Root.Add_Subcommand (Plain_App, Plain_Sub);
      Root.Add_Subcommand (Null_App, Null_Sub, Handler => null);
      declare
         Plain_Run : constant Integ.Captured_Run := Integ.Run_Captured (Plain_App, "sub");
         Null_Run  : constant Integ.Captured_Run := Integ.Run_Captured (Null_App, "sub");
      begin
         Assert
           (Null_Run.Code = Plain_Run.Code,
            "the null-handler sub-command exits as the handler-less one, got"
            & Null_Run.Code'Image
            & " and"
            & Plain_Run.Code'Image);
         Assert
           (Null_Run.Stdout = Plain_Run.Stdout,
            "the null-handler sub-command writes the same stdout, got: [" & Null_Run.Stdout & "]");
         Assert
           (Null_Run.Stderr = Plain_Run.Stderr,
            "the null-handler sub-command writes the same stderr, got: [" & Null_Run.Stderr & "]");
      end;
   end Test_Null_Handler_Subcommand_Like_No_Handler;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.62: the context overload of Get_Path_String gives the text of
   --  the command-path overload for that context's command path.
   ---------------------------------------------------------------------------
   procedure Test_Get_Path_String_Context_Overload (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.62
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Sub : Cmd.Command := Cmd.Make_Command ("sub", "A sub-command");
   begin
      Path_App := App;
      --  Distinct sentinels: if the capturing handler never fills both values,
      --  the equality below fails; no handler invocation is claimed by the LLR.
      Context_Path := +"context path not captured";
      Command_Path_Text := +"command path not captured";
      Root.Add_Subcommand (App, Sub, Capture_Path'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub");
         pragma Unreferenced (Run);
      begin
         Assert
           (String_Types."=" (Context_Path, Command_Path_Text),
            "the context overload gives the text of the command-path overload");
      end;
      Path_App := null;
   end Test_Get_Path_String_Context_Overload;

   ---------------------------------------------------------------------------
   --  llr_12_help.31: structural equality of options format configurations.
   ---------------------------------------------------------------------------
   procedure Test_Options_Format_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.31
      pragma Unreferenced (T);
      A               : constant Root.Options_Format_Config := Root.Default_Options_Format_Config;
      B               : constant Root.Options_Format_Config := Root.Default_Options_Format_Config;
      Shorter         : Root.Options_Format_Config := A;
      Other_Field     : Root.Options_Format_Config := A;
      Moved           : Root.Options_Format_Config := A;
      Other_Separator : Root.Options_Format_Config := A;
      Beyond_Length   : Root.Options_Format_Config := A;
   begin
      Assert (Root."=" (A, B), "two default configurations are equal");
      Shorter.Length := A.Length - 1;
      Assert (not Root."=" (A, Shorter), "configurations of different length are not equal");
      --  Each of the next three differs from A in exactly one component of
      --  one position: the field only, the placement only, the separator only.
      Other_Field.Fields (1).Field := Root.Field_Long_Flag;
      Assert
        (Other_Field.Fields (1).Placement = A.Fields (1).Placement
         and then String_Types."=" (Other_Field.Fields (1).Separator, A.Fields (1).Separator),
         "the field-only variant keeps the placement and the separator");
      Assert (not Root."=" (A, Other_Field), "a position with another field only is not equal");
      Moved.Fields (3).Placement := Root.Placement_Right;
      Assert (not Root."=" (A, Moved), "a position with another placement only is not equal");
      Other_Separator.Fields (2).Separator := To_String_Type (";");
      Assert (not Root."=" (A, Other_Separator), "a position with another separator only is not equal");
      --  Only the positions within the length count.
      Beyond_Length.Fields (A.Length + 1) :=
        (Field => Root.Field_Env, Placement => Root.Placement_New_Line, Separator => To_String_Type ("!"));
      Assert (Root."=" (A, Beyond_Length), "a difference beyond the length does not make configurations unequal");
   end Test_Options_Format_Equality;

   ---------------------------------------------------------------------------
   --  llr_12_help.32: validity of options format configurations.
   ---------------------------------------------------------------------------
   procedure Test_Options_Format_Validity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.32
      pragma Unreferenced (T);
      Config : Root.Options_Format_Config := Root.Default_Options_Format_Config;
   begin
      Assert (Root.Is_Valid_Options_Format_Config (Config), "the default layout is valid");

      Config.Length := 0;
      Assert (Root.Is_Valid_Options_Format_Config (Config), "a length of zero is the default layout");

      Config := Root.Default_Options_Format_Config;
      Config.Length := 17;
      Assert (not Root.Is_Valid_Options_Format_Config (Config), "a length above the maximum is invalid");

      Config.Length := 2;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (""));
      Config.Fields (2) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (", "));
      Assert (not Root.Is_Valid_Options_Format_Config (Config), "a field that appears twice is invalid");

      Config.Fields (2) :=
        (Field => Root.Field_Description, Placement => Root.Placement_Left, Separator => To_String_Type (""));
      Assert (not Root.Is_Valid_Options_Format_Config (Config), "a description on the left is invalid");

      for Candidate in Root.Field_Arity .. Root.Field_Deprecated loop
         Config.Fields (2) := (Field => Candidate, Placement => Root.Placement_Left, Separator => To_String_Type (""));
         Assert
           (not Root.Is_Valid_Options_Format_Config (Config),
            "a field other than the short flag, the long flag and the value placeholder on the left is invalid:"
            & Candidate'Image);
      end loop;

      Config.Fields (2) :=
        (Field => Root.Field_Description, Placement => Root.Placement_New_Line, Separator => To_String_Type (""));
      Assert
        (Root.Is_Valid_Options_Format_Config (Config),
         "a description on a new line, after an identifier on the left, is valid");

      Config.Length := 1;
      Config.Fields (1) :=
        (Field => Root.Field_Description, Placement => Root.Placement_Right, Separator => To_String_Type (""));
      Assert
        (not Root.Is_Valid_Options_Format_Config (Config),
         "a configuration without an identifier on the left is invalid");
   end Test_Options_Format_Validity;

   ---------------------------------------------------------------------------
   --  llr_15_diagnostics.15: a deprecated option not given is not warned about.
   ---------------------------------------------------------------------------
   procedure Test_Deprecated_Option_Not_Given_Is_Silent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Old : constant Args.Flag_Access := Args.New_Flag (Long_Name => "old", Description => "old flag");
   begin
      Args.Set_Deprecated (Old.all, True);
      Root.Add_Flag (App, Old);
      Root.Set_Handler (App, Count_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         --  llr_15_diagnostics.15 states only the absence of the deprecation
         --  warning; no exit code is asserted.
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "deprecated") = 0,
            "no deprecation warning for a deprecated option not given, got: [" & Run.Stderr & "]");
      end;
   end Test_Deprecated_Option_Not_Given_Is_Silent;

   ---------------------------------------------------------------------------
   --  llr_9_val.35: a warning rule and an error rule failing together.
   ---------------------------------------------------------------------------
   procedure Test_Warning_And_Error_Rules_Together (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.35
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Vip : constant Args.Flag_Access := Args.New_Flag (Long_Name => "vip", Description => "flag");
      Err : constant Args.Flag_Access := Args.New_Flag (Long_Name => "err", Description => "flag");
   begin
      Root.Add_Flag (App, Vip);
      Root.Add_Flag (App, Err);
      Root.Add_Constraint
        (App,
         Rules.As_Warning
           (Rules.With_Message
              (Rules.Rule (Conds.Present (Args.To_Argument_Access (Vip)), Effects.Fail), "vip is deprecated")));
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule (Conds.Present (Args.To_Argument_Access (Err)), Effects.Fail), "err is not allowed"));
      Root.Set_Handler (App, Count_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--vip --err");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "the error decides the exit code: usage, got" & Run.Code'Image);
         Assert (Handler_Calls = 0, "no handler runs, got" & Handler_Calls'Image);
         --  Only the clauses of llr_9_val.35 are asserted: both diagnostics are
         --  written. The order and the excerpt layout are not claimed here.
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "warning: vip is deprecated") > 0,
            "the warning is written on stderr, got: [" & Run.Stderr & "]");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "error: err is not allowed") > 0,
            "the error is written on stderr, got: [" & Run.Stderr & "]");
      end;
   end Test_Warning_And_Error_Rules_Together;

   ---------------------------------------------------------------------------
   --  llr_20_shell.61: a Failed shortcut provider without a raise.
   ---------------------------------------------------------------------------
   procedure Test_Failed_Shortcut_Ends_Run_Without_Handler (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.61
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Result  : SC.Result_Type := SC.Make_Success;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Root.Set_Handler (App, Count_Handler'Access);
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Failing_Provider'Access, Result, Outcome);
      declare
         Run          : constant Integ.Captured_Run := Integ.Run_Captured (App, "x");
         --  llr_20_shell.61 states the diagnostic kind and the exit code, not
         --  its wording: the first line is an error and carries the provider's
         --  failure text; the parse of the token that was not expanded adds a
         --  follow-on diagnostic, not pinned here.
         Error_Prefix : constant String := "error: ";
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "a Failed shortcut ends the run with usage, got" & Run.Code'Image);
         Assert (Handler_Calls = 0, "no handler runs, got" & Handler_Calls'Image);
         Assert
           (Run.Stderr'Length >= Error_Prefix'Length and then Run.Stderr (1 .. Error_Prefix'Length) = Error_Prefix,
            "the first stderr line is an error, got: [" & Run.Stderr & "]");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "failing lookup") > 0,
            "the provider's failure is written on stderr, got: [" & Run.Stderr & "]");
      end;
   end Test_Failed_Shortcut_Ends_Run_Without_Handler;

   ---------------------------------------------------------------------------
   --  llr_15_diagnostics.16: a rule names an option supplied by an environment
   --  variable by its declared long name.
   ---------------------------------------------------------------------------
   procedure Test_Rule_Names_Environment_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.16
      pragma Unreferenced (T);
      Env_Name : constant String := "ACLIDA_P7D_L2_YAML";
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Json     : constant Args.Flag_Access := Args.New_Flag (Long_Name => "json", Description => "json output");
      Yaml     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "yaml", Description => "yaml output");
   begin
      Integ.Clear_Env (Env_Name);
      Args.Set_Env_Name (Yaml.all, Env_Name);
      Root.Add_Flag (App, Json);
      Root.Add_Option (App, Yaml);
      --  A rule that involves only the environment-sourced option: it must not
      --  be present. The command line carries another, registered word (--json)
      --  that no rule involves, so that a span wrongly attached to a command-line
      --  word would render an excerpt.
      Root.Add_Constraint (App, Rules.Rule (Effects.Must_Not_Have ([Yaml])));
      Integ.Set_Env (Env_Name, "x");
      declare
         Run        : constant Integ.Captured_Run := Integ.Run_Captured (App, "--json");
         First_Line : constant String := Run.Stderr (Run.Stderr'First .. Ada.Strings.Fixed.Index (Run.Stderr, LF) - 1);
      begin
         Integ.Clear_Env (Env_Name);
         --  llr_15_diagnostics.16 states two things: the message names the option
         --  by its declared long name in quotes, and no span is attached to it.
         --  The wording around the name and the notes are not claimed.
         Assert
           (Ada.Strings.Fixed.Index (First_Line, "'--yaml'") > 0,
            "the message names the environment option by its long name in quotes, got: [" & Run.Stderr & "]");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "  |") = 0 and then Ada.Strings.Fixed.Index (Run.Stderr, "^") = 0,
            "no span: the diagnostic has no source excerpt and no caret line, got: [" & Run.Stderr & "]");
      end;
   end Test_Rule_Names_Environment_Option;

   ---------------------------------------------------------------------------
   --  llr_15_diagnostics.17: a delimited field of an environment value.
   ---------------------------------------------------------------------------
   --  A test-only presence entity whose Add_Value_From_String refuses the synthesized "true" / "false": the
   --  binding of a presence variable reports the refusal and binds nothing (root_command, presence branch).
   type Refusing_Presence is new Booleans.Boolean_Presence_Environment_Variable with null record;
   type Refusing_Access is access all Refusing_Presence;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Refusing_Presence;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      pragma Unreferenced (Arg, Value);
   begin
      Outcome := Aclida.CLI.Types.Validation_Failure ("refused by the test derivation");
   end Add_Value_From_String;

   --  llr_17_env.14: a failed binding of a standalone environment variable is reported with the variable name, and
   --  nothing is bound.
   procedure Test_Presence_Environment_Refusal_Binds_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.14
      pragma Unreferenced (T);
      Env_Name     : constant String := "ACLIDA_P7D_PRESENCE_REFUSED";
      App          : constant Root.Root_Command_Access := New_Plain_App;
      Base         : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => Env_Name, Presence_Means => True);
      Refusing_Ptr : constant Refusing_Access :=
        new Refusing_Presence'(Booleans.Boolean_Presence_Environment_Variable (Base.all) with null record);
      Refusing     : constant Args.Argument_Access := Args.Argument_Access (Refusing_Ptr);
   begin
      Integ.Clear_Env (Env_Name);
      Root.Add_Environment_Variable (App, Refusing);
      Integ.Set_Env (Env_Name, "x");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Integ.Clear_Env (Env_Name);
         Assert (Run.Code /= Root.Exit_Success, "a refused presence value fails the run");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, Env_Name) > 0,
            "the diagnostic names the environment variable, got: [" & Run.Stderr & "]");
         Assert (not Args.Is_Set (Refusing), "a refused presence value binds nothing");
      end;
   end Test_Presence_Environment_Refusal_Binds_Nothing;

   type Port_Value is range 1 .. 65_535;
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Value);

   procedure Test_Delimited_Environment_Field_Has_No_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.17
      pragma Unreferenced (T);
      Env_Name : constant String := "ACLIDA_P7D_L2_PORTS";
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Ports    : constant Args.Argument_Access :=
        Port_Args.Create_Option
          (Long_Name => "ports", Description => "ports", Arity_In => Aclida.CLI.Arity.One_Plus, Delimiters => ",");
      Verbose  : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose", Description => "verbose output");
   begin
      Args.Set_Env_Name (Ports.all, Env_Name);
      Root.Add_Flag (App, Verbose);
      Root.Add_Option (App, Ports);
      Root.Set_Handler (App, Count_Handler'Access);
      Integ.Set_Env (Env_Name, "80,x,90");
      declare
         --  The command line carries a registered word (--verbose) so that a
         --  span wrongly attached to a command-line word would render an excerpt.
         Run          : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verbose");
         --  llr_15_diagnostics.17 states that the failed field is an error with no
         --  span; the wording of the field message is not stated by any LLR, so
         --  only the error prefix and the absence of an excerpt are asserted.
         Error_Prefix : constant String := "error: ";
      begin
         Assert
           (Run.Stderr'Length >= Error_Prefix'Length and then Run.Stderr (1 .. Error_Prefix'Length) = Error_Prefix,
            "the failed field is reported as an error, got: [" & Run.Stderr & "]");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "  |") = 0 and then Ada.Strings.Fixed.Index (Run.Stderr, "^") = 0,
            "the failed field has no source excerpt and no caret line, got: [" & Run.Stderr & "]");
         Integ.Clear_Env (Env_Name);
      end;
   end Test_Delimited_Environment_Field_Has_No_Span;

   overriding
   procedure Register_Tests (T : in out Branch_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Version_Flag_Prints_Version'Access, "--version and -V print the version (CMD-015)");
      Register_Routine (T, Test_Version_Flag_Without_Version'Access, "--version without a version (CMD-015)");
      Register_Routine (T, Test_Bundled_Version_Short_Spelling'Access, "bundled -V is answered (CMD-015)");
      Register_Routine (T, Test_Null_Handler_Subcommand_Like_No_Handler'Access, "null-handler sub-command (CMD)");
      Register_Routine (T, Test_Get_Path_String_Context_Overload'Access, "Get_Path_String context overload (CMD)");
      Register_Routine (T, Test_Options_Format_Equality'Access, "options format equality (HELP-004)");
      Register_Routine (T, Test_Options_Format_Validity'Access, "options format validity (HELP-004)");
      Register_Routine
        (T, Test_Deprecated_Option_Not_Given_Is_Silent'Access, "deprecated option not given is silent (DIAG-012)");
      Register_Routine
        (T, Test_Warning_And_Error_Rules_Together'Access, "warning rule next to an error rule (VAL-016)");
      Register_Routine
        (T, Test_Failed_Shortcut_Ends_Run_Without_Handler'Access, "Failed shortcut ends the run (SHELL-011)");
      Register_Routine (T, Test_Rule_Names_Environment_Option'Access, "rule names an environment option (DIAG-007)");
      Register_Routine
        (T, Test_Delimited_Environment_Field_Has_No_Span'Access, "delimited environment field has no span (PARSE-015)");
      Register_Routine
        (T,
         Test_Presence_Environment_Refusal_Binds_Nothing'Access,
         "a presence variable refused by Add_Value_From_String is reported and not bound");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Branch_Test));
      return Result;
   end Suite;

end Aclida_Root_Command_Branch_Tests;
