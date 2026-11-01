-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Floats_Tests - Tests for Float Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Arguments;
with Aclida.Errors;
with String_Types;          use String_Types;

package body Aclida_Types_Constrained_Floats_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Float Types for Testing
   ---------------------------------------------------------------------------

   --  Temperature: absolute zero to reasonable max
   type Temperature is digits 6 range -273.15 .. 1_000_000.0;

   --  Probability: 0.0 to 1.0
   type Probability is digits 8 range 0.0 .. 1.0;

   --  Percentage: 0.0 to 100.0
   type Percentage is digits 4 range 0.0 .. 100.0;

   --  Instantiate the generic for each test type
   package Temp_Args is new Aclida.CLI.Types.Constrained.Floats (T => Temperature);
   package Prob_Args is new Aclida.CLI.Types.Constrained.Floats (T => Probability);
   package Pct_Args is new Aclida.CLI.Types.Constrained.Floats (T => Percentage);

   use type Aclida.CLI.Arguments.Category_Access;

   --  Test category constant (Category_Access references long-lived storage).
   Weather_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Weather Options"), Description => Empty_String);

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result;

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result (To_String_Type ("20.0"), To_String_Type ("Room temperature"));
   end Static_Completion_Provider;

   function Make_Temperature_Vector (A, B : Temperature) return Temp_Args.Value_Vector is
      Result : Temp_Args.Value_Vector;
   begin
      Temp_Args.Value_Vectors.Append (Result, A);
      Temp_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Temperature_Vector;

   ---------------------------------------------------------------------------
   --  Test Case: Temperature Operations
   ---------------------------------------------------------------------------
   type Temp_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Temp_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Temp_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Temp (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Negative_Temp (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Huge_Literal_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Literal_Rounds_Exactly (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Huge_Literal_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.28
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
      Huge_Opt : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
   begin
      --  8e39 is above Float'Last but well inside Long_Float: the conversion
      --  succeeds and the Temperature constraint reports the range, with the
      --  value quoted. Only that diagnostic is accepted: a different
      --  Constraint_Error (or a raise from the numeral reader) fails the test.
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("8e39"));
         Assert (False, "8e39 must fail the Temperature constraint");
      exception
         when Error : Constraint_Error =>
            Assert
              (Ada.Exceptions.Exception_Message (Error)
               = "value '8e39' is not in the range " & As_UTF_8 (Temp_Args.Range_Description),
               "8e39 is reported as out of range: " & Ada.Exceptions.Exception_Message (Error));
      end;

      --  1e999 is beyond Long_Float: the numeral reader returns a Failure and
      --  the option reports the value it was given, as a diagnostic.
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Huge_Opt.all, To_String_Type ("1e999"));
         Assert (False, "1e999 must fail the Temperature constraint");
      exception
         when Error : Constraint_Error =>
            Assert
              (Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (Error), "value '1e999' is not") = 1,
               "1e999 is reported with the value quoted: " & Ada.Exceptions.Exception_Message (Error));
      end;
   end Test_Huge_Literal_Rejected;

   procedure Test_Literal_Rounds_Exactly (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      Long_Opt  : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
      Plain_Opt : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
      Zero_Opt  : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
   begin
      --  A 17-digit numeral is rounded from its exact value: it converts to the
      --  same Temperature as the short numeral it equals.
      Aclida.CLI.Arguments.Add_Value_From_String (Long_Opt.all, To_String_Type ("36.60000000000000001"));
      Aclida.CLI.Arguments.Add_Value_From_String (Plain_Opt.all, To_String_Type ("36.6"));
      Assert
        (Temp_Args.Get_Value (Long_Opt) = Temp_Args.Get_Value (Plain_Opt),
         "a 17-digit numeral rounds to the same Temperature as 36.6");

      --  A negative zero numeral keeps its sign.
      Aclida.CLI.Arguments.Add_Value_From_String (Zero_Opt.all, To_String_Type ("-0.0"));
      Assert (Temperature'Copy_Sign (1.0, Temp_Args.Get_Value (Zero_Opt)) = -1.0, "-0.0 keeps its sign");
   end Test_Literal_Rounds_Exactly;

   overriding
   function Name (T : Temp_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Temperature Float Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Temp_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Temp'Access, AUnit.Format ("Parse valid temperature")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Negative_Temp'Access, AUnit.Format ("Parse negative temperature")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Temp_Out_Of_Range'Access, AUnit.Format ("Parse out of range temperature")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Temp_Not_Number'Access, AUnit.Format ("Parse non-numeric temperature")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata_Parity'Access, AUnit.Format ("Create option with full metadata parity")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Default_Collection'Access, AUnit.Format ("Create argument with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create option with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Huge_Literal_Rejected'Access, AUnit.Format ("Parse an exponent beyond Float range")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Literal_Rounds_Exactly'Access, AUnit.Format ("Parse a 17-digit numeral and a negative zero")));
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access :=
        Temp_Args.Create_Option
          (Long_Name   => To_String_Type ("temperature"),
           Short_Name  => 't',
           Description => To_String_Type ("Temperature in Celsius"));
   begin
      Assert (not Temp_Args.Has_Value (Temp_Opt), "Option without default should have no value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 0, "Value count should be 0");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Temp_Opt)) = "temperature", "Name should be 'temperature'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Temp_Opt) = 't', "Short name should be 't'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access :=
        Temp_Args.Create_Option
          (Long_Name   => To_String_Type ("temperature"),
           Short_Name  => 't',
           Description => To_String_Type ("Temperature in Celsius"),
           Default     => 20.0);
   begin
      Assert (Temp_Args.Has_Value (Temp_Opt), "Option with default should have a value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 1, "Value count should be 1");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 20.0) < 0.001, "Default value should be 20.0");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Temp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("36.6"));
      Assert (Temp_Args.Has_Value (Temp_Opt), "Should have a value after successful parse");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 36.6) < 0.001, "Parsed value should be 36.6");
   end Test_Parse_Valid_Temp;

   procedure Test_Parse_Negative_Temp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("-40.5"));
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - (-40.5)) < 0.001, "Parsed value should be -40.5");
   end Test_Parse_Negative_Temp;

   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Temp_Opt     : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
      Parse_Failed : Boolean := False;
   begin
      --  Below absolute zero
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("-300.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-300.0' should fail (below absolute zero)");
   end Test_Parse_Invalid_Temp_Out_Of_Range;

   procedure Test_Parse_Invalid_Temp_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Temp_Opt     : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("hot"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing 'hot' should fail (not a number)");
   end Test_Parse_Invalid_Temp_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained float package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("20.0"));
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("25.5"));
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("30.0"));

      Assert (Temp_Args.Value_Count (Temp_Opt) = 3, "Should have 3 values");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 1) - 20.0) < 0.001, "First value should be 20.0");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 2) - 25.5) < 0.001, "Second value should be 25.5");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 3) - 30.0) < 0.001, "Third value should be 30.0");
   end Test_Multiple_Values;

   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option metadata-parity surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access :=
        Temp_Args.Create_Option
          (Long_Name           => To_String_Type ("temperature"),
           Short_Name          => 't',
           Description         => To_String_Type ("Temperature in Celsius"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("Use --temp instead"),
           Group_ID            => To_String_Type ("weather"),
           Category            => Weather_Options_Cat'Access,
           Hidden              => True,
           Inheritable         => False,
           Value_Hint          => File_Path,
           Completion_Provider => Static_Completion_Provider'Access,
           Env_Name            => To_String_Type ("APP_TEMP"),
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Allow_Empty_Env     => True,
           Default             => 20.0);
   begin
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Description (Temp_Opt)) = "Temperature in Celsius",
         "Description should match");
      Assert (Aclida.CLI.Arguments.Is_Deprecated (Temp_Opt), "Option should be deprecated");
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Deprecation_Message (Temp_Opt)) = "Use --temp instead",
         "Deprecation message should match");
      Assert (Aclida.CLI.Arguments.Get_Group_ID (Temp_Opt) = To_String_Type ("weather"), "Group ID should match");
      Assert (Aclida.CLI.Arguments.Get_Category (Temp_Opt) = Weather_Options_Cat'Access, "Category should match");
      Assert (Aclida.CLI.Arguments.Is_Hidden (Temp_Opt), "Option should be hidden");
      Assert (Aclida.CLI.Arguments.Is_Inheritable (Temp_Opt) = False, "Option should not be inheritable");
      Assert (Aclida.CLI.Arguments.Get_Value_Hint (Temp_Opt) = File_Path, "Value hint should match");
      Assert
        (Aclida.CLI.Arguments.Get_Completion_Provider (Temp_Opt) = Static_Completion_Provider'Access,
         "Completion provider should match");
      Assert (Aclida.CLI.Arguments.Get_Env_Name (Temp_Opt) = To_String_Type ("APP_TEMP"), "Env name should match");
      Assert (Aclida.CLI.Arguments.Is_Env_Explicit (Temp_Opt), "Env should be explicit");
      Assert (Aclida.CLI.Arguments.Is_Sensitive (Temp_Opt), "Sensitive flag should match");
      Assert (Aclida.CLI.Arguments.Has_Allow_Empty_Env (Temp_Opt), "Allow_Empty_Env should match");
   end Test_Create_Option_With_Metadata_Parity;

   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Temp_Args.Value_Vector := Make_Temperature_Vector (20.0, 25.5);
      Temp_Arg : Temp_Args.Argument_Access :=
        Temp_Args.Create_Argument (Name => To_String_Type ("temperatures"), Defaults => Defaults);
   begin
      Assert (Temp_Args.Has_Value (Temp_Arg), "Argument with defaults should have value");
      Assert (Temp_Args.Value_Count (Temp_Arg) = 2, "Argument should expose both default values");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Arg, 1) - 20.0) < 0.001, "First default should match");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Arg, 2) - 25.5) < 0.001, "Second default should match");
   end Test_Create_Argument_Default_Collection;

   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Temp_Args.Value_Vector := Make_Temperature_Vector (20.0, 25.5);
      Temp_Opt : Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => To_String_Type ("temperatures"), Defaults => Defaults);
   begin
      Assert (Temp_Args.Has_Value (Temp_Opt), "Option with defaults should have value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 2, "Option should expose both default values");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 1) - 20.0) < 0.001, "First default should match");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 2) - 25.5) < 0.001, "Second default should match");
   end Test_Create_Option_Default_Collection;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validators
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Float Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
   end Register_Tests;

   --  Custom validator: Probability must be > 0.0 (exclude exact zero)
   function Validate_Non_Zero (Value : Probability) return Validation_Result is
   begin
      if Value = 0.0 then
         return Validation_Failure (To_String_Type ("Probability must be greater than 0"));
      end if;
      return Validation_Success;
   end Validate_Non_Zero;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Prob_Opt : constant Prob_Args.Argument_Access :=
        Prob_Args.Create_Option (Long_Name => To_String_Type ("probability"));
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Prob_Opt.all, To_String_Type ("0.5"));
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Prob_Opt)),
         "Probability 0.5 should pass non-zero validation");
      Assert (abs (Prob_Args.Get_Value (Prob_Opt) - 0.5) < 0.0001, "Value should be 0.5");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Prob_Opt : constant Prob_Args.Argument_Access :=
        Prob_Args.Create_Option (Long_Name => To_String_Type ("probability"));
      Result   : Validation_Result;
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Prob_Opt.all, To_String_Type ("0.0"));
      Result := Aclida.CLI.Arguments.Validate (Prob_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Probability 0.0 should fail non-zero validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result))
         = To_String_Type ("Probability must be greater than 0"),
         "the validator message must be preserved, got '"
         & As_UTF_8 (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Percentage Type
   ---------------------------------------------------------------------------
   type Percentage_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Percentage_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Percentage_Test_Case);

   procedure Test_Percentage_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Percentage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Percentage Float Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Percentage_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Percentage_Range'Access, AUnit.Format ("Percentage range validation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Description'Access, AUnit.Format ("Range description for percentage")));
   end Register_Tests;

   procedure Test_Percentage_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Pct_Opt      : constant Pct_Args.Argument_Access :=
        Pct_Args.Create_Option (Long_Name => To_String_Type ("percent"));
      Parse_Failed : Boolean;
   begin
      --  Valid percentage
      Aclida.CLI.Arguments.Add_Value_From_String (Pct_Opt.all, To_String_Type ("50.0"));
      Assert (Pct_Args.Has_Value (Pct_Opt), "Parsing '50.0' should succeed");

      --  At boundaries
      Aclida.CLI.Arguments.Add_Value_From_String (Pct_Opt.all, To_String_Type ("0.0"));
      Aclida.CLI.Arguments.Add_Value_From_String (Pct_Opt.all, To_String_Type ("100.0"));

      --  Out of range
      Aclida.CLI.Arguments.Reset (Pct_Opt.all);
      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Pct_Opt.all, To_String_Type ("150.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '150.0' should fail (out of range)");

      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Pct_Opt.all, To_String_Type ("-10.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-10.0' should fail (out of range)");
   end Test_Percentage_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered
      pragma Unreferenced (T);
      Desc : constant String_Type := Pct_Args.Range_Description;
   begin
      Assert (Length (Desc) > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Temp_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Percentage_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Floats_Tests;
