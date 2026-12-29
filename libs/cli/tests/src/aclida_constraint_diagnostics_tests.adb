-------------------------------------------------------------------------------
--  Aclida_Constraint_Diagnostics_Tests - Rule errors as diagnostics (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-DIAG-007) @relation(FUNC-VAL-003)

with Ada.Strings.Unbounded;
with Aclida.UTF_8;
with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Typed_Constraints;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

with Aclida_Test_Terminal;

package body Aclida_Constraint_Diagnostics_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Diag renames Aclida.CLI.Diagnostics;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;
   package Rel renames Aclida.CLI.Validation.Typed_Relationships;
   package Str is new Aclida.CLI.Types.Constrained.Strings;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Integ renames Aclida_Integration_Support;
   package VP renames Aclida.CLI.Value_Providers;

   use type Root.Exit_Code;

   --  A rule condition that records that it was evaluated, so a test can
   --  prove that a short-circuit skipped a later rule.
   Evaluation_Count : Natural := 0;

   type Recording_Condition is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Recording_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Recording_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Evaluate
     (Self       : Recording_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      Evaluation_Count := Evaluation_Count + 1;
      return True;
   end Evaluate;

   overriding
   function To_String (Self : Recording_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "recording condition";
   end To_String;

   --  Allocator lifted to a function: a type conversion cannot take an
   --  allocator directly.
   function New_Recording_Condition return Cond_If.Condition_Interface_Ref is
   begin
      return new Recording_Condition;
   end New_Recording_Condition;

   LF : constant String := Integ.LF;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Age_Range is range 0 .. 150;

   package Age_Args is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   function Age_Image (V : Age_Range) return Aclida.UTF_8.UTF_8_String
   is (Ada.Strings.Fixed.Trim (V'Image, Ada.Strings.Left));

   package Age_Rules is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => Age_Range,
        Image           => Age_Image,
        Has_Typed_Value => Age_Args.Has_Value,
        Get_Typed_Value => Age_Args.Get_Value);

   --  A configuration provider (a registered Value_Provider, llr_20_shell.3)
   --  that answers one long name with one value and skips every other name.
   type Age_Provider is new VP.Value_Provider with record
      Match_Name : String_Type := +"";
      Answer     : String_Type := +"";
   end record;

   overriding
   function Name (Self : Age_Provider) return Aclida.UTF_8.UTF_8_String
   is ("age-stub");

   overriding
   function Lookup
     (Self : Age_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is (if String_Types.To_UTF_8 (Self.Match_Name) = Long_Name
       then VP.Make_Found (String_Types.To_UTF_8 (Self.Answer))
       else VP.Make_Skipped);

   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => Long, Description => "flag"));

   function Value_Option (Long : String) return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => Long, Description => "option"));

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

   --  An effect whose failure carries no message of its own: the text it
   --  gives is the one Generate_Auto_Message puts before the condition
   type Silent_Effect is new Eff_If.Effect_Interface with record
      Text : String_Type := +"";
   end record;

   overriding
   function Evaluate
     (Self       : Silent_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Aclida.CLI.Validation.Validation_Result
   is (Aclida.CLI.Validation.Validation_Failure (""));

   overriding
   function To_String (Self : Silent_Effect) return Aclida.UTF_8.UTF_8_String
   is (To_UTF_8 (Self.Text));

   function New_Silent_Effect (Text : String_Type) return Eff_If.Effect_Interface_Ref is
   begin
      return new Silent_Effect'(Text => Text);
   end New_Silent_Effect;

   ---------------------------------------------------------------------------
   --  Application-style custom argument types (public polymorphic API)
   ---------------------------------------------------------------------------

   --  A public Option subtype whose dispatching Rejection_Message rejects one
   --  value without raising (A68): the parser emits the standard invalid-value
   --  diagnostic and never calls Add_Value_From_String.
   type Rejecting_Option is new Args.Option with null record;

   overriding
   function Rejection_Message
     (Self : Rejecting_Option; Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Rejection_Message
     (Self : Rejecting_Option; Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self);
   begin
      if Value = "bad" then
         return "rejected value";
      end if;
      return "";
   end Rejection_Message;

   --  A public Option subtype with one malformed declared default: the default
   --  is fed back through Add_Value_From_String, which raises, reaching the
   --  declared-default conversion handler.
   type Bad_Default_Option is new Args.Option with null record;

   overriding
   function Default_Count (Self : access Bad_Default_Option) return Natural;

   overriding
   function Get_Default_Value (Self : access Bad_Default_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Add_Value_From_String
     (Self    : in out Bad_Default_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   function Default_Count (Self : access Bad_Default_Option) return Natural is
      pragma Unreferenced (Self);
   begin
      return 1;
   end Default_Count;

   overriding
   function Get_Default_Value (Self : access Bad_Default_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self, Index);
   begin
      return "bad";
   end Get_Default_Value;

   overriding
   procedure Add_Value_From_String
     (Self    : in out Bad_Default_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      pragma Unreferenced (Self, Value);
   begin
      Outcome := Aclida.CLI.Types.Validation_Failure ("bad default value");
   end Add_Value_From_String;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Constraint_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constraint_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Constraint_Test);
   overriding
   procedure Set_Up (T : in out Constraint_Test);
   overriding
   procedure Tear_Down (T : in out Constraint_Test);

   overriding
   function Name (T : Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostics: constraint errors (FUNC-DIAG-007)");
   end Name;

   overriding
   procedure Set_Up (T : in out Constraint_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Constraint_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   --  FUNC-DIAG-007 AC1: mutual exclusion, primary on the last occurrence
   --  ADR-0041: a value that fails conversion at the argv source is a usage
   --  diagnostic carrying the translated message, not an exception (no
   --  internal-error).
   procedure Test_Argv_Option_Rejected_Value_Is_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Option (App, Age);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age 200");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "a rejected argv value exits 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "value '200' is not an integer in the range 0 .. 150") > 0,
            "the translated diagnostic is printed; stderr: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "internal-error") = 0,
            "a conversion rejection is not a defect; stderr: " & Run.Stderr);
      end;
   end Test_Argv_Option_Rejected_Value_Is_Diagnostic;

   --  The options of an exclusion are named with their non-ASCII long names, octet for octet (ADR-0045, U5e R4).
   procedure Test_Mutually_Exclusive_Non_ASCII_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Cafe   : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      The    : constant String := "th" & Character'Val (16#C3#) & Character'Val (16#A9#);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Cafe_F : constant Args.Flag_Access := Switch (Cafe);
      The_F  : constant Args.Flag_Access := Switch (The);
   begin
      Root.Add_Flag (App, Cafe_F);
      Root.Add_Flag (App, The_F);
      Root.Add_Constraint
        (App, Rel.Mutually_Exclusive ([Args.To_Argument_Access (Cafe_F), Args.To_Argument_Access (The_F)]));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--" & Cafe & " --" & The);
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "an exclusion exits 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index
              (Run.Stderr, "error: options '--" & Cafe & "', '--" & The & "' cannot be used together")
            > 0,
            "the options are named octet for octet; stderr: " & Run.Stderr);
      end;
   end Test_Mutually_Exclusive_Non_ASCII_Names;

   procedure Test_Mutually_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class) is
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
        (Integ.Run_Captured (App, "--json --yaml"),
         "error: options '--json', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --json --yaml"
         & LF
         & "  |     ------ ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF,
         "--json --yaml");
   end Test_Mutually_Exclusive;

   --  Requires: primary on the option that requires, a help for the other
   procedure Test_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.3
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Output : constant Args.Argument_Access := Value_Option ("output");
      Format : constant Args.Argument_Access := Value_Option ("format");
   begin
      Root.Add_Option (App, Output);
      Root.Add_Option (App, Format);
      Root.Add_Constraint (App, Rel.Requires (Output, Format));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--output x"),
         "error: '--output' requires '--format'"
         & LF
         & "  |"
         & LF
         & "  | app --output x"
         & LF
         & "  |     ^^^^^^^^  - add it here"
         & LF
         & "  = help: add '--format'"
         & LF,
         "--output without --format");
   end Test_Requires;

   --  FUNC-DIAG-007 AC2-3: a condition on a value, With_Message kept
   procedure Test_Value_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13 llr_9_val.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Vip_F : constant Args.Flag_Access := Switch ("vip");
      Vip   : constant Args.Argument_Access := Args.To_Argument_Access (Vip_F);
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Cond  : constant Conds.Condition_Interface_Ref :=
        Conds."and" (Conds.Present (Vip), Age_Rules.Make_Less_Than_Condition (Age, 18));
   begin
      Root.Add_Flag (App, Vip_F);
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), "VIP members must be adults"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip --age 17"),
         "error: VIP members must be adults"
         & LF
         & "  |"
         & LF
         & "  | app --vip --age 17"
         & LF
         & "  |     ----- ----- ^^"
         & LF,
         "--vip --age 17");
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--vip --age 21");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "--vip --age 21 runs: " & Run.Stderr);
      end;
   end Test_Value_Condition;

   --  FUNC-VAL-003 AC1 (KI-032): a default does not make an option present
   procedure Test_Default_Not_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Tmp_F  : constant Args.Flag_Access := Switch ("tmp");
      Output : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output", Description => "output", Default => "out");
   begin
      Root.Add_Flag (App, Tmp_F);
      Root.Add_Option (App, Output);
      Root.Add_Constraint
        (App, Rules.Rule (Conds.Present (Args.To_Argument_Access (Tmp_F)), Effects.Must_Not_Have ([Output])));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--tmp");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "--tmp with a default --output runs: " & Run.Stderr);
      end;
      Reset_Spies;
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--tmp --output o"),
         "error: '--output' cannot be used with '--tmp'"
         & LF
         & "  |"
         & LF
         & "  | app --tmp --output o"
         & LF
         & "  |     ----- ^^^^^^^^"
         & LF
         & "  = help: remove '--output'"
         & LF,
         "--tmp --output o");
   end Test_Default_Not_Present;

   --  llr_9_val.4: a declared default does not make an option present, so a
   --  value condition on that option does not fire when it is not on the
   --  command line.
   procedure Test_Default_Value_Condition_Not_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_9_val.13
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "age", Default => 15);
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Fail), "the age must be an adult"));

      --  No --age on the command line: the declared default 15 must not
      --  activate the condition (Has_Typed_Value alone is not presence).
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Success and then Root_Ran, "default is not present: the run proceeds: " & Run.Stderr);
      end;

      --  An explicit value that satisfies the condition still fails.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age 15");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "--age 15: usage error, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "the age must be an adult") > 0,
            "--age 15: the rule message is reported, got" & LF & Run.Stderr);
         Assert (No_Handler_Ran, "--age 15: no handler runs");
      end;
   end Test_Default_Value_Condition_Not_Present;

   --  llr_9_val.4, for a typed (range) rule: a declared default does not make
   --  the option present, while a value from the command line, from the
   --  environment or from a configuration provider (a registered
   --  Value_Provider, llr_20_shell.3) does. The run goes through Root_Command:
   --  the rule, the options, the environment variable and the provider are
   --  registered the public way. The other clauses of llr_9_val.4 are
   --  verified elsewhere: the relationship example ("--port requires
   --  --use-cache") by Test_Requires_Presence_Sources, the Forbids example
   --  (a forbidden --output with a default) by Test_Default_Not_Present; the
   --  rendering of the errors is llr_15_diagnostics.7, not claimed here.
   procedure Test_Range_Rule_Presence_Sources (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4
      pragma Unreferenced (T);
      Message : constant String := "the age is in the restricted range";

      procedure Assert_Rule_Fires (Run : Integ.Captured_Run; Label : String) is
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, Label & ": usage error, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, Message) > 0,
            Label & ": the rule message is reported, got" & LF & Run.Stderr);
         Assert (No_Handler_Ran, Label & ": no handler runs");
      end Assert_Rule_Fires;

      procedure Assert_Rule_Silent (Run : Integ.Captured_Run; Label : String) is
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, Label & ": the run proceeds: " & Run.Stderr);
      end Assert_Rule_Silent;
   begin
      --  An option with a declared default of 30, inside the range 18 .. 65.
      declare
         App : constant Root.Root_Command_Access := New_Plain_App;
         Age : constant Args.Argument_Access :=
           Age_Args.Create_Option (Long_Name => "age", Description => "age", Default => 30);
      begin
         Root.Add_Option (App, Age);
         Root.Add_Constraint
           (App,
            Rules.With_Message (Rules.Rule (Age_Rules.Make_In_Range_Condition (Age, 18, 65), Effects.Fail), Message));

         Assert_Rule_Silent (Integ.Run_Captured (App, ""), "default 30 only");

         Reset_Spies;
         Assert_Rule_Fires (Integ.Run_Captured (App, "--age 30"), "--age 30");

         Reset_Spies;
         Assert_Rule_Silent (Integ.Run_Captured (App, "--age 70"), "--age 70 outside the range");
      end;

      --  An environment variable with a declared default of 30.
      declare
         App : constant Root.Root_Command_Access := New_Plain_App;
         Age : constant Args.Argument_Access :=
           Age_Args.Create_Environment_Variable (Name => "ACLIDA_P7D_RANGE_AGE", Default => 30);
      begin
         Root.Add_Environment_Variable (App, Age);
         Root.Add_Constraint
           (App,
            Rules.With_Message (Rules.Rule (Age_Rules.Make_In_Range_Condition (Age, 18, 65), Effects.Fail), Message));

         Integ.Clear_Env ("ACLIDA_P7D_RANGE_AGE");
         Reset_Spies;
         Assert_Rule_Silent (Integ.Run_Captured (App, ""), "environment variable unset, default 30");

         Integ.Set_Env ("ACLIDA_P7D_RANGE_AGE", "30");
         Reset_Spies;
         Assert_Rule_Fires (Integ.Run_Captured (App, ""), "environment value 30");
      end;

      --  A configuration provider: it gives --age the value 30 in one run,
      --  and does not set --age (it answers another name) in the other, so
      --  only the declared default 30 remains.
      for Provider_Sets_Age in Boolean loop
         declare
            App      : constant Root.Root_Command_Access := New_Plain_App;
            Age      : constant Args.Argument_Access :=
              Age_Args.Create_Option (Long_Name => "age", Description => "age", Default => 30);
            Provider : aliased Age_Provider;
         begin
            Provider.Match_Name := (if Provider_Sets_Age then To_String_Type ("age") else To_String_Type ("other"));
            Provider.Answer := +"30";
            Root.Add_Option (App, Age);
            Root.Register_Value_Provider (App, Provider'Unchecked_Access);
            Root.Add_Constraint
              (App,
               Rules.With_Message
                 (Rules.Rule (Age_Rules.Make_In_Range_Condition (Age, 18, 65), Effects.Fail), Message));

            Reset_Spies;
            if Provider_Sets_Age then
               Assert_Rule_Fires (Integ.Run_Captured (App, ""), "configuration value 30");
            else
               Assert_Rule_Silent (Integ.Run_Captured (App, ""), "configuration without --age, default 30");
            end if;
         end;
      end loop;

      --  A range under an Or: the failing rule collects the arguments it
      --  involves, which evaluates the range as a Boolean on the absent option.
      declare
         App   : constant Root.Root_Command_Access := New_Plain_App;
         Vip_F : constant Args.Flag_Access := Switch ("vip");
         Age   : constant Args.Argument_Access :=
           Age_Args.Create_Option (Long_Name => "age", Description => "age", Default => 30);
      begin
         Root.Add_Flag (App, Vip_F);
         Root.Add_Option (App, Age);
         Root.Add_Constraint
           (App,
            Rules.With_Message
              (Rules.Rule
                 (Conds."or"
                    (Age_Rules.Make_In_Range_Condition (Age, 18, 65), Conds.Present (Args.To_Argument_Access (Vip_F))),
                  Effects.Fail),
               Message));

         Reset_Spies;
         Assert_Rule_Silent (Integ.Run_Captured (App, ""), "neither side present: default 30 only");

         Reset_Spies;
         Assert_Rule_Fires (Integ.Run_Captured (App, "--vip"), "--vip with the default age");
         Reset_Spies;
         Assert_Rule_Fires (Integ.Run_Captured (App, "--age 30"), "--age 30 under an Or");
      end;
   end Test_Range_Rule_Presence_Sources;

   --  llr_9_val.4, its relationship example through Root_Command: "--port
   --  requires --use-cache" is not satisfied by the declared default of
   --  --use-cache, and is satisfied when the environment variable bound to
   --  --use-cache is set, when a configuration provider (a registered
   --  Value_Provider, llr_20_shell.3) gives --use-cache a value, or when
   --  --use-cache is on the command line.
   procedure Test_Requires_Presence_Sources (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4
      pragma Unreferenced (T);
      Env_Name : constant String := "ACLIDA_P7D_USE_CACHE";

      function New_Requires_App return Root.Root_Command_Access is
         App       : constant Root.Root_Command_Access := New_Plain_App;
         Port      : constant Args.Argument_Access := Value_Option ("port");
         Use_Cache : constant Args.Argument_Access :=
           String_Args.Create_Option (Long_Name => "use-cache", Description => "cache", Default => "yes");
      begin
         Args.Set_Env_Name (Use_Cache.all, Env_Name);
         Root.Add_Option (App, Port);
         Root.Add_Option (App, Use_Cache);
         Root.Add_Constraint (App, Rel.Requires (Port, Use_Cache));
         return App;
      end New_Requires_App;

      procedure Assert_Satisfied (Run : Integ.Captured_Run; Label : String) is
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, Label & ": the requirement holds: " & Run.Stderr);
      end Assert_Satisfied;
   begin
      Integ.Clear_Env (Env_Name);

      --  Only the declared default of --use-cache: the requirement fails.
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (New_Requires_App, "--port 80");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "default only: usage error, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "error: '--port' requires '--use-cache'") = 1,
            "default only: the requirement is reported, got" & LF & Run.Stderr);
         Assert (No_Handler_Ran, "default only: no handler runs");
      end;

      Reset_Spies;
      Assert_Satisfied (Integ.Run_Captured (New_Requires_App, "--port 80 --use-cache no"), "command line");

      Integ.Set_Env (Env_Name, "no");
      Reset_Spies;
      Assert_Satisfied (Integ.Run_Captured (New_Requires_App, "--port 80"), "bound environment variable");
      Integ.Clear_Env (Env_Name);

      declare
         App      : constant Root.Root_Command_Access := New_Requires_App;
         Provider : aliased Age_Provider;
      begin
         Provider.Match_Name := +"use-cache";
         Provider.Answer := +"no";
         Root.Register_Value_Provider (App, Provider'Unchecked_Access);
         Reset_Spies;
         Assert_Satisfied (Integ.Run_Captured (App, "--port 80"), "configuration provider");
      end;
   end Test_Requires_Presence_Sources;

   --  llr_9_val.16: a rule marked As_Warning is reported on stderr but does
   --  not block the run; an error rule still returns the usage code.
   procedure Test_Warning_Rule_Does_Not_Block (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Vip_F : constant Args.Flag_Access := Switch ("vip");
   begin
      Root.Add_Flag (App, Vip_F);
      Root.Add_Constraint
        (App,
         Rules.As_Warning
           (Rules.With_Message
              (Rules.Rule (Conds.Present (Args.To_Argument_Access (Vip_F)), Effects.Fail), "vip is deprecated")));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--vip");
      begin
         Assert (Run.Code = Root.Exit_Success, "warning does not block: exit 0, got" & Run.Code'Image);
         Assert (Root_Ran, "warning: the handler runs");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "warning: vip is deprecated") = 1,
            "warning is printed on stderr, got" & LF & Run.Stderr);
      end;

      --  The same shape without As_Warning still blocks with the usage code.
      Reset_Spies;
      declare
         Err_App : constant Root.Root_Command_Access := New_Plain_App;
         Err_F   : constant Args.Flag_Access := Switch ("vip");
      begin
         Root.Add_Flag (Err_App, Err_F);
         Root.Add_Constraint
           (Err_App,
            Rules.With_Message
              (Rules.Rule (Conds.Present (Args.To_Argument_Access (Err_F)), Effects.Fail), "vip is deprecated"));
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (Err_App, "--vip");
         begin
            Assert (Run.Code = Root.Exit_Usage_Error, "error rule blocks: usage code, got" & Run.Code'Image);
            Assert (No_Handler_Ran, "error rule: no handler runs");
         end;
      end;
   end Test_Warning_Rule_Does_Not_Block;

   --  Must_Have_One without a condition token: the insertion point is the
   --  primary span, the wording says "one of"
   procedure Test_Requires_One_Of (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.15
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Ssl_F : constant Args.Flag_Access := Switch ("ssl");
      Dbg_F : constant Args.Flag_Access := Switch ("debug");
   begin
      Root.Add_Flag (App, Ssl_F);
      Root.Add_Flag (App, Dbg_F);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Always, Effects.Must_Have_One ([Args.To_Argument_Access (Ssl_F), Args.To_Argument_Access (Dbg_F)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: one of '--ssl', '--debug' is required"
         & LF
         & "  |"
         & LF
         & "  | app"
         & LF
         & "  |    ^ add one of them here"
         & LF
         & "  = help: add one of '--ssl', '--debug'"
         & LF,
         "no option");
   end Test_Requires_One_Of;

   --  Forbids under a condition on a value: the secondary span is on the
   --  value, and a note shows the condition
   procedure Test_Forbids_Value_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Night_F : constant Args.Flag_Access := Switch ("nightclub");
      Age     : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Flag (App, Night_F);
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Must_Not_Have ([Args.To_Argument_Access (Night_F)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15 --nightclub"),
         "error: when '--age' < '18', '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --age 15 --nightclub"
         & LF
         & "  |           -- ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "--age 15 --nightclub");
   end Test_Forbids_Value_Condition;

   --  Requires under a condition on a value: the message says when, the
   --  insertion point is the primary span, the value a secondary one
   procedure Test_Requires_Value_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Age      : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Guardian : constant Args.Argument_Access := Value_Option ("guardian");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Option (App, Guardian);
      Root.Add_Constraint
        (App, Rules.Rule (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Must_Have ([Guardian])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15"),
         "error: when '--age' < '18', '--guardian' is required"
         & LF
         & "  |"
         & LF
         & "  | app --age 15"
         & LF
         & "  |           -- ^ add it here"
         & LF
         & "  = help: add '--guardian'"
         & LF,
         "--age 15");
   end Test_Requires_Value_Condition;

   --  Several forbidden arguments: the primary span is on the first of them
   --  in command-line order, not in rule order (D-c)
   procedure Test_Several_Forbidden_Primary_Is_First_In_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Trigger : constant Args.Flag_Access := Switch ("trigger");
      Alpha   : constant Args.Flag_Access := Switch ("alpha");
      Beta    : constant Args.Flag_Access := Switch ("beta");
   begin
      Root.Add_Flag (App, Trigger);
      Root.Add_Flag (App, Alpha);
      Root.Add_Flag (App, Beta);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Present (Args.To_Argument_Access (Trigger)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Alpha), Args.To_Argument_Access (Beta)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--beta --alpha --trigger"),
         "error: '--alpha', '--beta' cannot be used with '--trigger'"
         & LF
         & "  |"
         & LF
         & "  | app --beta --alpha --trigger"
         & LF
         & "  |     ^^^^^^ ------- ---------"
         & LF
         & "  = help: remove '--alpha', '--beta'"
         & LF,
         "--beta --alpha --trigger");
   end Test_Several_Forbidden_Primary_Is_First_In_Command_Line;

   --  Several forbidden arguments already in rule order: the first of them
   --  in command-line order is also the first in rule order (D-c)
   procedure Test_Several_Forbidden_Primary_In_Rule_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Trigger : constant Args.Flag_Access := Switch ("trigger");
      Alpha   : constant Args.Flag_Access := Switch ("alpha");
      Beta    : constant Args.Flag_Access := Switch ("beta");
   begin
      Root.Add_Flag (App, Trigger);
      Root.Add_Flag (App, Alpha);
      Root.Add_Flag (App, Beta);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Present (Args.To_Argument_Access (Trigger)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Alpha), Args.To_Argument_Access (Beta)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--alpha --beta --trigger"),
         "error: '--alpha', '--beta' cannot be used with '--trigger'"
         & LF
         & "  |"
         & LF
         & "  | app --alpha --beta --trigger"
         & LF
         & "  |     ^^^^^^^ ------ ---------"
         & LF
         & "  = help: remove '--alpha', '--beta'"
         & LF,
         "--alpha --beta --trigger");
   end Test_Several_Forbidden_Primary_In_Rule_Order;

   --  Several requiring options: the primary span is on the first of them in
   --  command-line order, not in rule order (D-c)
   procedure Test_Several_Requirers_Primary_Is_First_In_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Alpha : constant Args.Flag_Access := Switch ("alpha");
      Beta  : constant Args.Flag_Access := Switch ("beta");
      Gamma : constant Args.Flag_Access := Switch ("gamma");
   begin
      Root.Add_Flag (App, Alpha);
      Root.Add_Flag (App, Beta);
      Root.Add_Flag (App, Gamma);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds."and"
              (Conds.Present (Args.To_Argument_Access (Alpha)), Conds.Present (Args.To_Argument_Access (Beta))),
            Effects.Must_Have ([Args.To_Argument_Access (Gamma)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--beta --alpha"),
         "error: '--alpha', '--beta' requires '--gamma'"
         & LF
         & "  |"
         & LF
         & "  | app --beta --alpha"
         & LF
         & "  |     ^^^^^^ ------- - add it here"
         & LF
         & "  = help: add '--gamma'"
         & LF,
         "--beta --alpha");
   end Test_Several_Requirers_Primary_Is_First_In_Command_Line;

   --  A condition on a value with a With_Message text and a missing argument:
   --  the insertion point is the primary span, the value a secondary one (D-d)
   procedure Test_Value_Rule_With_Message_Missing_Insertion_Is_Primary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Age      : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Guardian : constant Args.Argument_Access := Value_Option ("guardian");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Option (App, Guardian);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Must_Have ([Guardian])),
            "a minor needs a guardian"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15"),
         "error: a minor needs a guardian"
         & LF
         & "  |"
         & LF
         & "  | app --age 15"
         & LF
         & "  |           -- ^ add it here"
         & LF
         & "  = help: add '--guardian'"
         & LF,
         "--age 15 with a message");
   end Test_Value_Rule_With_Message_Missing_Insertion_Is_Primary;

   --  A condition on a value with neither a forbidden nor a missing argument:
   --  the message states the condition first (D-e)
   procedure Test_Value_Condition_Without_Target_States_Condition_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.Rule (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Fail));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 5"),
         "error: when '--age' < '18', the command line is not allowed"
         & LF
         & "  |"
         & LF
         & "  | app --age 5"
         & LF
         & "  |     ----- ^"
         & LF,
         "--age 5");
   end Test_Value_Condition_Without_Target_States_Condition_First;

   --  llr_15_diagnostics.7: a failed effect with no message of its own reads
   --  as its text, then the condition
   procedure Test_Silent_Effect_Failure_Names_Effect_Then_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Vip : constant Args.Flag_Access := Switch ("vip");
   begin
      Root.Add_Flag (App, Vip);
      Root.Add_Constraint
        (App, Rules.Rule (Conds.Present (Args.To_Argument_Access (Vip)), New_Silent_Effect (+"the vip is refused")));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip"),
         "error: the vip is refused when '--vip' is present"
         & LF
         & "  |"
         & LF
         & "  | app --vip"
         & LF
         & "  |     ^^^^^"
         & LF,
         "--vip with a silent effect");
   end Test_Silent_Effect_Failure_Names_Effect_Then_Condition;

   --  llr_15_diagnostics.7: the internal unconditional-failure text, with no
   --  message of its own, reads as "this combination is not allowed"
   procedure Test_Silent_Unconditional_Failure_Reads_As_Not_Allowed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Vip : constant Args.Flag_Access := Switch ("vip");
   begin
      Root.Add_Flag (App, Vip);
      Root.Add_Constraint
        (App, Rules.Rule (Conds.Present (Args.To_Argument_Access (Vip)), New_Silent_Effect (+"unconditional failure")));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip"),
         "error: this combination is not allowed: '--vip' is present"
         & LF
         & "  |"
         & LF
         & "  | app --vip"
         & LF
         & "  |     ^^^^^"
         & LF,
         "--vip with the unconditional failure text");
   end Test_Silent_Unconditional_Failure_Reads_As_Not_Allowed;

   --  C.1 cas 1: Not (age < 18) forbids --nightclub, --age absent. The absence
   --  is named by its own text and gets no span; the forbidden argument is primary
   procedure Test_Not_Comparison_Absent_Option_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: when '--age' is absent, '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "--nightclub with --age absent");
   end Test_Not_Comparison_Absent_Option_Is_Named;

   --  C.1 cas 9: a declared default does not make --age present, so the
   --  absence named in the message is the one of a rule on a defaulted option
   procedure Test_Declared_Default_Absent_Is_Named_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "age", Default => 30);
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: when '--age' is absent, '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "declared default 30, --nightclub");
   end Test_Declared_Default_Absent_Is_Named_Absent;

   --  C.1 cas 7: Absent (x) forbids --y; the absence is named, --y is primary
   procedure Test_Direct_Absent_Condition_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Flag_Access := Switch ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Flag (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Absent (Args.To_Argument_Access (X)), Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "--y with --x absent");
   end Test_Direct_Absent_Condition_Is_Named;

   --  C.1 cas 8 (F4): Not (Not (Present a)) folds to Present a, so it renders
   --  exactly as "--b cannot be used with --a" (corrected in E3 by the
   --  orchestrator: a double negation is a presence; the "when" form was not
   --  a requirement); the present condition word is a secondary span without label
   procedure Test_Double_Negation_Text_Is_Folded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      A   : constant Args.Flag_Access := Switch ("a");
      B   : constant Args.Flag_Access := Switch ("b");
   begin
      Root.Add_Flag (App, A);
      Root.Add_Flag (App, B);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Conds.Make_Not_Condition (Conds.Present (Args.To_Argument_Access (A)))),
            Effects.Must_Not_Have ([Args.To_Argument_Access (B)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--a --b"),
         "error: '--b' cannot be used with '--a'"
         & LF
         & "  |"
         & LF
         & "  | app --a --b"
         & LF
         & "  |     --- ^^^"
         & LF
         & "  = help: remove '--b'"
         & LF,
         "--a --b under not not");
   end Test_Double_Negation_Text_Is_Folded;

   --  C.1 cas 4: Not (And (Present a, Present b)) forbids --publish, --b absent.
   --  Only the failing operand is named; the present --a gets no span
   procedure Test_Not_And_Names_Only_Failing_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      A       : constant Args.Flag_Access := Switch ("a");
      B       : constant Args.Flag_Access := Switch ("b");
      Publish : constant Args.Flag_Access := Switch ("publish");
   begin
      Root.Add_Flag (App, A);
      Root.Add_Flag (App, B);
      Root.Add_Flag (App, Publish);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition
              (Conds."and" (Conds.Present (Args.To_Argument_Access (A)), Conds.Present (Args.To_Argument_Access (B)))),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Publish)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--a --publish"),
         "error: when '--b' is absent, '--publish' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --a --publish"
         & LF
         & "  |         ^^^^^^^^^"
         & LF
         & "  = help: remove '--publish'"
         & LF,
         "--a --publish, --b absent");
   end Test_Not_And_Names_Only_Failing_Operand;

   --  C.1 cas 12: Not (age < 18) forbids --a and --b, --age absent. The primary
   --  span is on the first forbidden argument in command-line order, --b here
   procedure Test_Two_Forbidden_Primary_Is_First_On_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      A   : constant Args.Flag_Access := Switch ("a");
      B   : constant Args.Flag_Access := Switch ("b");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, A);
      Root.Add_Flag (App, B);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (A), Args.To_Argument_Access (B)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--b --a"),
         "error: when '--age' is absent, '--a', '--b' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --b --a"
         & LF
         & "  |     ^^^ ---"
         & LF
         & "  = help: remove '--a', '--b'"
         & LF,
         "--b --a, --age absent");
   end Test_Two_Forbidden_Primary_Is_First_On_Command_Line;

   --  llr_9_val.4 and llr_15_diagnostics.7 (Rule_Text): a presence test that
   --  the value test does not imply is kept in front of a negated value test
   procedure Test_Rule_Text_Keeps_Presence_Under_Negated_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age  : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Cond : constant Cond_If.Condition_Interface_Ref :=
        Conds."and" (Conds.Present (Age), Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)));
   begin
      Assert_Text
        (Conds.Rule_Text (Cond.all),
         "'--age' is present and not ('--age' < '18')",
         "Rule_Text of a presence and a negated value");
   end Test_Rule_Text_Keeps_Presence_Under_Negated_Value;

   --  S5c (O-U5b-24): the string conditions store their values as UTF-8; their
   --  renderings and Rule_Text are byte-exact for a non-ASCII value.
   procedure Test_String_Conditions_Render_UTF_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rendu UTF-8 exact des conditions chaine (S5c, O-U5b-24)
      pragma Unreferenced (T);
      Accent      : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      City        : constant Args.Argument_Access := Str.Create_Option (Long_Name => "city");
      Equal_Cond  : constant Cond_If.Condition_Interface_Ref := Str.Constraints (City).Equals ("caf" & Accent);
      Prefix_Cond : constant Cond_If.Condition_Interface_Ref := Str.Constraints (City).Starts_With (Accent & "x");
   begin
      Assert_Text (Equal_Cond.To_String, "'--city' = 'caf" & Accent & "'", "Equals renders its UTF-8 value");
      Assert_Text
        (Prefix_Cond.To_String,
         "the value of '--city' starts with '" & Accent & "x'",
         "Starts_With renders its UTF-8 pattern");
      Assert_Text
        (Conds.Rule_Text (Prefix_Cond.all),
         "the value of '--city' starts with '" & Accent & "x'",
         "Rule_Text of a string condition");
      Assert (Equal_Cond.Get_Primary_Option_Name = "city", "Get_Primary_Option_Name is the option name");
   end Test_String_Conditions_Render_UTF_8;

   --  C.1 cas 1 with a range: Not (age in 18 .. 65) forbids --nightclub, --age absent
   procedure Test_Range_Absent_Option_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_In_Range_Condition (Age, 18, 65)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: when '--age' is absent, '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "range, --nightclub with --age absent");
   end Test_Range_Absent_Option_Is_Named;

   --  C.1 cas 3: Not (Present config) requires --profile; no argument on the
   --  command line, the absence is named and the insertion point is primary
   procedure Test_Not_Present_Requires_Names_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Config  : constant Args.Argument_Access := Value_Option ("config");
      Profile : constant Args.Argument_Access := Value_Option ("profile");
   begin
      Root.Add_Option (App, Config);
      Root.Add_Option (App, Profile);
      Root.Add_Constraint
        (App, Rules.Rule (Conds.Make_Not_Condition (Conds.Present (Config)), Effects.Must_Have ([Profile])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: when '--config' is absent, '--profile' is required"
         & LF
         & "  |"
         & LF
         & "  | app"
         & LF
         & "  |    ^ add it here"
         & LF
         & "  = help: add '--profile'"
         & LF,
         "no argument, --config absent");
   end Test_Not_Present_Requires_Names_Absence;

   --  C.1 cas 2: Not (age < 18) with --age 30 present keeps the rule text; the
   --  value is the secondary span, the forbidden argument the primary one
   procedure Test_Not_Comparison_Present_Value_States_Negated_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 30 --nightclub"),
         "error: when not ('--age' < '18'), '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --age 30 --nightclub"
         & LF
         & "  |           -- ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "--age 30 --nightclub");
   end Test_Not_Comparison_Present_Value_States_Negated_Condition;

   --  C.1 cas 10: --age comes from its environment variable, so its value has
   --  no command-line token: the value gets no span, the forbidden argument does
   procedure Test_Environment_Value_Has_No_Token_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.4 llr_15_diagnostics.16
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Args.Set_Env_Name (Age.all, "APP_AGE");
      Integ.Set_Env ("APP_AGE", "30");
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: when not ('--age' < '18'), '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "--age from APP_AGE, --nightclub");
   end Test_Environment_Value_Has_No_Token_Span;

   --  C.1 cas 11: a With_Message text replaces the message line; the absence
   --  it does not name is stated in a note, the forbidden argument keeps the span
   procedure Test_With_Message_Absent_Cause_Is_Noted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule
              (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
               Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])),
            "custom"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: custom"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF
         & "  = note: '--age' is absent"
         & LF,
         "With_Message, --age absent");
   end Test_With_Message_Absent_Cause_Is_Noted;

   --  A With_Message text that names the absent argument: the absence is not
   --  noted again (C.1 cas 11)
   procedure Test_With_Message_Naming_Absent_Adds_No_Note (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule
              (Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age, 18)),
               Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])),
            "custom with --age"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--nightclub"),
         "error: custom with --age"
         & LF
         & "  |"
         & LF
         & "  | app --nightclub"
         & LF
         & "  |     ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "With_Message naming --age: no note");
   end Test_With_Message_Naming_Absent_Adds_No_Note;

   --  An exclusion (two present options) under a condition on a value: the
   --  rule has neither a forbidden nor a missing argument, so the message
   --  states the condition (llr_15_diagnostics.7)
   procedure Test_Exclusion_Under_Value_Condition_States_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      A   : constant Args.Flag_Access := Switch ("a");
      B   : constant Args.Flag_Access := Switch ("b");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, A);
      Root.Add_Flag (App, B);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Age_Rules.Make_Less_Than_Condition (Age, 18),
            Effects.Must_Have_Exactly_One ([Args.To_Argument_Access (A), Args.To_Argument_Access (B)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age 15 --a --b"),
         "error: when '--age' < '18', the command line is not allowed"
         & LF
         & "  |"
         & LF
         & "  | app --age 15 --a --b"
         & LF
         & "  |     ----- ^^ --- ---"
         & LF,
         "--age 15 with --a and --b");
   end Test_Exclusion_Under_Value_Condition_States_Condition;

   --  The text and the referenced arguments of an exactly-one effect (U5b coverage).
   procedure Test_Must_Have_Exactly_One_Text_And_References (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: wording and referenced arguments of the exactly-one effect; llr_9_val.3 names only the relations
      pragma Unreferenced (T);
      Alpha : constant Args.Flag_Access := Switch ("alpha");
      Beta  : constant Args.Flag_Access := Switch ("beta");
      Eff   : constant Effects.Effect_Interface_Ref :=
        Effects.Must_Have_Exactly_One ([Args.To_Argument_Access (Alpha), Args.To_Argument_Access (Beta)]);
      Refs  : constant Eff_If.String_Type_Array := Eff_If.Get_Referenced_Arguments (Eff.all);
      Text  : constant String := Eff_If.To_String (Eff.all);
   begin
      Assert (Natural (Eff_If.Text_Vectors.Length (Refs)) = 2, "the effect references its two arguments");
      Assert (Eff_If.Text_Vectors.Element (Refs, 1) = "alpha", "the first referenced argument is alpha");
      Assert (Eff_If.Text_Vectors.Element (Refs, 2) = "beta", "the second referenced argument is beta");
      Assert
        (Ada.Strings.Fixed.Index (Text, "exactly one of") > 0
         and then Ada.Strings.Fixed.Index (Text, "must be present") > 0,
         "the text states that exactly one of the arguments must be present, got: " & Text);
      Assert
        (Ada.Strings.Fixed.Index (Text, "alpha") > 0 and then Ada.Strings.Fixed.Index (Text, "beta") > 0,
         "the text names both arguments, got: " & Text);
   end Test_Must_Have_Exactly_One_Text_And_References;

   --  C.1 cas 4 for string leaves: Not (Equals / Length / Starts_With) on an
   --  absent --x names the absence, as the comparison does (llr_9_val.4)
   procedure Test_String_Equals_Absent_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Argument_Access := Value_Option ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Option (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (String_Args.Constraints (X).Equals ("v")),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "Equals, --x absent");
   end Test_String_Equals_Absent_Is_Named;

   procedure Test_String_Length_Absent_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Argument_Access := Value_Option ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Option (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (String_Args.Constraints (X).Length_Less_Than (3)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "Length, --x absent");
   end Test_String_Length_Absent_Is_Named;

   --  C.1 string leaf String_Pattern (Starts_With builds one)
   procedure Test_String_Pattern_Absent_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Argument_Access := Value_Option ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Option (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (String_Args.Constraints (X).Starts_With ("v")),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "Starts_With, --x absent");
   end Test_String_Pattern_Absent_Is_Named;

   procedure Test_String_One_Of_Absent_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      X       : constant Args.Argument_Access := Value_Option ("x");
      Y       : constant Args.Flag_Access := Switch ("y");
      Allowed : String_Args.Value_Vector := String_Args.No_Implicit_Values;
   begin
      String_Args.Value_Vectors.Append (Allowed, "v");
      Root.Add_Option (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (String_Args.Constraints (X).One_Of (Allowed)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "One_Of, --x absent");
   end Test_String_One_Of_Absent_Is_Named;

   procedure Test_String_Char_Set_Absent_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Argument_Access := Value_Option ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Option (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition (String_Args.Constraints (X).Only_Characters ("ab")),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "Char_Set, --x absent");
   end Test_String_Char_Set_Absent_Is_Named;

   --  Or (Always, extension) in a failed rule: the extension after a True
   --  operand is short-circuited, so it is not evaluated (llr_9_val.37)
   procedure Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Constraint (App, Rules.Rule (Conds."or" (Conds.Always, New_Recording_Condition), Effects.Fail));
      Evaluation_Count := 0;
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: the command line does not satisfy a constraint when (always) or (recording condition)" & LF,
         "Or (always, extension), failed rule");
      Assert (Evaluation_Count = 0, "the extension after a True operand is not evaluated");
   end Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule;

   --  Or (extension, Always) in a failed rule: the extension is evaluated once
   procedure Test_Or_Operand_Evaluated_Once_In_Failed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Constraint (App, Rules.Rule (Conds."or" (New_Recording_Condition, Conds.Always), Effects.Fail));
      Evaluation_Count := 0;
      Assert_Usage_Error
        (Integ.Run_Captured (App, ""),
         "error: the command line does not satisfy a constraint when (recording condition) or (always)" & LF,
         "Or (extension, always), failed rule");
      Assert (Evaluation_Count = 1, "the extension of an Or is evaluated once, got" & Evaluation_Count'Image);
   end Test_Or_Operand_Evaluated_Once_In_Failed_Rule;

   --  Not (And (Unknown, False)): the conversion of --age failed, so Age is
   --  Unknown; And is False because --b is absent; only the False operand is named
   procedure Test_Not_And_Unknown_False_Names_Only_False_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      B     : constant Args.Flag_Access := Switch ("b");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, B);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition
              (Conds."and" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Present (Args.To_Argument_Access (B)))),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age not-a-number --nightclub"),
         "error: value 'not-a-number' is not an integer in the range 0 .. 150"
         & LF
         & "  |"
         & LF
         & "  | app --age not-a-number --nightclub"
         & LF
         & "  |     ----- ^^^^^^^^^^^^"
         & LF
         & LF
         & "error: when '--b' is absent, '--nightclub' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --age not-a-number --nightclub"
         & LF
         & "  |                        ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "Not (And (Unknown, False)), --b absent");
   end Test_Not_And_Unknown_False_Names_Only_False_Operand;

   --  Exactly_One with a condition on --c: the failed effect names only its
   --  candidates; --c is not a witness of the effect (écart #6)
   procedure Test_Exactly_One_Conflict_Excludes_Condition_Witness (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      C   : constant Args.Flag_Access := Switch ("c");
      A   : constant Args.Flag_Access := Switch ("a");
      B   : constant Args.Flag_Access := Switch ("b");
   begin
      Root.Add_Flag (App, C);
      Root.Add_Flag (App, A);
      Root.Add_Flag (App, B);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Present (Args.To_Argument_Access (C)),
            Effects.Must_Have_Exactly_One ([Args.To_Argument_Access (A), Args.To_Argument_Access (B)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--c --a --b"),
         "error: options '--a', '--b' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --c --a --b"
         & LF
         & "  |         --- ^^^"
         & LF
         & "  |         |"
         & LF
         & "  |         cannot be used with this"
         & LF,
         "--c --a --b");
   end Test_Exactly_One_Conflict_Excludes_Condition_Witness;

   --  llr_9_val.17 probe (F5): can a string leaf read a failed conversion? An
   --  invalid UTF-8 argument is accepted (U+FFFD ingress), no conversion
   --  fails: each leaf evaluates normally, so no run is blocked
   procedure Test_String_Conversion_Failure_Reachability (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      Bad : constant String := "--x " & Character'Val (16#FF#);

      Allowed : String_Args.Value_Vector := String_Args.No_Implicit_Values;

      procedure Check_Leaf (Kind : Positive; Label : String) is
         App  : constant Root.Root_Command_Access := New_Plain_App;
         X    : constant Args.Argument_Access := Value_Option ("x");
         Cond : Cond_If.Condition_Interface_Ref;
      begin
         Root.Add_Option (App, X);
         case Kind is
            when 1      =>
               Cond := String_Args.Constraints (X).Equals ("v");

            when 2      =>
               Cond := String_Args.Constraints (X).Length_Less_Than (1);

            when 3      =>
               Cond := String_Args.Constraints (X).Starts_With ("v");

            when 4      =>
               Cond := String_Args.Constraints (X).One_Of (Allowed);

            when others =>
               Cond := String_Args.Constraints (X).Only_Characters ("ab");
         end case;
         Root.Add_Constraint (App, Rules.Rule (Cond, Effects.Fail));
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Bad);
         begin
            Assert
              (Run.Code = Root.Exit_Success and then Root_Ran and then Run.Stderr'Length = 0,
               Label & ": not blocked, got " & Run.Code'Image & " " & Run.Stderr);
         end;
      end Check_Leaf;
   begin
      String_Args.Value_Vectors.Append (Allowed, "v");
      Check_Leaf (1, "Equals");
      Check_Leaf (2, "Length");
      Check_Leaf (3, "Pattern");
      Check_Leaf (4, "One_Of");
      Check_Leaf (5, "Char_Set");
   end Test_String_Conversion_Failure_Reachability;

   function Img (I : Positive) return String
   is (Ada.Strings.Fixed.Trim (I'Image, Ada.Strings.Left));

   --  U+2026 HORIZONTAL ELLIPSIS, as the diagnostic renders it (UTF-8)
   Ellipsis : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  And of Count present arguments, the forbidden target --t last on the
   --  command line: the failed effect names the target with every witness
   procedure Check_Witnesses_Keep_Target (Count : Positive; Expected : String; Label : String) is
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Target : constant Args.Flag_Access := Switch ("t");
      Flags  : array (1 .. Count) of Args.Flag_Access;
      Cond   : Cond_If.Condition_Interface_Ref;
      Argv   : Integ.Native.Vector;
   begin
      for I in 1 .. Count loop
         Flags (I) := Switch ("o" & Img (I));
         Root.Add_Flag (App, Flags (I));
         Integ.Native.Append (Argv, "--o" & Img (I));
      end loop;
      Root.Add_Flag (App, Target);
      Integ.Native.Append (Argv, "--t");
      Cond := Conds.Present (Args.To_Argument_Access (Flags (1)));
      for I in 2 .. Count loop
         Cond := Conds."and" (Cond, Conds.Present (Args.To_Argument_Access (Flags (I))));
      end loop;
      Root.Add_Constraint (App, Rules.Rule (Cond, Effects.Must_Not_Have ([Args.To_Argument_Access (Target)])));
      Assert_Usage_Error (Integ.Run_Captured (App, Argv), Expected, Label);
   end Check_Witnesses_Keep_Target;

   --  llr_15_diagnostics.18 (non-regression, the largest case HEAD keeps): fifteen
   --  witnesses and the forbidden target are all named (16 entries of the list)
   procedure Test_Fifteen_Witnesses_Keep_Forbidden_Target (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.18
      pragma Unreferenced (T);
   begin
      Check_Witnesses_Keep_Target
        (15,
         "error: '--t' cannot be used with '--o1', '--o2', '--o3', '--o4', '--o5', '--o6', '--o7', '--o8', '--o9',"
         & " '--o10', '--o11', '--o12', '--o13', '--o14', '--o15'"
         & LF
         & "  |"
         & LF
         & "  | "
         & Ellipsis
         & " --o3 --o4 --o5 --o6 --o7 --o8 --o9 --o10 --o11 --o12 --o13 --o14 --o15 --t"
         & LF
         & "  |   ---- ---- ---- ---- ---- ---- ---- ----- ----- ----- ----- ----- ----- ^^^"
         & LF
         & "  = help: remove '--t'"
         & LF
         & "  = note: related token: --o1"
         & LF
         & "  = note: related token: --o2"
         & LF,
         "fifteen witnesses");
   end Test_Fifteen_Witnesses_Keep_Forbidden_Target;

   --  llr_15_diagnostics.18 (D-m): sixteen witnesses and the forbidden target,
   --  extrapolated from the fifteen-witness rendering: the window starts at
   --  column 19 (the space after --o3), the notes name the three witnesses it leaves out
   procedure Test_Sixteen_Witnesses_Keep_Effect_Target (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.18
      pragma Unreferenced (T);
   begin
      Check_Witnesses_Keep_Target
        (16,
         "error: '--t' cannot be used with '--o1', '--o2', '--o3', '--o4', '--o5', '--o6', '--o7', '--o8', '--o9',"
         & " '--o10', '--o11', '--o12', '--o13', '--o14', '--o15', '--o16'"
         & LF
         & "  |"
         & LF
         & "  | "
         & Ellipsis
         & "--o4 --o5 --o6 --o7 --o8 --o9 --o10 --o11 --o12 --o13 --o14 --o15 --o16 --t"
         & LF
         & "  |  ---- ---- ---- ---- ---- ---- ----- ----- ----- ----- ----- ----- ----- ^^^"
         & LF
         & "  = help: remove '--t'"
         & LF
         & "  = note: related token: --o1"
         & LF
         & "  = note: related token: --o2"
         & LF
         & "  = note: related token: --o3"
         & LF,
         "sixteen witnesses");
   end Test_Sixteen_Witnesses_Keep_Effect_Target;

   --  llr_15_diagnostics.18 (D-m): seventeen witnesses; the window starts at
   --  column 25 (the first letter of --o5, replaced by the ellipsis), the five
   --  witnesses it leaves out are noted, and the forbidden target keeps the primary span
   procedure Test_Seventeen_Witnesses_Keep_Effect_Target (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.18
      pragma Unreferenced (T);
   begin
      Check_Witnesses_Keep_Target
        (17,
         "error: '--t' cannot be used with '--o1', '--o2', '--o3', '--o4', '--o5', '--o6', '--o7', '--o8', '--o9',"
         & " '--o10', '--o11', '--o12', '--o13', '--o14', '--o15', '--o16', '--o17'"
         & LF
         & "  |"
         & LF
         & "  | "
         & Ellipsis
         & "-o5 --o6 --o7 --o8 --o9 --o10 --o11 --o12 --o13 --o14 --o15 --o16 --o17 --t"
         & LF
         & "  |      ---- ---- ---- ---- ----- ----- ----- ----- ----- ----- ----- ----- ^^^"
         & LF
         & "  = help: remove '--t'"
         & LF
         & "  = note: related token: --o1"
         & LF
         & "  = note: related token: --o2"
         & LF
         & "  = note: related token: --o3"
         & LF
         & "  = note: related token: --o4"
         & LF
         & "  = note: related token: --o5"
         & LF,
         "seventeen witnesses");
   end Test_Seventeen_Witnesses_Keep_Effect_Target;

   --  C.1 cas 4 shape on a leaf that is evaluated only when reached: And (False,
   --  extension) does not evaluate the extension, which names nothing
   procedure Test_Short_Circuited_Operand_Names_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Flag_Access := Switch ("x");
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Flag (App, X);
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds.Make_Not_Condition
              (Conds."and" (Conds.Present (Args.To_Argument_Access (X)), New_Recording_Condition)),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Evaluation_Count := 0;
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: when '--x' is absent, '--y' cannot be used"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "--y, --x absent, extension short-circuited");
      Assert (Evaluation_Count = 0, "the extension after a False operand is not evaluated");
   end Test_Short_Circuited_Operand_Names_Nothing;

   --  C.1 cas 5 (non-regression): Or (age < 18, present --vip) forbids
   --  --nightclub; --age is absent and does not appear in the message
   procedure Test_Or_Omits_Absent_Operand_When_Other_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.4
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Vip   : constant Args.Flag_Access := Switch ("vip");
      Night : constant Args.Flag_Access := Switch ("nightclub");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Vip);
      Root.Add_Flag (App, Night);
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Conds."or" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Present (Args.To_Argument_Access (Vip))),
            Effects.Must_Not_Have ([Args.To_Argument_Access (Night)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip --nightclub"),
         "error: '--nightclub' cannot be used with '--vip'"
         & LF
         & "  |"
         & LF
         & "  | app --vip --nightclub"
         & LF
         & "  |     ----- ^^^^^^^^^^^"
         & LF
         & "  = help: remove '--nightclub'"
         & LF,
         "or, --vip");
   end Test_Or_Omits_Absent_Operand_When_Other_Is_True;

   --  C.1 cas 6: the root of the condition is Unknown (a value that failed
   --  conversion): no witness, no when-text, the text of the effect only
   procedure Test_Unknown_Root_Failed_Effect_Names_No_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule (Conds."and" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Always), Effects.Fail),
            "root unknown failed"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--age not-a-number"),
         "error: value 'not-a-number' is not an integer in the range 0 .. 150"
         & LF
         & "  |"
         & LF
         & "  | app --age not-a-number"
         & LF
         & "  |     ----- ^^^^^^^^^^^^"
         & LF
         & LF
         & "error: root unknown failed"
         & LF,
         "unknown root");
   end Test_Unknown_Root_Failed_Effect_Names_No_Condition;

   --  llr_9_val.37 (default body, Evaluate-only extension): the output of a
   --  condition that only overrides Evaluate is unchanged
   procedure Test_Application_Condition_Output_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Y   : constant Args.Flag_Access := Switch ("y");
   begin
      Root.Add_Flag (App, Y);
      Root.Add_Constraint
        (App, Rules.Rule (New_Recording_Condition, Effects.Must_Not_Have ([Args.To_Argument_Access (Y)])));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--y"),
         "error: '--y' cannot be used here"
         & LF
         & "  |"
         & LF
         & "  | app --y"
         & LF
         & "  |     ^^^"
         & LF
         & "  = help: remove '--y'"
         & LF,
         "Evaluate-only extension");
   end Test_Application_Condition_Output_Unchanged;

   --  A string condition reads a value too: "when '--format' = 'json',
   --  '--email' is required"
   procedure Test_String_Value_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.13 llr_10_constrained_strings.9
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Format : constant Args.Argument_Access := Value_Option ("format");
      Email  : constant Args.Argument_Access := Value_Option ("email");
   begin
      Root.Add_Option (App, Format);
      Root.Add_Option (App, Email);
      Root.Add_Constraint (App, String_Args.When_Value_Requires (Format, "json", [Email]));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--format json"),
         "error: when '--format' = 'json', '--email' is required"
         & LF
         & "  |"
         & LF
         & "  | app --format json"
         & LF
         & "  |              ---- ^ add it here"
         & LF
         & "  = help: add '--email'"
         & LF,
         "--format json");
   end Test_String_Value_Condition;

   --  Exactly_One (FUNC-VAL-003): none -> one-of required, two -> the
   --  exclusion diagnostic, one -> runs
   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7 llr_9_val.3
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Json_F : constant Args.Flag_Access := Switch ("json");
      Yaml_F : constant Args.Flag_Access := Switch ("yaml");
      Toml_F : constant Args.Flag_Access := Switch ("toml");
   begin
      Root.Add_Flag (App, Json_F);
      Root.Add_Flag (App, Yaml_F);
      Root.Add_Flag (App, Toml_F);
      Root.Add_Constraint
        (App,
         Rel.Exactly_One
           ([Args.To_Argument_Access (Json_F), Args.To_Argument_Access (Yaml_F), Args.To_Argument_Access (Toml_F)]));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--yaml");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "--yaml alone runs: " & Run.Stderr);
      end;
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "none: exit code 2");
         Assert
           (Run.Stderr'Length > 0
            and then Ada.Strings.Fixed.Index (Run.Stderr, "error: one of '--json', '--yaml', '--toml' is required") = 1,
            "none: one of the three is required, got" & LF & Run.Stderr);
         Assert (No_Handler_Ran, "none: no handler runs");
      end;
      Reset_Spies;
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--json --toml"),
         "error: options '--json', '--toml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --json --toml"
         & LF
         & "  |     ------ ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF,
         "--json --toml");
   end Test_Exactly_One;

   --  llr_9_val.17 (amended, Track 2 A7 / A8 / ADR-0030): validation
   --  evaluates every in-scope constraint and reports every failure
   --  together; any error-severity failure keeps the handler from running.
   --  The exact rendering is asserted (RQ7-F2).
   procedure Test_Collects_Every_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Json_F : constant Args.Flag_Access := Switch ("json");
      Yaml_F : constant Args.Flag_Access := Switch ("yaml");
      Output : constant Args.Argument_Access := Value_Option ("output");
      Format : constant Args.Argument_Access := Value_Option ("format");
   begin
      Root.Add_Flag (App, Json_F);
      Root.Add_Flag (App, Yaml_F);
      Root.Add_Option (App, Output);
      Root.Add_Option (App, Format);
      Root.Add_Constraint
        (App, Rel.Mutually_Exclusive ([Args.To_Argument_Access (Json_F), Args.To_Argument_Access (Yaml_F)]));
      Root.Add_Constraint (App, Rel.Requires (Output, Format));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--json --yaml --output x"),
         "error: options '--json', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --json --yaml --output x"
         & LF
         & "  |     ------ ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF
         & LF
         & "error: '--output' requires '--format'"
         & LF
         & "  |"
         & LF
         & "  | app --json --yaml --output x"
         & LF
         & "  |                   ^^^^^^^^  - add it here"
         & LF
         & "  = help: add '--format'"
         & LF,
         "two failing rules are reported together");
   end Test_Collects_Every_Failure;

   --  llr_9_val.17 (amended, Track 2 A8): the first blocking failure stops
   --  evaluation.  A declared Fatal rule is blocking: the earlier error is
   --  reported, the Fatal one is reported, and the later rule is never
   --  evaluated.
   procedure Test_Fatal_Short_Circuits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      A_F : constant Args.Flag_Access := Switch ("alpha");
      B_F : constant Args.Flag_Access := Switch ("bravo");
   begin
      Root.Add_Flag (App, A_F);
      Root.Add_Flag (App, B_F);
      Root.Add_Constraint
        (App,
         Rules.With_Message (Rules.Rule (Conds.Present (Args.To_Argument_Access (A_F)), Effects.Fail), "first error"));
      Root.Add_Constraint
        (App,
         Rules.As_Fatal
           (Rules.With_Message
              (Rules.Rule (Conds.Present (Args.To_Argument_Access (B_F)), Effects.Fail), "blocking error")));
      Evaluation_Count := 0;
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (New_Recording_Condition, Effects.Fail), "third error"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--alpha --bravo");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "fatal: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "first error") > 0, "the earlier error is reported: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "blocking error") > 0, "the Fatal error is reported: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "third error") = 0,
            "the rule after the Fatal is not reported: " & Run.Stderr);
         Assert (Evaluation_Count = 0, "the rule after the Fatal is not evaluated");
         Assert (No_Handler_Ran, "fatal: no handler runs");
      end;
   end Test_Fatal_Short_Circuits;

   --  llr_9_val.17 (amended, Track 2 A14): a short-circuited branch that
   --  names a conversion-failed argument is not evaluated, so it contributes
   --  nothing: ``Always or else Value_Comparison (Bad)`` evaluates to True
   --  without reading the unusable value and does not stop validation.
   procedure Test_Short_Circuit_Conversion_No_Stop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Age  : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Cond : constant Conds.Condition_Interface_Ref :=
        Conds."or" (Conds.Always, Age_Rules.Make_Less_Than_Condition (Age, 18));
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), "first error"));
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Conds.Always, Effects.Fail), "second error"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "short-circuit: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "first error") > 0,
            "the short-circuited rule is reported: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "second error") > 0,
            "the later rule is still reported: " & Run.Stderr);
         Assert (No_Handler_Ran, "short-circuit: no handler runs");
      end;
   end Test_Short_Circuit_Conversion_No_Stop;

   --  llr_9_val.17 (amended, Track 2 A14): a presence-only relationship that
   --  merely names a conversion-failed option does not read its value, so its
   --  failure is not blocking: the later rule is still evaluated and
   --  reported.
   procedure Test_Presence_Only_Conversion_No_Stop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Vip_F : constant Args.Flag_Access := Switch ("vip");
      Age   : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Flag (App, Vip_F);
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rel.Requires (Args.To_Argument_Access (Vip_F), Age));
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Conds.Always, Effects.Fail), "after presence-only"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--vip --age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "presence-only: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after presence-only") > 0,
            "a presence-only failure does not stop validation: " & Run.Stderr);
         Assert (No_Handler_Ran, "presence-only: no handler runs");
      end;
   end Test_Presence_Only_Conversion_No_Stop;

   --  llr_9_val.17 (amended, Track 2 A14): a value comparison that actually
   --  reads the conversion-failed value cannot be evaluated soundly; its
   --  failure is blocking, so the later rule is never evaluated and never
   --  reported.
   procedure Test_Value_Comparison_Conversion_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.With_Message
           (Rules.Rule (Age_Rules.Make_Less_Than_Condition (Age, 18), Effects.Fail), "value comparison"));
      Evaluation_Count := 0;
      Root.Add_Constraint
        (App, Rules.With_Message (Rules.Rule (New_Recording_Condition, Effects.Fail), "after value comparison"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "value comparison: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "value comparison") > 0,
            "the blocking value comparison is reported: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after value comparison") = 0,
            "the rule after the blocking value comparison is not reported: " & Run.Stderr);
         Assert (Evaluation_Count = 0, "the rule after the blocking value comparison is not evaluated");
         Assert (No_Handler_Ran, "value comparison: no handler runs");
      end;
   end Test_Value_Comparison_Conversion_Blocks;

   --  llr_9_val.17, for a range leaf through Root_Command: a range rule that
   --  reads a conversion-failed value is a blocking failure (the later rule is
   --  neither evaluated nor reported); the same rule on a converted value
   --  fails without blocking, so the later rule is evaluated and reported.
   procedure Test_Range_Conversion_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint
        (App,
         Rules.With_Message (Rules.Rule (Age_Rules.Make_In_Range_Condition (Age, 18, 65), Effects.Fail), "range rule"));
      Root.Add_Constraint
        (App, Rules.With_Message (Rules.Rule (New_Recording_Condition, Effects.Fail), "after range rule"));

      Evaluation_Count := 0;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "conversion failed: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "error: range rule") > 0,
            "the blocking range rule is reported: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after range rule") = 0,
            "the rule after the blocking range rule is not reported: " & Run.Stderr);
         Assert (Evaluation_Count = 0, "the rule after the blocking range rule is not evaluated");
         Assert (No_Handler_Ran, "conversion failed: no handler runs");
      end;

      Reset_Spies;
      Evaluation_Count := 0;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age 30");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "converted value: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "error: range rule") > 0,
            "the range rule fails on the converted value: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after range rule") > 0,
            "a non-blocking failure lets the later rule report: " & Run.Stderr);
         Assert (Evaluation_Count = 1, "the later rule is evaluated once");
         Assert (No_Handler_Ran, "converted value: no handler runs");
      end;
   end Test_Range_Conversion_Blocks;

   --  llr_9_val.17 (amended, Track 2 A14): the three-valued combination is
   --  exact.  Unknown or else True is True (the bad value cannot change the
   --  result), so the rule does not block.
   procedure Test_Kleene_Mixed_Or_No_Stop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Age  : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Cond : constant Conds.Condition_Interface_Ref :=
        Conds."or" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Always);
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), "unknown or true"));
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Conds.Always, Effects.Fail), "after unknown or true"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "unknown or true: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after unknown or true") > 0,
            "Unknown or else True is True and does not stop: " & Run.Stderr);
         Assert (No_Handler_Ran, "unknown or true: no handler runs");
      end;
   end Test_Kleene_Mixed_Or_No_Stop;

   --  llr_9_val.17 (amended, Track 2 A14): Unknown and then True is Unknown,
   --  so the failing rule blocks and the later rule is never reported.
   procedure Test_Kleene_Mixed_And_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.17
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Age  : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
      Cond : constant Conds.Condition_Interface_Ref :=
        Conds."and" (Age_Rules.Make_Less_Than_Condition (Age, 18), Conds.Always);
   begin
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), "unknown and true"));
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Conds.Always, Effects.Fail), "after unknown and true"));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--age not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "unknown and true: exit code 2, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "after unknown and true") = 0,
            "Unknown and then True is Unknown and stops: " & Run.Stderr);
         Assert (No_Handler_Ran, "unknown and true: no handler runs");
      end;
   end Test_Kleene_Mixed_And_Blocks;

   --  llr_15_diagnostics.14 / A86: a sensitive CLI value is redacted in the
   --  command-line excerpt, while every relationship span (both arguments)
   --  stays.  @relation(FUNC-DIAG-007)
   procedure Test_Sensitive_Mutual_Exclusion_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Short_Name => 't', Description => "token", Sensitive => True);
      Yaml  : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint (App, Rel.Mutually_Exclusive ([Token, Args.To_Argument_Access (Yaml)]));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--token s3cr3t --yaml"),
         "error: options '--token', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --token *** --yaml"
         & LF
         & "  |     -------     ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF,
         "--token s3cr3t --yaml");
   end Test_Sensitive_Mutual_Exclusion_Redacted;

   --  llr_15_diagnostics.14 / A86: a value-condition span on a sensitive
   --  option — the value token is redacted, the span stays.
   procedure Test_Sensitive_Value_Condition_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14 llr_15_diagnostics.7
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Vip_F : constant Args.Flag_Access := Switch ("vip");
      Vip   : constant Args.Argument_Access := Args.To_Argument_Access (Vip_F);
      Age   : constant Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "age", Sensitive => True);
      Cond  : constant Conds.Condition_Interface_Ref :=
        Conds."and" (Conds.Present (Vip), Age_Rules.Make_Less_Than_Condition (Age, 18));
   begin
      Root.Add_Flag (App, Vip_F);
      Root.Add_Option (App, Age);
      Root.Add_Constraint (App, Rules.With_Message (Rules.Rule (Cond, Effects.Fail), "VIP members must be adults"));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--vip --age 17"),
         "error: VIP members must be adults"
         & LF
         & "  |"
         & LF
         & "  | app --vip --age ***"
         & LF
         & "  |     ----- ----- ^^^"
         & LF,
         "--vip --age 17");
   end Test_Sensitive_Value_Condition_Redacted;

   --  llr_15_diagnostics.14 / A86: the attached value forms are fully
   --  redacted too (`--token=value`, `-tvalue`); no raw value survives.
   procedure Test_Sensitive_Attached_Forms_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Short_Name => 't', Description => "token", Sensitive => True);
      Yaml  : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint (App, Rel.Mutually_Exclusive ([Token, Args.To_Argument_Access (Yaml)]));
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--token=s3cr3t --yaml"),
         "error: options '--token', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app *** --yaml"
         & LF
         & "  |     --- ^^^^^^"
         & LF
         & "  |     |"
         & LF
         & "  |     cannot be used with this"
         & LF,
         "--token=s3cr3t --yaml");
      Assert_Usage_Error
        (Integ.Run_Captured (App, "-ts3cr3t --yaml"),
         "error: options 't' ('--token'), '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app *** --yaml"
         & LF
         & "  |      -  ^^^^^^"
         & LF
         & "  |      |"
         & LF
         & "  |      cannot be used with this"
         & LF,
         "-ts3cr3t --yaml");
   end Test_Sensitive_Attached_Forms_Redacted;

   --  A89 helpers: build a String_Type from UTF-8 bytes portably, and tell
   --  whether the active backend represents them as real wide characters.
   function From_Bytes (B : String) return String_Type is
      R : constant UTF_8_Decode_Result := From_UTF_8 (B);
   begin
      return (if Is_Ok (R) then Get_Value (R) else To_String_Type (B));
   end From_Bytes;

   function Has_Non_Latin1 (S : String_Type) return Boolean is
   begin
      for C of To_Wide_Wide_String (S) loop
         if Wide_Wide_Character'Pos (C) > 255 then
            return True;
         end if;
      end loop;
      return False;
   end Has_Non_Latin1;

   function CJK_Bytes return String
   is (Character'Val (16#E6#)
       & Character'Val (16#97#)
       & Character'Val (16#A5#)
       & Character'Val (16#E6#)
       & Character'Val (16#9C#)
       & Character'Val (16#AC#));

   function Combining_Bytes return String
   is (Character'Val (16#65#) & Character'Val (16#CC#) & Character'Val (16#81#));

   function Emoji_Bytes return String
   is (Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#));

   --  Three-token argv (String_Type tokens, so a UTF-8 value is decoded to
   --  the backend's real characters rather than mapped byte by byte).
   function Argv (A, B, C : String_Type) return Integ.Native.Vector is
      V : Integ.Native.Vector;
   begin
      Integ.Native.Append (V, To_UTF_8 (A));
      Integ.Native.Append (V, To_UTF_8 (B));
      Integ.Native.Append (V, To_UTF_8 (C));
      return V;
   end Argv;

   --  llr_15_diagnostics.14 / A89: a parser diagnostic emitted BEFORE binding
   --  (Run_Locations still empty) must redact a declared-sensitive value from
   --  the argv token stream.
   procedure Test_PreBind_Unknown_Option_After_Sensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
   begin
      Root.Add_Option (App, Token);
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--token s3cr3t --zzz-not-an-option"),
         "error: unknown option '--zzz-not-an-option'"
         & LF
         & "  |"
         & LF
         & "  | app --token *** --zzz-not-an-option"
         & LF
         & "  |                 ^^^^^^^^^^^^^^^^^^^"
         & LF,
         "pre-bind unknown option after a sensitive value");
   end Test_PreBind_Unknown_Option_After_Sensitive;

   --  llr_15_diagnostics.14 / A89: a second pre-bind path — a missing value
   --  after a sensitive value.
   procedure Test_PreBind_Missing_Value_After_Sensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
      Host  : constant Args.Argument_Access := Value_Option ("host");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Option (App, Host);
      Assert_Usage_Error
        (Integ.Run_Captured (App, "--token s3cr3t --host"),
         "error: option '--host' requires a value"
         & LF
         & "  |"
         & LF
         & "  | app --token *** --host"
         & LF
         & "  |                       ^"
         & LF
         & "  = help: write a value after '--host'"
         & LF,
         "pre-bind missing value after a sensitive value");
   end Test_PreBind_Missing_Value_After_Sensitive;

   --  llr_15_diagnostics.14 / A89: a CJK token before a relationship span
   --  must shift the carets by DISPLAY width (2 per CJK char), not code
   --  points.  Gated off on backends that do not hold the code points.
   procedure Test_Wide_CJK_Before_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Name : constant Args.Argument_Access := String_Args.Create_Argument (Name => "name", Description => "name");
      Json : constant Args.Flag_Access := Switch ("json");
      Yaml : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Argument (App, Name);
      Root.Add_Flag (App, Json);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint
        (App, Rel.Mutually_Exclusive ([Args.To_Argument_Access (Json), Args.To_Argument_Access (Yaml)]));
      if not Has_Non_Latin1 (From_Bytes (CJK_Bytes)) then
         return;  --  width is not available on this backend

      end if;
      Assert_Usage_Error
        (Integ.Run_Captured (App, Argv (From_Bytes (CJK_Bytes), +"--json", +"--yaml")),
         "error: options '--json', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app "
         & CJK_Bytes
         & " --json --yaml"
         & LF
         & "  |          ------ ^^^^^^"
         & LF
         & "  |          |"
         & LF
         & "  |          cannot be used with this"
         & LF,
         "CJK before a relationship span");
   end Test_Wide_CJK_Before_Span;

   --  llr_15_diagnostics.14 / A89: a CJK sensitive value is replaced by the
   --  marker, and no CJK byte survives.
   procedure Test_Wide_CJK_Sensitive_Value_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
      Yaml  : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint (App, Rel.Mutually_Exclusive ([Token, Args.To_Argument_Access (Yaml)]));
      declare
         Run : constant Integ.Captured_Run :=
           Integ.Run_Captured (App, Argv (+"--token", From_Bytes (CJK_Bytes), +"--yaml"));
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "CJK sensitive value: usage error");
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, CJK_Bytes) = 0, "the CJK value must not leak: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "--token *** --yaml") > 0, "the marker is shown: " & Run.Stderr);
      end;
   end Test_Wide_CJK_Sensitive_Value_Redacted;

   --  llr_15_diagnostics.14 / A89: a combining mark (zero width) before a
   --  span must not shift the carets.  Gated off on backends without the
   --  code point.
   procedure Test_Wide_Combining_Before_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Name : constant Args.Argument_Access := String_Args.Create_Argument (Name => "name", Description => "name");
      Json : constant Args.Flag_Access := Switch ("json");
      Yaml : constant Args.Flag_Access := Switch ("yaml");
   begin
      Root.Add_Argument (App, Name);
      Root.Add_Flag (App, Json);
      Root.Add_Flag (App, Yaml);
      Root.Add_Constraint
        (App, Rel.Mutually_Exclusive ([Args.To_Argument_Access (Json), Args.To_Argument_Access (Yaml)]));
      if not Has_Non_Latin1 (From_Bytes (Combining_Bytes)) then
         return;
      end if;
      Assert_Usage_Error
        (Integ.Run_Captured (App, Argv (From_Bytes (Combining_Bytes), +"--json", +"--yaml")),
         "error: options '--json', '--yaml' cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app "
         & Combining_Bytes
         & " --json --yaml"
         & LF
         & "  |       ------ ^^^^^^"
         & LF
         & "  |       |"
         & LF
         & "  |       cannot be used with this"
         & LF,
         "combining mark before a relationship span");
   end Test_Wide_Combining_Before_Span;

   --  llr_15_diagnostics.14 / A91: the parser attributes every captured
   --  value, so a variadic occurrence's further words are redacted too.
   procedure Test_A91_Variadic_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name    => "token",
           Description  => "token",
           Arity_In     => Aclida.CLI.Arity.One_Plus,
           Sensitive    => True,
           Delimiters   => ",",
           Word_Capture => Aclida.CLI.Arity.Variadic);
   begin
      Root.Add_Option (App, Token);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--token secret-1 secret-2 --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "variadic: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "secret-1") = 0, "no secret-1: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "secret-2") = 0, "no secret-2: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "--token *** ***") > 0, "both redacted: " & Run.Stderr);
      end;
   end Test_A91_Variadic_Redacted;

   --  llr_15_diagnostics.14 / A91: the attached forms are attributed by the
   --  parser before the abort.
   procedure Test_A91_Attached_PreBind_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Short_Name => 't', Description => "token", Sensitive => True);
   begin
      Root.Add_Option (App, Token);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--token=s3cr3t --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "attached: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
      end;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-ts3cr3t --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "clustered: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
      end;
   end Test_A91_Attached_PreBind_Redacted;

   --  llr_15_diagnostics.14 / A91: a declared-sensitive positional slot is
   --  attributed by the parser, closing the pre-bind positional gap.
   procedure Test_A91_Positional_PreBind_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Name : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "name", Description => "name", Sensitive => True);
   begin
      Root.Add_Argument (App, Name);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "s3cr3t --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "positional: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
      end;
   end Test_A91_Positional_PreBind_Redacted;

   --  llr_15_diagnostics.14 / A91: conservative fallback — an error before a
   --  sensitive token the parser never reached still redacts it.
   procedure Test_A91_Fallback_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
   begin
      Root.Add_Option (App, Token);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--zzz --token s3cr3t");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "fallback: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "--token") = 0,
            "A92: the whole post-abort tail is redacted: " & Run.Stderr);
      end;
   end Test_A91_Fallback_Redacted;

   --  llr_15_diagnostics.14 / A91: stage-2 clipping in display columns over a
   --  code-point map must not raise for CJK, emoji or combining input.
   procedure Test_A91_Stage2_No_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("excerpt", Ada.Strings.Unbounded.To_String (+"long line"));
      Argv : Diag.String_List := Diag.String_Lists.Empty_Vector;
      Buf  : Aclida_Test_Terminal.Terminal_Buffer;
   begin
      Diag.String_Lists.Append (Argv, "app");
      for K in 1 .. 12 loop
         Diag.String_Lists.Append (Argv, "padding");
      end loop;
      Diag.String_Lists.Append (Argv, Ada.Strings.Unbounded.To_String (From_Bytes (CJK_Bytes)));
      Diag.String_Lists.Append (Argv, Ada.Strings.Unbounded.To_String (From_Bytes (Emoji_Bytes)));
      for K in 1 .. 20 loop
         Diag.String_Lists.Append (Argv, Ada.Strings.Unbounded.To_String (From_Bytes (Combining_Bytes)));
      end loop;
      for K in 1 .. 12 loop
         Diag.String_Lists.Append (Argv, "trailing");
      end loop;
      Diag.Set_Argv (D, Argv);
      Diag.Add_Span (D, Diag.Token_Span (5));
      Buf := Aclida.CLI.Diagnostics.Rendering.Render (D, 24);
      Assert (Aclida_Test_Terminal.Display_Width (Buf) > 0, "the clipped excerpt is non-empty");
   end Test_A91_Stage2_No_Raise;

   --  llr_15_diagnostics.14 / A92: a clustered short option with a SEPARATE
   --  value (`-xo s3cr3t`, `-o` sensitive) is attributed by the parser.
   procedure Test_A92_Clustered_Short_Separate_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      X   : constant Args.Flag_Access := Args.New_Flag (Long_Name => "x", Short_Name => 'x', Description => "x");
      O   : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "o", Short_Name => 'o', Description => "o", Sensitive => True);
   begin
      Root.Add_Flag (App, X);
      Root.Add_Option (App, O);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-xo s3cr3t --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "cluster: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
      end;
   end Test_A92_Clustered_Short_Separate_Value;

   --  llr_15_diagnostics.14 / A92: a sensitive positional of a SUBCOMMAND,
   --  with the error raised in that subcommand, is scoped and redacted.
   procedure Test_A92_Subcommand_Positional_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_Plain_App;
      Deploy    : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy");
      Deploy_Id : Cmd.Command_Id;
      Secret    : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "secret", Description => "secret", Sensitive => True);
   begin
      Root.Add_Subcommand (App, Deploy, Deploy_Id);
      Root.Add_Argument (App, Deploy_Id, Secret);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy s3cr3t --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "sub positional: usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "no secret: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "deploy") > 0, "the command word is kept: " & Run.Stderr);
      end;
   end Test_A92_Subcommand_Positional_Redacted;

   --  llr_15_diagnostics.14 / A92: the same positional shape in a scope with
   --  NO sensitive arguments renders unchanged.
   procedure Test_A92_Scopeless_Positional_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_Plain_App;
      Deploy    : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy");
      Deploy_Id : Cmd.Command_Id;
      Secret    : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "secret", Description => "secret", Sensitive => True);
      Status    : Cmd.Command := Cmd.Make_Command ("status", "Status");
      Status_Id : Cmd.Command_Id;
      Name      : constant Args.Argument_Access := String_Args.Create_Argument (Name => "name", Description => "name");
   begin
      Root.Add_Subcommand (App, Deploy, Deploy_Id);
      Root.Add_Argument (App, Deploy_Id, Secret);
      Root.Add_Subcommand (App, Status, Status_Id);
      Root.Add_Argument (App, Status_Id, Name);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "status alice --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "scopeless: usage error, got " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "alice") > 0,
            "the non-sensitive positional is unchanged: " & Run.Stderr);
      end;
   end Test_A92_Scopeless_Positional_Unchanged;

   --  llr_15_diagnostics.14 / A92: the simplified fallback redacts a
   --  sensitive value spelled like a known option (`--token --help`).
   procedure Test_A92_Fallback_Known_Spelling_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Token   : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
      Visible : constant Args.Flag_Access := Args.New_Flag (Long_Name => "visible", Description => "visible");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Flag (App, Visible);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--token --visible");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "known-spelling: usage error, got " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "--visible") = 0,
            "the known-spelling value is redacted: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "***") > 0, "marker shown: " & Run.Stderr);
      end;
   end Test_A92_Fallback_Known_Spelling_Redacted;

   --  Integration sync / A89/A91: force the stage-2 window (far-apart spans,
   --  narrow width) so Cut_Left/Cut_Right and the dropped-label branch are
   --  exercised and no raise occurs.
   procedure Test_Stage2_Window_No_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("excerpt", Ada.Strings.Unbounded.To_String (+"windowed line"));
      Argv : Diag.String_List := Diag.String_Lists.Empty_Vector;
      Buf  : Aclida_Test_Terminal.Terminal_Buffer;
   begin
      Diag.String_Lists.Append (Argv, "app");
      for K in 1 .. 40 loop
         Diag.String_Lists.Append (Argv, "token");
      end loop;
      Diag.Set_Argv (D, Argv);
      Diag.Add_Span (D, Diag.Token_Span (2, Diag.Primary));
      Diag.Add_Span (D, Diag.Token_Span (38, Diag.Secondary));
      Buf := Aclida.CLI.Diagnostics.Rendering.Render (D, 20);
      Assert (Aclida_Test_Terminal.Display_Width (Buf) > 0, "the windowed excerpt is non-empty");
   end Test_Stage2_Window_No_Raise;

   --  llr_15_diagnostics.14 / A92: the resolved-scope scan walks the command
   --  path, so a sensitive positional declared on an INHERITED ancestor scope
   --  is in scope inside a subcommand, and its value token is redacted even
   --  though the subcommand's own positional is not sensitive.
   procedure Test_A92_Inherited_Positional_Scopes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_Plain_App;
      Deploy    : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy");
      Deploy_Id : Cmd.Command_Id;
      Secret    : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "secret", Description => "secret", Sensitive => True);
      Name      : constant Args.Argument_Access := String_Args.Create_Argument (Name => "name", Description => "name");
   begin
      Root.Add_Subcommand (App, Deploy, Deploy_Id);
      Root.Add_Argument (App, Secret);
      Root.Add_Argument (App, Deploy_Id, Name);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "deploy alice --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "inherited: usage error, got " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "alice") = 0,
            "an inherited sensitive positional is redacted: " & Run.Stderr);
      end;
   end Test_A92_Inherited_Positional_Scopes;

   --  llr_15_diagnostics.14 / A91: the parser attribution is per node, so a
   --  NON-sensitive option value stays verbatim even when another argument in
   --  the command tree is sensitive.
   procedure Test_A91_Non_Sensitive_Option_Value_Shown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_Plain_App;
      Token : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "token", Sensitive => True);
      Name  : constant Args.Argument_Access := Value_Option ("name");
   begin
      Root.Add_Option (App, Token);
      Root.Add_Option (App, Name);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--token s3cr3t --name alice --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "usage error, got " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t") = 0, "the sensitive value is redacted: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "alice") > 0, "the non-sensitive value is shown: " & Run.Stderr);
      end;
   end Test_A91_Non_Sensitive_Option_Value_Shown;

   --  llr_15_diagnostics.14 / A84: a sensitive POSITIONAL whose CLI value
   --  fails coercion uses the value-free generic; neither the raw value nor
   --  the rich conversion message is emitted.
   procedure Test_A84_Sensitive_Positional_Conversion_Masked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access :=
        Age_Args.Create_Argument (Name => "age", Description => "age", Sensitive => True);
   begin
      Root.Add_Argument (App, Age);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "usage error, got " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "not-a-number") = 0,
            "the raw positional value must not leak: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "the value of '<age>' is not valid") > 0,
            "the value-free generic names the positional: " & Run.Stderr);
      end;
   end Test_A84_Sensitive_Positional_Conversion_Masked;

   --  llr_15_diagnostics.14 / A84 counterexample: a NON-sensitive positional
   --  conversion failure keeps the rich conversion message and the raw value;
   --  masking is sensitivity-driven, not positional-driven.
   procedure Test_A84_Non_Sensitive_Positional_Conversion_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the non-sensitive positional branch is a regression guard, not a sensitive clause
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Argument (Name => "age", Description => "age");
   begin
      Root.Add_Argument (App, Age);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "usage error, got " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "not-a-number") > 0,
            "a non-sensitive positional value is shown: " & Run.Stderr);
      end;
   end Test_A84_Non_Sensitive_Positional_Conversion_Verbatim;

   --  llr_15_diagnostics.14 / A89+A91: a BARE optional-value occurrence
   --  carries no value token (Parsed_Option.Has_Value = False), so the
   --  redaction scan must short-circuit before reading a value location: the
   --  sensitive value of the sibling option is redacted and the bare option
   --  itself is kept, with no index out of range.
   procedure Test_A91_Bare_Optional_Value_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Token  : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "token", Description => "token", Implicit_Value => "on", Sensitive => True);
      Secret : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "secret", Description => "secret", Sensitive => True);
   begin
      Root.Add_Option (App, Token);
      Root.Add_Option (App, Secret);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--secret s3cr3t --token --zzz");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "usage error, got " & Run.Stderr);
         Assert_Text
           (Run.Stderr,
            "error: unknown option '--zzz'"
            & LF
            & "  |"
            & LF
            & "  | app --secret *** --token --zzz"
            & LF
            & "  |                          ^^^^^"
            & LF,
            "bare optional-value excerpt: the sensitive value is the fixed marker, the bare option is kept,"
            & " and the caret stays under --zzz");
      end;
   end Test_A91_Bare_Optional_Value_Kept;

   --  llr_15_diagnostics.14 / A84: an application-defined Option that overrides
   --  the public dispatching Rejection_Message reaches the option rejection
   --  branch.  Non-sensitive keeps the rejection text verbatim; declared
   --  sensitive masks it with the value-free generic and redacts the value.
   procedure Test_A84_Custom_Option_Rejection_Masked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Arg : constant Args.Argument_Access := new Rejecting_Option;
   begin
      Args.Set_Name (Arg.all, "mode");
      Args.Set_Description (Arg.all, "mode");
      Args.Set_Arity (Arg.all, Aclida.CLI.Arity.Exactly (1));
      Root.Add_Option (App, Arg);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--mode bad");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "non-sensitive: usage error, got " & Run.Stderr);
         Assert_Text
           (Run.Stderr,
            "error: rejected value" & LF & "  |" & LF & "  | app --mode bad" & LF & "  |     ------ ^^^" & LF,
            "non-sensitive rejection excerpt: the raw value stays visible with both spans aligned");
      end;
      Args.Set_Sensitive (Arg.all, True);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--mode bad");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "sensitive: usage error, got " & Run.Stderr);
         Assert_Text
           (Run.Stderr,
            "error: the value of '--mode' is not valid"
            & LF
            & "  |"
            & LF
            & "  | app --mode ***"
            & LF
            & "  |     ------ ^^^"
            & LF,
            "sensitive rejection excerpt: the fixed marker replaces the value and the span geometry is unchanged");
      end;
   end Test_A84_Custom_Option_Rejection_Masked;

   --  llr_20_shell.14 / llr_15_diagnostics.5: an application-defined Option
   --  whose declared default fails conversion reaches the invalid-default
   --  handler.  The diagnostic is span-less and names the declared default in a
   --  note; a declared-sensitive argument suppresses the conversion text with
   --  the value-free generic (llr_20_shell.14).  (The span-less/default-note
   --  clause llr_15_diagnostics.5 is review-verified and is asserted here as a
   --  regression guard.)
   procedure Test_A84_Custom_Invalid_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Arg : constant Args.Argument_Access := new Bad_Default_Option;
   begin
      Args.Set_Name (Arg.all, "mode");
      Args.Set_Description (Arg.all, "mode");
      Args.Set_Arity (Arg.all, Aclida.CLI.Arity.Exactly (1));
      Root.Add_Option (App, Arg);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "non-sensitive: usage error, got " & Run.Stderr);
         Assert_Text
           (Run.Stderr,
            "error: bad default value" & LF & "  = note: the value is the default of '--mode'" & LF,
            "non-sensitive invalid default: verbatim conversion text, span-less, default-source note");
      end;
      Args.Set_Sensitive (Arg.all, True);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "sensitive: usage error, got " & Run.Stderr);
         Assert_Text
           (Run.Stderr,
            "error: the value of '--mode' is not valid" & LF & "  = note: the value is the default of '--mode'" & LF,
            "sensitive invalid default: value-free generic, span-less, default-source note kept");
      end;
   end Test_A84_Custom_Invalid_Default;

   ---------------------------------------------------------------------------
   --  ADR-0041, one test per value source: a value that fails conversion or
   --  validation is a usage diagnostic with the exact translated message, the
   --  run ends with the usage status, and nothing is reported as a defect.
   ---------------------------------------------------------------------------

   Age_Message : constant String := "value '200' is not an integer in the range 0 .. 150";

   procedure Assert_Rejected (Run : Integ.Captured_Run; Message : String; Label : String) is
   begin
      Assert (Run.Code = Root.Exit_Usage_Error, Label & ": usage status, got" & Run.Code'Image & "; " & Run.Stderr);
      Assert
        (Ada.Strings.Fixed.Index (Run.Stderr, Message) > 0, Label & ": diagnostic '" & Message & "'; " & Run.Stderr);
      Assert (Ada.Strings.Fixed.Index (Run.Stderr, "internal-error") = 0, Label & ": not a defect; " & Run.Stderr);
   end Assert_Rejected;

   function Not_Seven (Value : Age_Range) return Aclida.CLI.Types.Validation_Result
   is (if Value = 7
       then Aclida.CLI.Types.Validation_Failure ("seven is not accepted")
       else Aclida.CLI.Types.Validation_Success);

   procedure Test_Source_Positional_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Argument (App, Age_Args.Create_Argument (Name => "age", Description => "age"));
      Assert_Rejected (Integ.Run_Captured (App, "200"), Age_Message, "positional");
   end Test_Source_Positional_Rejected;

   procedure Test_Source_Environment_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32 llr_17_env.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Environment_Variable (App, Age_Args.Create_Environment_Variable (Name => "ACLIDA_T32_AGE"));
      Integ.Set_Env ("ACLIDA_T32_AGE", "200");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert_Rejected (Run, Age_Message, "environment");
         Assert (Ada.Strings.Fixed.Index (Run.Stderr, "ACLIDA_T32_AGE") > 0, "the variable is named; " & Run.Stderr);
      end;
   end Test_Source_Environment_Rejected;

   procedure Test_Source_Variadic_Environment_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32 llr_17_env.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Add_Environment_Variable
        (App, Age_Args.Create_Environment_Variable (Name => "ACLIDA_T32_AGES", Arity_In => Aclida.CLI.Arity.One_Plus));
      Integ.Set_Env ("ACLIDA_T32_AGES", "10:200");
      Assert_Rejected (Integ.Run_Captured (App, ""), Age_Message, "variadic environment");
   end Test_Source_Variadic_Environment_Rejected;

   procedure Test_Source_Provider_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32 llr_20_shell.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Provider : aliased Age_Provider;
   begin
      Provider.Match_Name := +"age";
      Provider.Answer := +"200";
      Root.Add_Option (App, Age_Args.Create_Option (Long_Name => "age", Description => "age"));
      Root.Register_Value_Provider (App, Provider'Unchecked_Access);
      Assert_Rejected (Integ.Run_Captured (App, ""), Age_Message, "configuration provider");
   end Test_Source_Provider_Rejected;

   procedure Test_Source_Validator_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Age : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age", Description => "age");
   begin
      Age_Args.Add_Validator (Age, Not_Seven'Access);
      Root.Add_Option (App, Age);
      Assert_Rejected (Integ.Run_Captured (App, "--age 7"), "seven is not accepted", "validator");
   end Test_Source_Validator_Rejected;

   overriding
   procedure Register_Tests (T : in out Constraint_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Collects_Every_Failure'Access, "Every failing rule is reported together (VAL-015, ADR-0030)");
      Register_Routine
        (T,
         Test_Argv_Option_Rejected_Value_Is_Diagnostic'Access,
         "llr_9_val.32: an argv value rejected by conversion is a usage diagnostic");
      Register_Routine (T, Test_Fatal_Short_Circuits'Access, "A Fatal rule short-circuits (VAL-015 amended)");
      Register_Routine
        (T, Test_Short_Circuit_Conversion_No_Stop'Access, "A short-circuited conversion-failed branch does not stop");
      Register_Routine
        (T,
         Test_Presence_Only_Conversion_No_Stop'Access,
         "A presence-only relationship does not stop on a conversion failure");
      Register_Routine
        (T, Test_Value_Comparison_Conversion_Blocks'Access, "A value comparison reading a conversion failure stops");
      Register_Routine (T, Test_Range_Conversion_Blocks'Access, "A range reading a conversion failure stops");
      Register_Routine (T, Test_Kleene_Mixed_Or_No_Stop'Access, "Unknown or else True is True and does not stop");
      Register_Routine (T, Test_Kleene_Mixed_And_Blocks'Access, "Unknown and then True is Unknown and stops");
      Register_Routine (T, Test_Mutually_Exclusive'Access, "Mutual exclusion (DIAG-007 AC1)");
      Register_Routine
        (T, Test_Mutually_Exclusive_Non_ASCII_Names'Access, "Mutual exclusion names non-ASCII options octet for octet");
      Register_Routine (T, Test_Requires'Access, "Requires, help for the missing option");
      Register_Routine (T, Test_Value_Condition'Access, "Condition on a value, With_Message (DIAG-007 AC2-3)");
      Register_Routine (T, Test_Default_Not_Present'Access, "A default is not present (VAL-003 AC1, KI-032)");
      Register_Routine
        (T, Test_Default_Value_Condition_Not_Present'Access, "A default does not fire a value condition (VAL-004)");
      Register_Routine
        (T,
         Test_Range_Rule_Presence_Sources'Access,
         "A range rule reads argv, environment and configuration, not the default");
      Register_Routine
        (T,
         Test_Requires_Presence_Sources'Access,
         "Requires is satisfied by argv, bound environment and configuration, not the default");
      Register_Routine (T, Test_Warning_Rule_Does_Not_Block'Access, "As_Warning does not block (VAL-016)");
      Register_Routine (T, Test_Requires_One_Of'Access, "One of, no condition token (DIAG-007)");
      Register_Routine (T, Test_Forbids_Value_Condition'Access, "Forbids under a value condition (DIAG-007)");
      Register_Routine (T, Test_Requires_Value_Condition'Access, "Requires under a value condition (DIAG-007)");
      Register_Routine
        (T,
         Test_Several_Forbidden_Primary_Is_First_In_Command_Line'Access,
         "Several forbidden: primary is first in command-line order (DIAG-007)");
      Register_Routine
        (T,
         Test_Several_Forbidden_Primary_In_Rule_Order'Access,
         "Several forbidden in rule order: primary stays first (DIAG-007)");
      Register_Routine
        (T,
         Test_Several_Requirers_Primary_Is_First_In_Command_Line'Access,
         "Several requirers: primary is first in command-line order (DIAG-007)");
      Register_Routine
        (T,
         Test_Value_Rule_With_Message_Missing_Insertion_Is_Primary'Access,
         "Value rule with a message and a missing argument: insertion is primary (DIAG-007)");
      Register_Routine
        (T,
         Test_Value_Condition_Without_Target_States_Condition_First'Access,
         "Value condition without target states the condition first (DIAG-007)");
      Register_Routine (T, Test_String_Value_Condition'Access, "String condition on a value (DIAG-007)");
      Register_Routine
        (T,
         Test_Silent_Effect_Failure_Names_Effect_Then_Condition'Access,
         "Silent effect failure names the effect, then the condition (llr_15_diagnostics.7)");
      Register_Routine
        (T,
         Test_Silent_Unconditional_Failure_Reads_As_Not_Allowed'Access,
         "Silent unconditional failure reads as not allowed (llr_15_diagnostics.7)");
      Register_Routine
        (T,
         Test_Not_Comparison_Absent_Option_Is_Named'Access,
         "Not on an absent option names the absence (llr_9_val.4, C.1 cas 1)");
      Register_Routine
        (T,
         Test_Declared_Default_Absent_Is_Named_Absent'Access,
         "A declared default still names the absence (llr_9_val.4, C.1 cas 9)");
      Register_Routine
        (T, Test_Direct_Absent_Condition_Is_Named'Access, "Absent condition names the absence (C.1 cas 7)");
      Register_Routine
        (T, Test_Double_Negation_Text_Is_Folded'Access, "Double negation reads as its operand (C.1 cas 8)");
      Register_Routine
        (T, Test_Not_And_Names_Only_Failing_Operand'Access, "Not And names only the failing operand (C.1 cas 4)");
      Register_Routine
        (T,
         Test_Two_Forbidden_Primary_Is_First_On_Command_Line'Access,
         "Two forbidden under a negated value: primary first (C.1 cas 12)");
      Register_Routine
        (T,
         Test_Rule_Text_Keeps_Presence_Under_Negated_Value'Access,
         "Rule_Text keeps the presence under a negated value (A.1)");
      Register_Routine
        (T, Test_String_Conditions_Render_UTF_8'Access, "String conditions render UTF-8 values exactly (S5c)");
      Register_Routine
        (T, Test_Range_Absent_Option_Is_Named'Access, "Not on an absent range names the absence (C.1 cas 1, range)");
      Register_Routine
        (T,
         Test_Not_Present_Requires_Names_Absence'Access,
         "Not Present requires names the absence, insertion primary (C.1 cas 3)");
      Register_Routine
        (T,
         Test_Not_Comparison_Present_Value_States_Negated_Condition'Access,
         "Not on a present value states the negated condition (C.1 cas 2)");
      Register_Routine
        (T, Test_Environment_Value_Has_No_Token_Span'Access, "Environment value: no span on the value (C.1 cas 10)");
      Register_Routine
        (T, Test_With_Message_Absent_Cause_Is_Noted'Access, "With_Message: the absence is noted (C.1 cas 11)");
      Register_Routine
        (T,
         Test_With_Message_Naming_Absent_Adds_No_Note'Access,
         "With_Message naming the absent argument: no note (C.1 cas 11)");
      Register_Routine
        (T,
         Test_Exclusion_Under_Value_Condition_States_Condition'Access,
         "Exclusion under a value condition states the condition (llr_15_diagnostics.7)");
      Register_Routine
        (T, Test_Must_Have_Exactly_One_Text_And_References'Access, "Exactly-one effect: text and referenced arguments");
      Register_Routine
        (T, Test_String_Equals_Absent_Is_Named'Access, "Not Equals on an absent string names the absence (C.1 string)");
      Register_Routine
        (T, Test_String_Length_Absent_Is_Named'Access, "Not Length on an absent string names the absence (C.1 string)");
      Register_Routine
        (T,
         Test_String_Pattern_Absent_Is_Named'Access,
         "Not Pattern on an absent string names the absence (C.1 string)");
      Register_Routine
        (T, Test_String_One_Of_Absent_Is_Named'Access, "Not One_Of on an absent string names the absence (C.1 string)");
      Register_Routine
        (T,
         Test_String_Char_Set_Absent_Is_Named'Access,
         "Not Char_Set on an absent string names the absence (C.1 string)");
      Register_Routine
        (T,
         Test_Short_Circuited_Operand_Names_Nothing'Access,
         "A short-circuited extension is not evaluated and names nothing (C.1 cas 14/llr_9_val.37)");
      Register_Routine
        (T,
         Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule'Access,
         "Or: a True operand short-circuits the extension in a failed rule (llr_9_val.37)");
      Register_Routine
        (T,
         Test_Or_Operand_Evaluated_Once_In_Failed_Rule'Access,
         "Or: the extension operand is evaluated once in a failed rule (llr_9_val.37)");
      Register_Routine
        (T,
         Test_Not_And_Unknown_False_Names_Only_False_Operand'Access,
         "Not And with an Unknown operand names only the False operand (llr_9_val.17)");
      Register_Routine
        (T,
         Test_Fifteen_Witnesses_Keep_Forbidden_Target'Access,
         "Fifteen witnesses: the forbidden target is named with every witness (llr_15_diagnostics.18)");
      Register_Routine
        (T,
         Test_Sixteen_Witnesses_Keep_Effect_Target'Access,
         "Sixteen witnesses: the forbidden target is kept, windowed (llr_15_diagnostics.18)");
      Register_Routine
        (T,
         Test_Seventeen_Witnesses_Keep_Effect_Target'Access,
         "Seventeen witnesses: the forbidden target is kept, windowed (llr_15_diagnostics.18)");
      Register_Routine
        (T,
         Test_Exactly_One_Conflict_Excludes_Condition_Witness'Access,
         "Exactly_One under a condition does not list the condition (écart #6)");
      Register_Routine
        (T,
         Test_String_Conversion_Failure_Reachability'Access,
         "F5 probe: a string leaf is never blocked by a conversion failure (llr_9_val.17)");
      Register_Routine
        (T,
         Test_Or_Omits_Absent_Operand_When_Other_Is_True'Access,
         "Or omits the absent operand when the other is true (C.1 cas 5, non-regression)");
      Register_Routine
        (T,
         Test_Unknown_Root_Failed_Effect_Names_No_Condition'Access,
         "Unknown root names no condition, the effect text only (C.1 cas 6)");
      Register_Routine
        (T,
         Test_Application_Condition_Output_Unchanged'Access,
         "An Evaluate-only extension keeps its output (llr_9_val.37)");
      Register_Routine (T, Test_Exactly_One'Access, "Exactly_One: none, one, two (VAL-003)");
      Register_Routine
        (T, Test_Sensitive_Mutual_Exclusion_Redacted'Access, "A86: sensitive value redacted in a relationship excerpt");
      Register_Routine
        (T, Test_Sensitive_Value_Condition_Redacted'Access, "A86: sensitive value redacted under a value condition");
      Register_Routine
        (T, Test_Sensitive_Attached_Forms_Redacted'Access, "A86: attached value forms redacted (--opt=value, -ovalue)");
      Register_Routine
        (T,
         Test_PreBind_Unknown_Option_After_Sensitive'Access,
         "A89: pre-bind unknown option after a sensitive value is redacted");
      Register_Routine
        (T,
         Test_PreBind_Missing_Value_After_Sensitive'Access,
         "A89: pre-bind missing value after a sensitive value is redacted");
      Register_Routine (T, Test_Wide_CJK_Before_Span'Access, "A89: CJK token before a span aligns by display width");
      Register_Routine (T, Test_Wide_CJK_Sensitive_Value_Redacted'Access, "A89: CJK sensitive value redacted to ***");
      Register_Routine
        (T, Test_Wide_Combining_Before_Span'Access, "A89: combining mark before a span does not shift carets");
      Register_Routine (T, Test_A91_Variadic_Redacted'Access, "A91: variadic values redacted");
      Register_Routine (T, Test_A91_Attached_PreBind_Redacted'Access, "A91: attached pre-bind values redacted");
      Register_Routine
        (T, Test_A91_Positional_PreBind_Redacted'Access, "A91: declared-sensitive positional pre-bind redacted");
      Register_Routine (T, Test_A91_Fallback_Redacted'Access, "A91: conservative fallback redacts the unparsed tail");
      Register_Routine (T, Test_A91_Stage2_No_Raise'Access, "A91: stage-2 clipping does not raise");
      Register_Routine (T, Test_Stage2_Window_No_Raise'Access, "A89/A91: stage-2 window clips without raising");
      Register_Routine
        (T, Test_A92_Clustered_Short_Separate_Value'Access, "A92: clustered short separate value redacted");
      Register_Routine
        (T, Test_A92_Subcommand_Positional_Redacted'Access, "A92: subcommand sensitive positional redacted");
      Register_Routine
        (T, Test_A92_Scopeless_Positional_Unchanged'Access, "A92: scopeless positional renders unchanged");
      Register_Routine
        (T, Test_A92_Fallback_Known_Spelling_Redacted'Access, "A92: known-spelling sensitive value redacted");
      Register_Routine
        (T, Test_A92_Inherited_Positional_Scopes'Access, "A92: inherited/scoped sensitive positional redaction");
      Register_Routine
        (T, Test_A91_Non_Sensitive_Option_Value_Shown'Access, "A91: non-sensitive option value verbatim");
      Register_Routine
        (T, Test_A84_Sensitive_Positional_Conversion_Masked'Access, "A84: sensitive positional conversion masked");
      Register_Routine
        (T,
         Test_A84_Non_Sensitive_Positional_Conversion_Verbatim'Access,
         "A84: non-sensitive positional conversion verbatim");
      Register_Routine (T, Test_A91_Bare_Optional_Value_Kept'Access, "A91: bare optional-value occurrence kept");
      Register_Routine
        (T, Test_A84_Custom_Option_Rejection_Masked'Access, "A84: custom Option Rejection_Message masked");
      Register_Routine
        (T, Test_Source_Positional_Rejected'Access, "llr_9_val.32: a rejected positional is a usage diagnostic");
      Register_Routine
        (T, Test_Source_Environment_Rejected'Access, "llr_9_val.32: a rejected environment value names the variable");
      Register_Routine
        (T, Test_Source_Variadic_Environment_Rejected'Access, "llr_9_val.32: a rejected variadic environment element");
      Register_Routine
        (T, Test_Source_Provider_Rejected'Access, "llr_9_val.32: a rejected configuration provider value");
      Register_Routine
        (T, Test_Source_Validator_Rejected'Access, "llr_9_val.33: a rejecting validator is a diagnostic");
      Register_Routine (T, Test_A84_Custom_Invalid_Default'Access, "A84: custom invalid declared default");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constraint_Test));
      return Result;
   end Suite;

end Aclida_Constraint_Diagnostics_Tests;
