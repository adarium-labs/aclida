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
   procedure Test_Parse_Valid_Temp (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Negative_Temp (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Temp_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Temp_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Temperature Float Type Tests");
   end Name;

   procedure Register_Tests (T : in out Temp_Test_Case) is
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

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name   => "temperature",
         Short_Name  => 't',
         Description => "Temperature in Celsius");
   begin
      Assert (not Temp_Args.Has_Value (Temp_Opt),
              "Option without default should have no value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 0,
              "Value count should be 0");
      Assert (Temp_Args.Get_Name (Temp_Opt) = "temperature",
              "Name should be 'temperature'");
      Assert (Temp_Args.Get_Short_Name (Temp_Opt) = 't',
              "Short name should be 't'");
      Assert (Temp_Args.Is_Option (Temp_Opt),
              "Should be identified as an option");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name   => "temperature",
         Short_Name  => 't',
         Description => "Temperature in Celsius",
         Default     => 20.0);
   begin
      Assert (Temp_Args.Has_Value (Temp_Opt),
              "Option with default should have a value");
      Assert (Temp_Args.Value_Count (Temp_Opt) = 1,
              "Value count should be 1");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 20.0) < 0.001,
              "Default value should be 20.0");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Temp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name => "temperature");
      Result : Temp_Args.Parse_Result;
   begin
      Temp_Args.Add_Value (Temp_Opt, "36.6", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Success (Result),
              "Parsing '36.6' should succeed");
      Assert (Temp_Args.Has_Value (Temp_Opt),
              "Should have a value after successful parse");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - 36.6) < 0.001,
              "Parsed value should be 36.6");
   end Test_Parse_Valid_Temp;

   procedure Test_Parse_Negative_Temp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name => "temperature");
      Result : Temp_Args.Parse_Result;
   begin
      Temp_Args.Add_Value (Temp_Opt, "-40.5", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Success (Result),
              "Parsing '-40.5' should succeed");
      Assert (abs (Temp_Args.Get_Value (Temp_Opt) - (-40.5)) < 0.001,
              "Parsed value should be -40.5");
   end Test_Parse_Negative_Temp;

   procedure Test_Parse_Invalid_Temp_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name => "temperature");
      Result : Temp_Args.Parse_Result;
   begin
      --  Below absolute zero
      Temp_Args.Add_Value (Temp_Opt, "-300.0", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Failure (Result),
              "Parsing '-300.0' should fail (below absolute zero)");
      Assert (not Temp_Args.Has_Value (Temp_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Temp_Out_Of_Range;

   procedure Test_Parse_Invalid_Temp_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name => "temperature");
      Result : Temp_Args.Parse_Result;
   begin
      Temp_Args.Add_Value (Temp_Opt, "hot", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Failure (Result),
              "Parsing 'hot' should fail (not a number)");
      Assert (not Temp_Args.Has_Value (Temp_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Temp_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Float_Holder := Temp_Args.Create_Option
        (Long_Name => "temperature");
      Result : Temp_Args.Parse_Result;
   begin
      Temp_Args.Add_Value (Temp_Opt, "20.0", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Success (Result), "Parse 20.0 should succeed");

      Temp_Args.Add_Value (Temp_Opt, "25.5", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Success (Result), "Parse 25.5 should succeed");

      Temp_Args.Add_Value (Temp_Opt, "30.0", Result);
      Assert (Temp_Args.Float_Parse_Results.Is_Success (Result), "Parse 30.0 should succeed");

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
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Float Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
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

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Prob_Opt : Prob_Args.Float_Holder := Prob_Args.Create_Option
        (Long_Name => "probability");
      Result : Prob_Args.Parse_Result;
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Prob_Args.Add_Value (Prob_Opt, "0.5", Result);
      Assert (Prob_Args.Float_Parse_Results.Is_Success (Result),
              "Probability 0.5 should pass non-zero validation");
      Assert (abs (Prob_Args.Get_Value (Prob_Opt) - 0.5) < 0.0001,
              "Value should be 0.5");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Prob_Opt : Prob_Args.Float_Holder := Prob_Args.Create_Option
        (Long_Name => "probability");
      Result : Prob_Args.Parse_Result;
   begin
      Prob_Args.Add_Validator (Prob_Opt, Validate_Non_Zero'Access);
      Prob_Args.Add_Value (Prob_Opt, "0.0", Result);
      Assert (Prob_Args.Float_Parse_Results.Is_Failure (Result),
              "Probability 0.0 should fail non-zero validation");
      Assert (not Prob_Args.Has_Value (Prob_Opt),
              "Should not store value when validation fails");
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

   function Name (T : Percentage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Percentage Float Type Tests");
   end Name;

   procedure Register_Tests (T : in out Percentage_Test_Case) is
   begin
      Register_Routine (T, Test_Percentage_Range'Access,
                        "Percentage range validation");
      Register_Routine (T, Test_Range_Description'Access,
                        "Range description for percentage");
   end Register_Tests;

   procedure Test_Percentage_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pct_Opt : Pct_Args.Float_Holder := Pct_Args.Create_Option
        (Long_Name => "percent");
      Result : Pct_Args.Parse_Result;
   begin
      --  Valid percentage
      Pct_Args.Add_Value (Pct_Opt, "50.0", Result);
      Assert (Pct_Args.Float_Parse_Results.Is_Success (Result),
              "Parsing '50.0' should succeed");

      --  At boundaries
      Pct_Args.Add_Value (Pct_Opt, "0.0", Result);
      Assert (Pct_Args.Float_Parse_Results.Is_Success (Result),
              "Parsing '0.0' should succeed");

      Pct_Args.Add_Value (Pct_Opt, "100.0", Result);
      Assert (Pct_Args.Float_Parse_Results.Is_Success (Result),
              "Parsing '100.0' should succeed");

      --  Out of range
      Pct_Args.Clear_Values (Pct_Opt);
      Pct_Args.Add_Value (Pct_Opt, "150.0", Result);
      Assert (Pct_Args.Float_Parse_Results.Is_Failure (Result),
              "Parsing '150.0' should fail (out of range)");

      Pct_Args.Add_Value (Pct_Opt, "-10.0", Result);
      Assert (Pct_Args.Float_Parse_Results.Is_Failure (Result),
              "Parsing '-10.0' should fail (out of range)");
   end Test_Percentage_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String := Pct_Args.Range_Description;
   begin
      Assert (Desc'Length > 0, "Range description should not be empty");
      --  Should contain "0" and "100" somewhere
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
