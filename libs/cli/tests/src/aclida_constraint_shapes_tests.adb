-------------------------------------------------------------------------------
--  Aclida_Constraint_Shapes_Tests - Rendered constraint errors, rule shapes (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Constraints;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Constraint_Shapes_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package Rel renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;

   LF : constant String := Integ.LF;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Age_Range is range 0 .. 150;

   package Age_Args is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   function Age_Image (V : Age_Range) return String_Type
   is (To_String_Type (Ada.Strings.Fixed.Trim (V'Image, Ada.Strings.Left)));

   package Age_Rules is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => Age_Range,
        Image           => Age_Image,
        Has_Typed_Value => Age_Args.Has_Value,
        Get_Typed_Value => Age_Args.Get_Value);

   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => +Long, Description => +"flag"));

   procedure Assert_Usage_Error (Run : Integ.Captured_Run; Expected : String; Label : String) is
   begin
      Assert (Run.Code = Root.Exit_Usage_Error, Label & ": exit code 2, got" & Run.Code'Image);
      Assert
        (Run.Stderr = Expected,
         Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Run.Stderr & "]");
      Assert (No_Handler_Ran, Label & ": no handler runs");
   end Assert_Usage_Error;

   type Shapes_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shapes_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Shapes_Test);
   overriding
   procedure Set_Up (T : in out Shapes_Test);
   overriding
   procedure Tear_Down (T : in out Shapes_Test);

   overriding
   function Name (T : Shapes_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostics: rendered constraint errors, rule shapes (FUNC-DIAG-007)");
   end Name;

   overriding
   procedure Set_Up (T : in out Shapes_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Shapes_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unconditional rule (no condition argument involved).
   --  llr_9_val.15, clause "Must_Not_Have (forbid specified arguments)":
   --  --json given makes the rule fail.
   --  llr_15_diagnostics.7, clause "a forbidden argument: the primary span on
   --  it": the primary span covers the --json token.
   ---------------------------------------------------------------------------
   procedure Test_Forbid_Unconditional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.15 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Json : constant Args.Flag_Access := Switch ("json");
   begin
      Root.Add_Flag (App, Json);
      Root.Add_Constraint (App, Rules.Rule (Effects.Must_Not_Have ([Args.To_Argument_Access (Json)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--json"),
         "error: '--json' cannot be used here"
         & LF
         & "  |"
         & LF
         & "  | app --json"
         & LF
         & "  |     ^^^^^^"
         & LF
         & "  = help: remove '--json'"
         & LF,
         "--json");
   end Test_Forbid_Unconditional;

   ---------------------------------------------------------------------------
   --  llr_9_val.13, clause "if an option value matches a condition, require
   --  other options": --age 15 matches '< 18' and so requires one of the two.
   --  llr_9_val.15, clause "Must_Have_One (require at least one argument
   --  present)": the one-of effect.
   --  llr_15_diagnostics.7, clause "a rule whose condition reads a value": the
   --  message states the condition first ("when ..., one of ... is required"),
   --  the value span is secondary and the insertion span primary for the
   --  missing argument.
   ---------------------------------------------------------------------------
   procedure Test_Value_Condition_Requires_One_Of (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13 llr_9_val.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Ssl : constant Args.Flag_Access := Switch ("ssl");
      Dbg : constant Args.Flag_Access := Switch ("debug");
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => +"age", Description => +"age");
   begin
      Root.Add_Flag (App, Ssl);
      Root.Add_Flag (App, Dbg);
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Age_Rules.Make_Less_Than_Condition (Age, 18),
            Effects.Must_Have_One ([Args.To_Argument_Access (Ssl), Args.To_Argument_Access (Dbg)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15"),
         "error: when '--age' < '18', one of '--ssl', '--debug' is required"
         & LF
         & "  |"
         & LF
         & "  | app --age 15"
         & LF
         & "  |           -- ^ add one of them here"
         & LF
         & "  = help: add one of '--ssl', '--debug'"
         & LF,
         "--age 15");
   end Test_Value_Condition_Requires_One_Of;

   ---------------------------------------------------------------------------
   --  Unconditional rule: no option requires another, so the "requires"
   --  bullet is applied only for its insertion and help part.
   --  llr_9_val.15, clause "Must_Have (require all specified arguments
   --  present)": both options missing make the rule fail.
   --  llr_15_diagnostics.7, clause "requires ...: one insertion span for the
   --  rule (labelled 'add them here' for several missing arguments) and one
   --  help line that names every missing argument in declaration order": one
   --  insertion span, one help line naming both missing options.
   ---------------------------------------------------------------------------
   procedure Test_Requires_All_Unconditional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Ssl : constant Args.Flag_Access := Switch ("ssl");
      Dbg : constant Args.Flag_Access := Switch ("debug");
   begin
      Root.Add_Flag (App, Ssl);
      Root.Add_Flag (App, Dbg);
      Root.Add_Constraint
        (App, Rules.Rule (Effects.Must_Have ([Args.To_Argument_Access (Ssl), Args.To_Argument_Access (Dbg)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: '--ssl', '--debug' are required"
         & LF
         & "  |"
         & LF
         & "  | app"
         & LF
         & "  |    ^ add them here"
         & LF
         & "  = help: add '--ssl', '--debug'"
         & LF,
         "no option");
   end Test_Requires_All_Unconditional;

   ---------------------------------------------------------------------------
   --  llr_9_val.3, clause "at-least-one requirements (at least one of a set
   --  present)" under a presence condition, violation case only: --vip present
   --  and neither --json nor --yaml present.
   --  llr_9_val.15, clause "Must_Have_One (require at least one argument
   --  present)".
   --  llr_15_diagnostics.7, clause "requires ...: the primary span on the
   --  option that requires, with one insertion span for the rule (labelled
   --  'add one of them here' when one of several is enough) and one help line
   --  that names every missing argument in declaration order": the primary
   --  span on --vip, the one insertion span and the one help line naming both
   --  candidates.  A single requiring option is present: the
   --  command-line-order clause for several requiring options is not claimed.
   ---------------------------------------------------------------------------
   procedure Test_Requires_One_Of_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.3 llr_9_val.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Vip  : constant Args.Flag_Access := Switch ("vip");
      Json : constant Args.Flag_Access := Switch ("json");
      Yaml : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Flag (App, Vip);
      Root.Add_Flag (App, Json);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Present (Args.To_Argument_Access (Vip)),
            Effects.Must_Have_One ([Args.To_Argument_Access (Json), Args.To_Argument_Access (Yaml)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip"),
         "error: '--vip' requires one of '--json', '--yaml'"
         & LF
         & "  |"
         & LF
         & "  | app --vip"
         & LF
         & "  |     ^^^^^ - add one of them here"
         & LF
         & "  = help: add one of '--json', '--yaml'"
         & LF,
         "--vip");
   end Test_Requires_One_Of_Present;

   ---------------------------------------------------------------------------
   --  llr_9_val.3, clause "mutually exclusive options (which cannot be used
   --  together)": --json and --yaml given together are rejected.
   --  llr_15_diagnostics.7, clause "mutual exclusion and conflict: the primary
   --  span on the occurrence that comes last on the command line, with a
   --  secondary span on each other one labelled 'cannot be used with this'":
   --  --yaml comes first on the command line, so the caret is on --json and
   --  --yaml carries the label.
   ---------------------------------------------------------------------------
   procedure Test_Mutually_Exclusive_Reversed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.3
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Json_F : constant Args.Flag_Access := Switch ("json");
      Yaml_F : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Flag (App, Json_F);
      Root.Add_Flag (App, Yaml_F);
      Root.Add_Constraint
        (App, Rel.Mutually_Exclusive ([Args.To_Argument_Access (Json_F), Args.To_Argument_Access (Yaml_F)]));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--yaml --json"),
         "error: options '--json', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --yaml --json"
         & LF
         & "  |     ------ ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF,
         "--yaml --json");
   end Test_Mutually_Exclusive_Reversed;

   ---------------------------------------------------------------------------
   --  llr_15_diagnostics.7, clause "a condition on a value: a span on the value
   --  token, primary when the value is the fault": --age 17 is the fault, so
   --  its token is the primary span; the presence flag is a secondary span.
   --  llr_15_diagnostics.7, clause "the message of a rule declared with
   --  With_Message is the message line unchanged": the message line is the
   --  rule's own text.  The "spans and labels stay" part of that clause is not
   --  claimed (no labelled span, no no-message baseline).
   --  llr_9_val.13, clause "conditions expressed as comparisons (<)": 17 < 18
   --  matches and the rule applies (only this matching case is asserted).
   --  The AND of the value and the presence test is only the fixture; the
   --  AND clause of llr_9_val.14 is not claimed.
   ---------------------------------------------------------------------------
   procedure Test_Value_Then_Presence_Fault (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Vip_F : constant Args.Flag_Access := Switch ("vip");
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => +"age", Description => +"age");
      Cond  : constant Conds.Condition_Interface_Ref :=
        Conds."and" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Present (Args.To_Argument_Access (Vip_F)));
   begin
      Root.Add_Flag (App, Vip_F);
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), +"VIP members must be adults"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 17 --vip"),
         "error: VIP members must be adults"
         & LF
         & "  |"
         & LF
         & "  | app --age 17 --vip"
         & LF
         & "  |     ----- ^^ -----"
         & LF,
         "--age 17 --vip");
   end Test_Value_Then_Presence_Fault;

   ---------------------------------------------------------------------------
   --  llr_9_val.13, clause "if an option value matches a condition, require
   --  other options": --age 15 matches '< 18' and so requires --ssl.
   --  llr_9_val.15, clause "Must_Have_One (require at least one argument
   --  present)" with one argument.
   --  llr_15_diagnostics.7, clause "a rule whose condition reads a value": the
   --  message states the condition first ("when ..., ... is required"), the
   --  value span is secondary and the insertion span primary for the missing
   --  argument.
   ---------------------------------------------------------------------------
   procedure Test_Value_Condition_Requires_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13 llr_9_val.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Ssl : constant Args.Flag_Access := Switch ("ssl");
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => +"age", Description => +"age");
   begin
      Root.Add_Flag (App, Ssl);
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Must_Have_One ([Args.To_Argument_Access (Ssl)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15"),
         "error: when '--age' < '18', '--ssl' is required"
         & LF
         & "  |"
         & LF
         & "  | app --age 15"
         & LF
         & "  |           -- ^ add it here"
         & LF
         & "  = help: add '--ssl'"
         & LF,
         "--age 15");
   end Test_Value_Condition_Requires_Single;

   ---------------------------------------------------------------------------
   --  llr_9_val.3, clause "dependent options (which require another option to
   --  be present)": --vip present requires --json.
   --  llr_9_val.15, clause "Must_Have_One (require at least one argument
   --  present)" with one argument.
   --  llr_15_diagnostics.7, clause "requires ...: the primary span on the option
   --  that requires, with one insertion span for the rule (labelled 'add it
   --  here' for one missing argument) and one help line that names every
   --  missing argument": the primary span on --vip, the one insertion span and
   --  the one help line naming the single missing option.  A single requiring
   --  option is present: the command-line-order clause for several requiring
   --  options is not claimed.
   ---------------------------------------------------------------------------
   procedure Test_Requires_Single_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.3 llr_9_val.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Vip  : constant Args.Flag_Access := Switch ("vip");
      Json : constant Args.Flag_Access := Switch ("json");
   begin
      Root.Add_Flag (App, Vip);
      Root.Add_Flag (App, Json);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Present (Args.To_Argument_Access (Vip)), Effects.Must_Have_One ([Args.To_Argument_Access (Json)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip"),
         "error: '--vip' requires '--json'"
         & LF
         & "  |"
         & LF
         & "  | app --vip"
         & LF
         & "  |     ^^^^^ - add it here"
         & LF
         & "  = help: add '--json'"
         & LF,
         "--vip");
   end Test_Requires_Single_Present;

   overriding
   procedure Register_Tests (T : in out Shapes_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Forbid_Unconditional'Access, "Forbidden argument, unconditional (FUNC-DIAG-007)");
      Register_Routine
        (T,
         Test_Value_Condition_Requires_One_Of'Access,
         "Value condition requires one of several arguments (FUNC-DIAG-007)");
      Register_Routine
        (T, Test_Requires_All_Unconditional'Access, "Requires all arguments, unconditional (FUNC-DIAG-007)");
      Register_Routine
        (T,
         Test_Requires_One_Of_Present'Access,
         "Presence condition requires one of several arguments (FUNC-DIAG-007)");
      Register_Routine
        (T, Test_Mutually_Exclusive_Reversed'Access, "Mutual exclusion, last occurrence reversed (FUNC-DIAG-007)");
      Register_Routine
        (T, Test_Value_Then_Presence_Fault'Access, "Value and presence rule, the value is the fault (FUNC-DIAG-007)");
      Register_Routine
        (T, Test_Value_Condition_Requires_Single'Access, "Value condition requires a single argument (FUNC-DIAG-007)");
      Register_Routine
        (T, Test_Requires_Single_Present'Access, "Presence condition requires a single argument (FUNC-DIAG-007)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shapes_Test));
      return Result;
   end Suite;

end Aclida_Constraint_Shapes_Tests;
