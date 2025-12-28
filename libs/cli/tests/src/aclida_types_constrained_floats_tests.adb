-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Floats_Tests - Tests for Float Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Arguments;
with Aclida.String_Types; use Aclida.String_Types;

package body Aclida_Types_Constrained_Floats_Tests is

   use AUnit.Test_Cases.Registration;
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
   procedure Test_Parse_Valid_Temp (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Negative_Temp (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Not_Number (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Temp_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Temperature Float Type Tests");
   end Name;

   procedure Register_Tests (T : in Out Temp_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Option_No_Default'Access,
                        "Create option without default");
      Register_Routine (T, Test_Create_Option_With_Default'Access,
                        "Create option with default value");
      Register_Routine (T, Test_Parse_Valid_Temp'Access,
                        "Parse valid temperature");
      Register_Routine (T, Test_Parse_Negative_Temp'Access,
                        "Parse negative temperature");
      Register_Routine (T, Test_Parse_Invalid_Temp_Out_Of_Range'Access,
                        "Parse out of range temperature");
      Register_Routine (T, Test_Parse_Invalid_Temp_Not_Number'Access,
                        "Parse non-numeric temperature");
      Register_Routine (T, Test_Multiple_Values'Access,
                        "Store and retrieve multiple values");
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name   => To_String_Type ("temperature"),
         Short_Name  => 't',
         Description => To_String_Type ("Temperature in Celsius"));
   begin
      Assert (not Temp_Args.Has_Value (Temp_Opt),
              "Option without default should have no value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 0,
              "Value count should be 0");
      Assert (Aclida.CLI.Arguments.Get_Name (Temp_Opt) = To_String_Type ("temperature"),
              "Name should be 'temperature'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Temp_Opt) = 't',
              "Short name should be 't'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name   => To_String_Type ("temperature"),
         Short_Name  => 't',
         Description => To_String_Type ("Temperature in Celsius"),
         Default     => 20.0);
   begin
      Assert (Temp_Args.Has_Value (Temp_Opt),
              "Option with default should have a value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 1,
              "Value count should be 1");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 20.0) < 0.001,
              "Default value should be 20.0");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Temp (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("36.6"));
      Assert (Temp_Args.Has_Value (Temp_Opt),
              "Should have a value after successful parse");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 36.6) < 0.001,
              "Parsed value should be 36.6");
   end Test_Parse_Valid_Temp;

   procedure Test_Parse_Negative_Temp (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("-40.5"));
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - (-40.5)) < 0.001,
              "Parsed value should be -40.5");
   end Test_Parse_Negative_Temp;

   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name => To_String_Type ("temperature"));
      Parse_Failed : Boolean := False;
   begin
      --  Below absolute zero
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("-300.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed,
              "Parsing '-300.0' should fail (below absolute zero)");
   end Test_Parse_Invalid_Temp_Out_Of_Range;

   procedure Test_Parse_Invalid_Temp_Not_Number (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name => To_String_Type ("temperature"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("hot"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed,
              "Parsing 'hot' should fail (not a number)");
   end Test_Parse_Invalid_Temp_Not_Number;

   procedure Test_Multiple_Values (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name => To_String_Type ("temperature"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("20.0"));
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("25.5"));
      Aclida.CLI.Arguments.Add_Value_From_String (Temp_Opt.all, To_String_Type ("30.0"));

      Assert (Temp_Args.Value_Count (Temp_Opt) = 3,
              "Should have 3 values");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 1) - 20.0) < 0.001,
              "First value should be 20.0");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 2) - 25.5) < 0.001,
              "Second value should be 25.5");
      Assert (abs (Temp_Args.Get_Value_At (Temp_Opt, 3) - 30.0) < 0.001,
              "Third value should be 30.0");
   end Test_Multiple_Values;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validators
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Float Validator Tests");
   end Name;

   procedure Register_Tests (T : in Out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Success'Access,
                        "Custom validator passes valid value");
      Register_Routine (T, Test_Custom_Validator_Failure'Access,
                        "Custom validator rejects invalid value");
   end Register_Tests;

   --  Custom validator: Probability must be > 0.0 (exclude exact zero)
   function Validate_Non_Zero (Value : Probability) return Validation_Result is
   begin
      if Value = 0.0 then
         return Validation_Failure ("Probability must be greater than 0");
      end if;
      return Validation_Success;
   end Validate_Non_Zero;

   procedure Test_Custom_Validator_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Prob_Opt : Prob_Args.Argument_Access := Prob_Args.Create_Option
        (Long_Name => To_String_Type ("probability"));
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Prob_Opt.all, To_String_Type ("0.5"));
      Aclida.CLI.Arguments.Validate (Prob_Opt);
      Assert (abs (Prob_Args.Get_Value (Prob_Opt) - 0.5) < 0.0001,
              "Value should be 0.5");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Prob_Opt : Prob_Args.Argument_Access := Prob_Args.Create_Option
        (Long_Name => To_String_Type ("probability"));
      Validation_Failed : Boolean := False;
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Prob_Opt.all, To_String_Type ("0.0"));
      begin
         Aclida.CLI.Arguments.Validate (Prob_Opt);
      exception
         when Constraint_Error =>
            Validation_Failed := True;
      end;
      Assert (Validation_Failed,
              "Probability 0.0 should fail non-zero validation");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Percentage Type
   ---------------------------------------------------------------------------
   type Percentage_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Percentage_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Percentage_Test_Case);

   procedure Test_Percentage_Range (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Percentage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Percentage Float Type Tests");
   end Name;

   procedure Register_Tests (T : in Out Percentage_Test_Case) is
   begin
      Register_Routine (T, Test_Percentage_Range'Access,
                        "Percentage range validation");
      Register_Routine (T, Test_Range_Description'Access,
                        "Range description for percentage");
   end Register_Tests;

   procedure Test_Percentage_Range (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pct_Opt : Pct_Args.Argument_Access := Pct_Args.Create_Option
        (Long_Name => To_String_Type ("percent"));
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

   procedure Test_Range_Description (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String_Type := Pct_Args.Range_Description;
   begin
      Assert (Length (Desc) > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Temp_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Percentage_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Floats_Tests;
