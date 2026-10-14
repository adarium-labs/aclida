-------------------------------------------------------------------------------
--  Aclida_Typed_Relationships_Tests - Tests for Typed Relationship Helpers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-003) @relation(FUNC-VAL-011)

with Ada.Strings.Fixed;

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Validation.Typed_Relationships;

with Aclida_Integration_Support;
with String_Types; use String_Types;

package body Aclida_Typed_Relationships_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   LF : constant String := [1 => ASCII.LF];

   ---------------------------------------------------------------------------
   --  Test Types
   ---------------------------------------------------------------------------

   type Age_Range is range 0 .. 150;
   package Age_Options is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   type Auth_Method is (Basic, OAuth, ApiKey, Certificate);
   package Auth_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Auth_Method);

   ---------------------------------------------------------------------------
   --  End-to-end fixture: one root command, one handler spy
   ---------------------------------------------------------------------------

   Handler_Ran : Boolean := False;

   procedure Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Ran := True;
   end Handler;

   function New_App return Root.Root_Command_Access
   is (Root.New_Root_Command (Name => +"app", Description => +"relationship fixture", Handler => Handler'Access));

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => +Long, Description => +("flag " & Long)));

   function As_Arg (Flag : Args.Flag_Access) return Args.Argument_Access
   is (Args.To_Argument_Access (Flag));

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   --  A satisfied run: exit 0, the handler runs, no error diagnostic.
   procedure Assert_Satisfied (App : Root.Root_Command_Access; Line : String; Label : String) is
   begin
      Handler_Ran := False;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
      begin
         Assert (Run.Code = Root.Exit_Success, Label & ": expected exit 0, got" & Run.Code'Image & LF & Run.Stderr);
         Assert (Handler_Ran, Label & ": the handler must run");
         Assert (not Has (Run.Stderr, "error:"), Label & ": no error expected, got" & LF & Run.Stderr);
      end;
   end Assert_Satisfied;

   --  A violated run: usage error, the expected diagnostic, no handler.
   procedure Assert_Violated (App : Root.Root_Command_Access; Line : String; Message : String; Label : String) is
   begin
      Handler_Ran := False;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error, Label & ": expected usage error, got" & Run.Code'Image & LF & Run.Stderr);
         Assert (Has (Run.Stderr, Message), Label & ": expected [" & Message & "], got" & LF & Run.Stderr);
         Assert (not Handler_Ran, Label & ": no handler may run");
      end;
   end Assert_Violated;

   ---------------------------------------------------------------------------
   --  Test Case: Relationship Pattern Evaluation
   ---------------------------------------------------------------------------

   type Pattern_Creation_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Pattern_Creation_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Pattern_Creation_Test);

   procedure Test_Mutually_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Co_Occurring (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Requires_Single (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Implies (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Pattern_Creation_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Relationship Pattern Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Pattern_Creation_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Mutually_Exclusive'Access, AUnit.Format ("Mutually_Exclusive evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_One'Access, AUnit.Format ("At_Least_One evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_One'Access, AUnit.Format ("Exactly_One evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Co_Occurring'Access, AUnit.Format ("Co_Occurring evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Requires_Single'Access, AUnit.Format ("Requires (single target) evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Requires_Multiple'Access, AUnit.Format ("Requires (multiple targets) evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Implies'Access, AUnit.Format ("Implies evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Conflicts'Access, AUnit.Format ("Conflicts evaluated")));
   end Register_Tests;

   procedure Test_Mutually_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access := Switch ("verbose");
      Quiet   : constant Args.Flag_Access := Switch ("quiet");
   begin
      Root.Add_Flag (App, Verbose);
      Root.Add_Flag (App, Quiet);
      Root.Add_Constraint (App, TR.Mutually_Exclusive ([As_Arg (Verbose), As_Arg (Quiet)]));

      Assert_Satisfied (App, "--verbose", "one of the pair is accepted");
      Assert_Violated
        (App,
         "--verbose --quiet",
         "options '--verbose', '--quiet' cannot be used together",
         "the two are mutually exclusive");
   end Test_Mutually_Exclusive;

   procedure Test_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := New_App;
      From_File  : constant Args.Flag_Access := Switch ("from-file");
      From_Stdin : constant Args.Flag_Access := Switch ("from-stdin");
   begin
      Root.Add_Flag (App, From_File);
      Root.Add_Flag (App, From_Stdin);
      Root.Add_Constraint (App, TR.At_Least_One ([As_Arg (From_File), As_Arg (From_Stdin)]));

      Assert_Violated (App, "", "one of '--from-file', '--from-stdin' is required", "none present");
      Assert_Satisfied (App, "--from-file", "one present satisfies");
   end Test_At_Least_One;

   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Mode_A : constant Args.Flag_Access := Switch ("mode-a");
      Mode_B : constant Args.Flag_Access := Switch ("mode-b");
      Mode_C : constant Args.Flag_Access := Switch ("mode-c");
   begin
      Root.Add_Flag (App, Mode_A);
      Root.Add_Flag (App, Mode_B);
      Root.Add_Flag (App, Mode_C);
      Root.Add_Constraint (App, TR.Exactly_One ([As_Arg (Mode_A), As_Arg (Mode_B), As_Arg (Mode_C)]));

      Assert_Violated (App, "", "one of '--mode-a', '--mode-b', '--mode-c' is required", "none present");
      Assert_Satisfied (App, "--mode-b", "one present satisfies");
      Assert_Violated
        (App, "--mode-a --mode-c", "options '--mode-a', '--mode-c' cannot be used together", "two present");
   end Test_Exactly_One;

   procedure Test_Co_Occurring (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Encrypt : constant Args.Flag_Access := Switch ("encrypt");
      Sign    : constant Args.Flag_Access := Switch ("sign");
   begin
      Root.Add_Flag (App, Encrypt);
      Root.Add_Flag (App, Sign);
      Root.Add_Constraint (App, TR.Co_Occurring ([As_Arg (Encrypt), As_Arg (Sign)]));

      Assert_Satisfied (App, "", "none present satisfies");
      Assert_Satisfied (App, "--encrypt --sign", "both present satisfies");
      --  Partial presence is the interesting violated case.
      Assert_Violated (App, "--encrypt", "'--encrypt' requires '--sign'", "only encrypt present");
      Assert_Violated (App, "--sign", "'--sign' requires '--encrypt'", "only sign present");
   end Test_Co_Occurring;

   procedure Test_Requires_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Compress : constant Args.Flag_Access := Switch ("compress");
      Output   : constant Args.Flag_Access := Switch ("output");
   begin
      Root.Add_Flag (App, Compress);
      Root.Add_Flag (App, Output);
      Root.Add_Constraint (App, TR.Requires (As_Arg (Compress), As_Arg (Output)));

      Assert_Satisfied (App, "", "the source is absent, the rule does not fire");
      Assert_Satisfied (App, "--compress --output", "both present satisfies");
      Assert_Violated (App, "--compress", "'--compress' requires '--output'", "source present, target missing");
   end Test_Requires_Single;

   procedure Test_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      SSL  : constant Args.Flag_Access := Switch ("ssl");
      Cert : constant Args.Flag_Access := Switch ("cert");
      Key  : constant Args.Flag_Access := Switch ("key");
   begin
      Root.Add_Flag (App, SSL);
      Root.Add_Flag (App, Cert);
      Root.Add_Flag (App, Key);
      Root.Add_Constraint (App, TR.Requires (As_Arg (SSL), [As_Arg (Cert), As_Arg (Key)]));

      Assert_Satisfied (App, "", "the source is absent");
      Assert_Satisfied (App, "--ssl --cert --key", "all targets present satisfies");
      Assert_Violated (App, "--ssl", "'--ssl' requires '--cert', '--key'", "both targets missing");
      Assert_Violated (App, "--ssl --cert", "'--ssl' requires '--key'", "one target missing");
   end Test_Requires_Multiple;

   procedure Test_Implies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Debug   : constant Args.Flag_Access := Switch ("debug");
      Verbose : constant Args.Flag_Access := Switch ("verbose");
   begin
      Root.Add_Flag (App, Debug);
      Root.Add_Flag (App, Verbose);
      Root.Add_Constraint (App, TR.Implies (As_Arg (Debug), As_Arg (Verbose)));

      Assert_Satisfied (App, "", "the antecedent is absent");
      Assert_Satisfied (App, "--debug --verbose", "the antecedent and the consequent are present");
      --  The violated path llr_9_val.3 requires: antecedent present, target missing.
      Assert_Violated (App, "--debug", "'--debug' requires '--verbose'", "implied target missing");
   end Test_Implies;

   procedure Test_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Json : constant Args.Flag_Access := Switch ("json");
      Xml  : constant Args.Flag_Access := Switch ("xml");
   begin
      Root.Add_Flag (App, Json);
      Root.Add_Flag (App, Xml);
      Root.Add_Constraint (App, TR.Conflicts (As_Arg (Json), As_Arg (Xml)));

      Assert_Satisfied (App, "", "neither is present");
      Assert_Satisfied (App, "--json", "one of the two is accepted");
      Assert_Violated (App, "--json --xml", "options '--json', '--xml' cannot be used together", "the two conflict");
   end Test_Conflicts;

   ---------------------------------------------------------------------------
   --  Test Case: Ergonomic Helper Functions (Integers)
   ---------------------------------------------------------------------------

   type Integer_Helpers_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Integer_Helpers_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Integer_Helpers_Test);

   procedure Test_When_Less_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Less_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Greater_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Greater_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_In_Range_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_In_Range_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Integer_Helpers_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Ergonomic Helper Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Integer_Helpers_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Less_Than_Requires'Access, AUnit.Format ("When_Less_Than_Requires evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Less_Than_Forbids'Access, AUnit.Format ("When_Less_Than_Forbids evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Greater_Than_Requires'Access, AUnit.Format ("When_Greater_Than_Requires evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Greater_Than_Forbids'Access, AUnit.Format ("When_Greater_Than_Forbids evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_In_Range_Requires'Access, AUnit.Format ("When_In_Range_Requires evaluated")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_In_Range_Forbids'Access, AUnit.Format ("When_In_Range_Forbids evaluated")));
   end Register_Tests;

   function Age_Option return Args.Argument_Access
   is (Age_Options.Create_Option (Long_Name => +"age", Description => +"User age"));

   procedure Test_When_Less_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Age     : constant Args.Argument_Access := Age_Option;
      Consent : constant Args.Flag_Access := Switch ("parental-consent");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Consent);
      Root.Add_Constraint (App, Age_Options.When_Less_Than_Requires (Age, 18, [As_Arg (Consent)]));

      Assert_Satisfied (App, "--age 20", "the condition is false");
      Assert_Satisfied (App, "--age 15 --parental-consent", "the condition and the target hold");
      Assert_Violated
        (App, "--age 15", "when '--age' < '18', '--parental-consent' is required", "under 18 without consent");
   end Test_When_Less_Than_Requires;

   procedure Test_When_Less_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Age     : constant Args.Argument_Access := Age_Option;
      Alcohol : constant Args.Flag_Access := Switch ("alcohol");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Alcohol);
      Root.Add_Constraint (App, Age_Options.When_Less_Than_Forbids (Age, 21, [As_Arg (Alcohol)]));

      Assert_Satisfied (App, "--age 15", "the condition holds but the target is absent");
      Assert_Satisfied (App, "--age 25 --alcohol", "the condition is false");
      Assert_Violated
        (App, "--age 15 --alcohol", "when '--age' < '21', '--alcohol' cannot be used", "under 21 with alcohol");
   end Test_When_Less_Than_Forbids;

   procedure Test_When_Greater_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App             : constant Root.Root_Command_Access := New_App;
      Age             : constant Args.Argument_Access := Age_Option;
      Senior_Discount : constant Args.Flag_Access := Switch ("senior-discount");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Senior_Discount);
      Root.Add_Constraint (App, Age_Options.When_Greater_Than_Requires (Age, 65, [As_Arg (Senior_Discount)]));

      Assert_Satisfied (App, "--age 60", "the condition is false");
      Assert_Satisfied (App, "--age 70 --senior-discount", "the condition and the target hold");
      Assert_Violated
        (App, "--age 70", "when '--age' > '65', '--senior-discount' is required", "over 65 without the discount");
   end Test_When_Greater_Than_Requires;

   procedure Test_When_Greater_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App              : constant Root.Root_Command_Access := New_App;
      Age              : constant Args.Argument_Access := Age_Option;
      Student_Discount : constant Args.Flag_Access := Switch ("student-discount");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Student_Discount);
      Root.Add_Constraint (App, Age_Options.When_Greater_Than_Forbids (Age, 25, [As_Arg (Student_Discount)]));

      Assert_Satisfied (App, "--age 20 --student-discount", "the condition is false");
      Assert_Satisfied (App, "--age 30", "the condition holds but the target is absent");
      Assert_Violated
        (App,
         "--age 30 --student-discount",
         "when '--age' > '25', '--student-discount' cannot be used",
         "over 25 with the discount");
   end Test_When_Greater_Than_Forbids;

   procedure Test_When_In_Range_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App          : constant Root.Root_Command_Access := New_App;
      Age          : constant Args.Argument_Access := Age_Option;
      Working_Visa : constant Args.Flag_Access := Switch ("working-visa");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Working_Visa);
      Root.Add_Constraint (App, Age_Options.When_In_Range_Requires (Age, 18, 65, [As_Arg (Working_Visa)]));

      Assert_Satisfied (App, "--age 70", "the condition is false");
      Assert_Satisfied (App, "--age 30 --working-visa", "the condition and the target hold");
      Assert_Violated
        (App,
         "--age 30",
         "when '--age' in the range 18 .. 65, '--working-visa' is required",
         "in range without the visa");
   end Test_When_In_Range_Requires;

   procedure Test_When_In_Range_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App            : constant Root.Root_Command_Access := New_App;
      Age            : constant Args.Argument_Access := Age_Option;
      Extreme_Sports : constant Args.Flag_Access := Switch ("extreme-sports");
   begin
      Root.Add_Option (App, Age);
      Root.Add_Flag (App, Extreme_Sports);
      Root.Add_Constraint (App, Age_Options.When_In_Range_Forbids (Age, 0, 16, [As_Arg (Extreme_Sports)]));

      Assert_Satisfied (App, "--age 20 --extreme-sports", "the condition is false");
      Assert_Satisfied (App, "--age 10", "the condition holds but the target is absent");
      Assert_Violated
        (App,
         "--age 10 --extreme-sports",
         "when '--age' in the range 0 .. 16, '--extreme-sports' cannot be used",
         "in range with the forbidden target");
   end Test_When_In_Range_Forbids;

   ---------------------------------------------------------------------------
   --  Test Case: Ergonomic Helper Functions (Enumerations)
   ---------------------------------------------------------------------------

   type Enum_Helpers_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Enum_Helpers_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Enum_Helpers_Test);

   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Enum_Helpers_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Ergonomic Helper Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Enum_Helpers_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Value_Requires'Access, AUnit.Format ("When_Value_Requires evaluated")));
      AUnit.Test_Cases.Add_Routine (T, (Test_When_Value_Forbids'Access, AUnit.Format ("When_Value_Forbids evaluated")));
   end Register_Tests;

   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App         : constant Root.Root_Command_Access := New_App;
      Auth_Option : constant Args.Argument_Access :=
        Auth_Options.Create_Option (Long_Name => +"auth-method", Description => +"Authentication method");
      Username    : constant Args.Flag_Access := Switch ("username");
      Password    : constant Args.Flag_Access := Switch ("password");
   begin
      Root.Add_Option (App, Auth_Option);
      Root.Add_Flag (App, Username);
      Root.Add_Flag (App, Password);
      Root.Add_Constraint
        (App, Auth_Options.When_Value_Requires (Auth_Option, Basic, [As_Arg (Username), As_Arg (Password)]));

      Assert_Satisfied (App, "--auth-method oauth", "the condition is false");
      Assert_Satisfied (App, "--auth-method basic --username --password", "the condition and the targets hold");
      Assert_Violated
        (App,
         "--auth-method basic",
         "when '--auth-method' = 'basic', '--username', '--password' are required",
         "basic without the credentials");
   end Test_When_Value_Requires;

   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      App         : constant Root.Root_Command_Access := New_App;
      Auth_Option : constant Args.Argument_Access :=
        Auth_Options.Create_Option (Long_Name => +"auth-method", Description => +"Authentication method");
      Admin       : constant Args.Flag_Access := Switch ("admin");
   begin
      Root.Add_Option (App, Auth_Option);
      Root.Add_Flag (App, Admin);
      Root.Add_Constraint (App, Auth_Options.When_Value_Forbids (Auth_Option, ApiKey, [As_Arg (Admin)]));

      Assert_Satisfied (App, "--auth-method apikey", "the condition holds but the target is absent");
      Assert_Satisfied (App, "--auth-method oauth --admin", "the condition is false");
      Assert_Violated
        (App,
         "--auth-method apikey --admin",
         "when '--auth-method' = 'apikey', '--admin' cannot be used",
         "apikey with the forbidden target");
   end Test_When_Value_Forbids;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Pattern_Creation_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Integer_Helpers_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Enum_Helpers_Test));
      return Result;
   end Suite;

end Aclida_Typed_Relationships_Tests;
