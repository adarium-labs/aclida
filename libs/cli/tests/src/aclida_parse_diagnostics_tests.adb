-------------------------------------------------------------------------------
--  Aclida_Parse_Diagnostics_Tests - Parse errors as diagnostics (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-DIAG-002) @relation(FUNC-DIAG-005) @relation(FUNC-DIAG-008)
--    @relation(FUNC-DIAG-010) @relation(FUNC-DIAG-011) @relation(FUNC-PARSE-023)
--    @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-027)

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Parse_Diagnostics_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Sug renames Aclida.CLI.Suggestions;
   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;

   LF : constant String := Integ.LF;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  A root "app" without the translation spy (the text a user sees).
   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   function Value_Option (Long : String) return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +Long, Description => +"option"));

   function Repeatable_Option (Long : String) return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +Long, Description => +"option", Occurrences => Args.Repeatable));

   type Workers is range 1 .. 16;

   package Workers_Args is new Aclida.CLI.Types.Constrained.Integers (T => Workers);

   type Mode is (Start, Stop);

   package Mode_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Mode);

   function New_Workers return Args.Argument_Access
   is (Workers_Args.Create_Option (Long_Name => +"workers", Description => +"workers"));

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => +Long, Description => +"flag"));

   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   procedure Assert_Usage_Error (Run : Integ.Captured_Run; Expected : String; Label : String) is
   begin
      Assert (Run.Code = Root.Exit_Usage_Error, Label & ": exit code 2, got" & Run.Code'Image);
      Assert_Text (Run.Stderr, Expected, Label);
      Assert (No_Handler_Ran, Label & ": no handler runs");
   end Assert_Usage_Error;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Parse_Diagnostics_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Parse_Diagnostics_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Parse_Diagnostics_Test);
   overriding
   procedure Set_Up (T : in out Parse_Diagnostics_Test);
   overriding
   procedure Tear_Down (T : in out Parse_Diagnostics_Test);

   overriding
   function Name (T : Parse_Diagnostics_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostics: parse errors (ADR-0030)");
   end Name;

   overriding
   procedure Set_Up (T : in out Parse_Diagnostics_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Parse_Diagnostics_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   --  FUNC-DIAG-008 AC3: unknown option with a suggestion
   procedure Test_Unknown_Option_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Flag (App, Switch ("json"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--jsn"),
         "error: unknown option '--jsn'"
         & LF
         & "  |"
         & LF
         & "  | app --jsn"
         & LF
         & "  |     ^^^^^"
         & LF
         & "  = help: a similar option exists: '--json'"
         & LF,
         "unknown --jsn");
   end Test_Unknown_Option_Suggestion;

   --  FUNC-PARSE-027 (amended): an option typed before its sub-command
   procedure Test_Option_Before_Its_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
   begin
      Root.Add_Option (App, Sub_Id, Value_Option ("subopt"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--subopt v sub"),
         "error: unknown option '--subopt'"
         & LF
         & "  |"
         & LF
         & "  | app --subopt v sub"
         & LF
         & "  |     ^^^^^^^^"
         & LF
         & "  = help: write '--subopt' after the command 'sub'"
         & LF,
         "--subopt before sub");
   end Test_Option_Before_Its_Command;

   --  FUNC-DIAG-005: missing value, insertion point after the option
   procedure Test_Missing_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Option (App, Value_Option ("output-dir"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--output-dir"),
         "error: option '--output-dir' requires a value"
         & LF
         & "  |"
         & LF
         & "  | app --output-dir"
         & LF
         & "  |"
         & [1 .. 17 => ' ']
         & "^"
         & LF
         & "  = help: write a value after '--output-dir'"
         & LF,
         "missing value");
   end Test_Missing_Value;

   --  FUNC-PARSE-023 AC13 (KI-007): a surplus token after a one-value
   --  option with a list form
   procedure Test_Surplus_After_List_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := New_Plain_App;
      No_Section : constant Args.Argument_Access := Repeatable_Option ("no-section");
   begin
      Args.Set_List_Delimiter (No_Section.all, ',');
      Root.Add_Option (App, No_Section);
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--no-section EXAMPLES AUTHORS"),
         "error: unexpected argument 'AUTHORS'"
         & LF
         & "  |"
         & LF
         & "  | app --no-section EXAMPLES AUTHORS"
         & LF
         & "  |     "
         & [1 .. 12 => '-']
         & [1 .. 10 => ' ']
         & [1 .. 7 => '^']
         & LF
         & "  = help: repeat the option or use a list: '--no-section EXAMPLES,AUTHORS'"
         & LF
         & "  = note: option '--no-section' takes one value per occurrence"
         & LF,
         "surplus after --no-section");
   end Test_Surplus_After_List_Option;

   --  KI-007: the same without a list form
   procedure Test_Surplus_After_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Option (App, Repeatable_Option ("section"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--section 3 5"),
         "error: unexpected argument '5'"
         & LF
         & "  |"
         & LF
         & "  | app --section 3 5"
         & LF
         & "  |     ---------   ^"
         & LF
         & "  = help: repeat the option: '--section 5'"
         & LF
         & "  = note: option '--section' takes one value per occurrence"
         & LF,
         "surplus after --section");
   end Test_Surplus_After_Option;

   --  FUNC-DIAG-002 AC1 / FUNC-PARSE-025: repeated option
   procedure Test_Repeated_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Pad : constant String := [1 .. 21 => ' '];
   begin
      Root.Add_Option (App, Value_Option ("output-dir"));
      Root.Add_Option (App, Value_Option ("section"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--output-dir out --section 3 --section 5"),
         "error: option '--section' cannot be used more than once"
         & LF
         & "  |"
         & LF
         & "  | app --output-dir out --section 3 --section 5"
         & LF
         & "  | "
         & Pad
         & "---------   ^^^^^^^^^ second occurrence"
         & LF
         & "  | "
         & Pad
         & "|"
         & LF
         & "  | "
         & Pad
         & "first occurrence"
         & LF
         & "  = help: remove one of them"
         & LF,
         "repeat");
   end Test_Repeated_Option;

   --  FUNC-DIAG-010 AC2 (KI-029): --verbose then --no-verbose
   procedure Test_Repeated_Negated_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Flag (App, Switch ("verbose"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--verbose --no-verbose"),
         "error: option '--no-verbose' cannot be used more than once"
         & LF
         & "  |"
         & LF
         & "  | app --verbose --no-verbose"
         & LF
         & "  |     --------- ^^^^^^^^^^^^ second occurrence"
         & LF
         & "  |     |"
         & LF
         & "  |     first occurrence"
         & LF
         & "  = help: remove one of them"
         & LF
         & "  = note: '--verbose' and '--no-verbose' set the same option"
         & LF,
         "--verbose --no-verbose");
   end Test_Repeated_Negated_Flag;

   --  Unknown command with a suggestion
   procedure Test_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := New_Plain_App;
      Install_Id : constant Cmd.Command_Id := Add_Sub (App, "install", Sub_Handler'Access);
      pragma Unreferenced (Install_Id);
   begin
      Assert_Usage_Error
        (Integ.Run_Captured (App, "instal"),
         "error: unknown command 'instal'"
         & LF
         & "  |"
         & LF
         & "  | app instal"
         & LF
         & "  |     ^^^^^^"
         & LF
         & "  = help: a similar command exists: 'install'"
         & LF,
         "unknown command");
   end Test_Unknown_Command;

   --  FUNC-DIAG-011 AC1 (KI-033): 64 under the BSD style
   procedure Test_BSD_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Set_Exit_Code_Style (App, Cmd.Style_Sysexits);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Run.Code = 64, "usage error under Style_Sysexits exits 64, got" & Run.Code'Image);
      end;
      Root.Set_Exit_Code_Style (App, Cmd.Style_Plain);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "usage error under Style_Plain exits 2, got" & Run.Code'Image);
      end;
   end Test_BSD_Usage_Code;

   --  FUNC-DIAG-008 AC1-2 (KI-029, KI-035 point 3): no duplicates, no
   --  far suggestion
   procedure Test_Suggestion_Limits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Doubled : constant Sug.Suggestion_Array := Sug.Suggest_Option (+"--al", [+"--all", +"--all", +"--help"]);
      Far     : constant Sug.Suggestion_Array := Sug.Suggest_Command (+"pdf", [+"man", +"markdown"]);
   begin
      Assert (Sug.Suggestion_Count (Doubled) = 1, "--all once, got" & Sug.Suggestion_Count (Doubled)'Image);
      Assert (Sug.Suggestion_Count (Far) = 0, "pdf is too far from man");
   end Test_Suggestion_Limits;

   --  A conversion error on the command line: the primary span on the
   --  value, the option word as a secondary span (FUNC-DIAG-002)
   procedure Test_Conversion_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Option (App, New_Workers);
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--workers 17"),
         "error: value '17' is not an integer in the range 1 .. 16"
         & LF
         & "  |"
         & LF
         & "  | app --workers 17"
         & LF
         & "  |     --------- ^^"
         & LF,
         "--workers 17");
   end Test_Conversion_Error;

   --  A value from the environment that fails conversion: no span, a note
   --  names the variable (FUNC-ENV-008, KI-028)
   procedure Test_Env_Value_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Integ.Set_Env ("APP_WORKERS", "bogus");
      Root.Set_Env_Prefix (App, +"APP");
      Root.Add_Option (App, New_Workers);
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: value 'bogus' is not an integer in the range 1 .. 16"
         & LF
         & "  = note: the value comes from the environment variable 'APP_WORKERS'"
         & LF,
         "APP_WORKERS=bogus");
   end Test_Env_Value_Error;

   --  FUNC-DIAG-008: the did-you-mean of a rejected value is a help line
   procedure Test_Value_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Option (App, Mode_Args.Create_Option (Long_Name => +"mode", Description => +"mode"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--mode stat"),
         "error: value 'stat' is not one of the allowed values: 'start', 'stop'"
         & LF
         & "  |"
         & LF
         & "  | app --mode stat"
         & LF
         & "  |     ------ ^^^^"
         & LF
         & "  = help: a similar value exists: 'start'"
         & LF,
         "--mode stat");
   end Test_Value_Suggestion;

   --  FUNC-DIAG-013: Collector warns on a collected surplus argument and the
   --  run goes on; the application or one command turns the warning off
   procedure Test_Collected_Argument_Warning (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Warning : constant String :=
        "warning: unexpected argument 'extra'"
        & LF
        & "  |"
        & LF
        & "  | app sub extra"
        & LF
        & "  |         ^^^^^"
        & LF
        & "  = note: the command collects it as an unknown parameter"
        & LF;
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub extra");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "the sub-command runs");
         Assert_Text (Run.Stderr, Warning, "warning by default");
      end;
      Reset_Spies;
      Root.Set_Collected_Argument_Warning (App, False);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub extra");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "the sub-command runs");
         Assert_Text (Run.Stderr, "", "no warning when the application turns it off");
      end;
      Reset_Spies;
      Root.Set_Collected_Argument_Warning (App, Sub_Id, True);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub extra");
      begin
         Assert_Text (Run.Stderr, Warning, "the command setting overrides the application one");
      end;
   end Test_Collected_Argument_Warning;

   --  FUNC-DIAG-010: an option typed in its short form is named as typed,
   --  then its long name: "'-n' ('--number')"
   procedure Test_Short_Form_Named_As_Typed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name   => +"number",
            Short_Name  => Character_Type'Val (Character'Pos ('n')),
            Description => +"option"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "-n 1 -n 2"),
         "error: option '-n' ('--number') cannot be used more than once"
         & LF
         & "  |"
         & LF
         & "  | app -n 1 -n 2"
         & LF
         & "  |     --   ^^ second occurrence"
         & LF
         & "  |     |"
         & LF
         & "  |     first occurrence"
         & LF
         & "  = help: remove one of them"
         & LF,
         "-n 1 -n 2");
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-n");
      begin
         Assert
           (Has (Run.Stderr, "error: option '-n' ('--number') requires a value"),
            "missing value names the short form and the long name: " & Run.Stderr);
      end;
   end Test_Short_Form_Named_As_Typed;

   overriding
   procedure Register_Tests (T : in out Parse_Diagnostics_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Unknown_Option_Suggestion'Access, "Unknown option with suggestion (DIAG-008 AC3)");
      Register_Routine (T, Test_Option_Before_Its_Command'Access, "Option before its command (027 amended)");
      Register_Routine (T, Test_Missing_Value'Access, "Missing value, insertion point (DIAG-005)");
      Register_Routine (T, Test_Surplus_After_List_Option'Access, "Surplus after a list option (023 AC13)");
      Register_Routine (T, Test_Surplus_After_Option'Access, "Surplus after an option (KI-007)");
      Register_Routine (T, Test_Repeated_Option'Access, "Repeated option block (DIAG-002 AC1)");
      Register_Routine (T, Test_Repeated_Negated_Flag'Access, "--verbose --no-verbose (DIAG-010 AC2)");
      Register_Routine (T, Test_Unknown_Command'Access, "Unknown command with suggestion");
      Register_Routine (T, Test_BSD_Usage_Code'Access, "BSD usage exit code (DIAG-011 AC1)");
      Register_Routine (T, Test_Suggestion_Limits'Access, "Suggestion limits (DIAG-008 AC1-2)");
      Register_Routine (T, Test_Conversion_Error'Access, "Conversion error on the value (DIAG-002)");
      Register_Routine (T, Test_Env_Value_Error'Access, "Environment value error names the variable (ENV-008)");
      Register_Routine (T, Test_Value_Suggestion'Access, "Value suggestion as a help line (DIAG-008)");
      Register_Routine (T, Test_Collected_Argument_Warning'Access, "Collector warning, on and off (DIAG-013)");
      Register_Routine (T, Test_Short_Form_Named_As_Typed'Access, "Short form named as typed, long name after (DIAG-010)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (new Parse_Diagnostics_Test);
      return Result;
   end Suite;

end Aclida_Parse_Diagnostics_Tests;
