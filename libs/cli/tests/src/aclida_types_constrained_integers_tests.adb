-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Integers_Tests - Tests for Integer Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;

package body Aclida_Types_Constrained_Integers_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Range Types for Testing
   ---------------------------------------------------------------------------

   --  Port number: 0 to 65535
   type Port_Number is range 0 .. 65535;

   --  Percentage: 0 to 100
   type Percentage is range 0 .. 100;

   --  Signed range for testing negative values
   type Temperature is range -40 .. 85;

   --  Instantiate the generic for each test type
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Percent_Args is new Aclida.CLI.Types.Constrained.Integers (T => Percentage);
   package Temp_Args is new Aclida.CLI.Types.Constrained.Integers (T => Temperature);

   ---------------------------------------------------------------------------
   --  Test Case: Port Number Operations
   ---------------------------------------------------------------------------
   type Port_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Port_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Port_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Port (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Port_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Port_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Clear_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Port_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Port Number Type Tests");
   end Name;

   procedure Register_Tests (T : in out Port_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Option_No_Default'Access,
                        "Create option without default");
      Register_Routine (T, Test_Create_Option_With_Default'Access,
                        "Create option with default value");
      Register_Routine (T, Test_Parse_Valid_Port'Access,
                        "Parse valid port number");
      Register_Routine (T, Test_Parse_Invalid_Port_Out_Of_Range'Access,
                        "Parse out of range port number");
      Register_Routine (T, Test_Parse_Invalid_Port_Not_Number'Access,
                        "Parse non-numeric port value");
      Register_Routine (T, Test_Multiple_Values'Access,
                        "Store and retrieve multiple values");
      Register_Routine (T, Test_Clear_Values'Access,
                        "Clear stored values");
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name   => "port",
         Short_Name  => 'p',
         Description => "Server port number");
   begin
      Assert (not Port_Args.Has_Value (Port_Opt),
              "Option without default should have no value");
      Assert (Port_Args.Value_Count (Port_Opt) = 0,
              "Value count should be 0");
      Assert (Port_Args.Get_Name (Port_Opt) = "port",
              "Name should be 'port'");
      Assert (Port_Args.Get_Short_Name (Port_Opt) = 'p',
              "Short name should be 'p'");
      Assert (Port_Args.Is_Option (Port_Opt),
              "Should be identified as an option");
      Assert (not Port_Args.Is_Required (Port_Opt),
              "Options should be non-required by default");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name   => "port",
         Short_Name  => 'p',
         Description => "Server port number",
         Default     => 8080);
   begin
      Assert (Port_Args.Has_Value (Port_Opt),
              "Option with default should have a value");
      Assert (Port_Args.Value_Count (Port_Opt) = 1,
              "Value count should be 1");
      Assert (Port_Args.Get_Value (Port_Opt) = 8080,
              "Default value should be 8080");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Port (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Value (Port_Opt, "443", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result),
              "Parsing '443' should succeed");
      Assert (Port_Args.Has_Value (Port_Opt),
              "Should have a value after successful parse");
      Assert (Port_Args.Get_Value (Port_Opt) = 443,
              "Parsed value should be 443");
   end Test_Parse_Valid_Port;

   procedure Test_Parse_Invalid_Port_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Value (Port_Opt, "70000", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Parsing '70000' should fail (out of range)");
      Assert (not Port_Args.Has_Value (Port_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Port_Out_Of_Range;

   procedure Test_Parse_Invalid_Port_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Value (Port_Opt, "abc", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Parsing 'abc' should fail (not a number)");
      Assert (not Port_Args.Has_Value (Port_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Port_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Value (Port_Opt, "80", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result), "Parse 80 should succeed");

      Port_Args.Add_Value (Port_Opt, "443", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result), "Parse 443 should succeed");

      Port_Args.Add_Value (Port_Opt, "8080", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result), "Parse 8080 should succeed");

      Assert (Port_Args.Value_Count (Port_Opt) = 3,
              "Should have 3 values");
      Assert (Port_Args.Get_Value_At (Port_Opt, 1) = 80,
              "First value should be 80");
      Assert (Port_Args.Get_Value_At (Port_Opt, 2) = 443,
              "Second value should be 443");
      Assert (Port_Args.Get_Value_At (Port_Opt, 3) = 8080,
              "Third value should be 8080");
   end Test_Multiple_Values;

   procedure Test_Clear_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port",
         Default   => 8080);
   begin
      Assert (Port_Args.Has_Value (Port_Opt), "Should have default value");
      Port_Args.Clear_Values (Port_Opt);
      Assert (not Port_Args.Has_Value (Port_Opt),
              "Should have no values after clear");
      Assert (Port_Args.Value_Count (Port_Opt) = 0,
              "Value count should be 0 after clear");
   end Test_Clear_Values;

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
   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Validator (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Success'Access,
                        "Custom validator passes valid value");
      Register_Routine (T, Test_Custom_Validator_Failure'Access,
                        "Custom validator rejects invalid value");
      Register_Routine (T, Test_Multiple_Validators'Access,
                        "Multiple validators applied in order");
      Register_Routine (T, Test_Type_Validator'Access,
                        "Type-level validator");
   end Register_Tests;

   --  Custom validator: Port must be >= 1024 (non-privileged)
   function Validate_Non_Privileged (Value : Port_Number) return Validation_Result is
   begin
      if Value < 1024 then
         return Validation_Failure ("Port must be >= 1024 (non-privileged)");
      end if;
      return Validation_Success;
   end Validate_Non_Privileged;

   --  Custom validator: Port must not be 8080 (reserved for dev)
   function Validate_Not_Dev_Port (Value : Port_Number) return Validation_Result is
   begin
      if Value = 8080 then
         return Validation_Failure ("Port 8080 is reserved for development");
      end if;
      return Validation_Success;
   end Validate_Not_Dev_Port;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Port_Args.Add_Value (Port_Opt, "8443", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result),
              "Port 8443 should pass non-privileged validation");
      Assert (Port_Args.Get_Value (Port_Opt) = 8443,
              "Value should be 8443");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Port_Args.Add_Value (Port_Opt, "80", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Port 80 should fail non-privileged validation");
      Assert (not Port_Args.Has_Value (Port_Opt),
              "Should not store value when validation fails");
   end Test_Custom_Validator_Failure;

   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      --  Add both validators
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Port_Args.Add_Validator (Port_Opt, Validate_Not_Dev_Port'Access);

      --  Should fail first validator
      Port_Args.Add_Value (Port_Opt, "80", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Port 80 should fail first validator");

      --  Should pass first, fail second
      Port_Args.Add_Value (Port_Opt, "8080", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Port 8080 should fail second validator");

      --  Should pass both
      Port_Args.Add_Value (Port_Opt, "9000", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result),
              "Port 9000 should pass both validators");
   end Test_Multiple_Validators;

   procedure Test_Type_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Opt : Port_Args.Integer_Holder := Port_Args.Create_Option
        (Long_Name => "port");
      Result : Port_Args.Parse_Result;
   begin
      --  Set type-level validator
      Port_Args.Set_Type_Validator (Port_Opt, Validate_Non_Privileged'Access);

      --  Should fail type validator
      Port_Args.Add_Value (Port_Opt, "80", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Failure (Result),
              "Port 80 should fail type-level validator");

      --  Should pass type validator
      Port_Args.Add_Value (Port_Opt, "3000", Result);
      Assert (Port_Args.Integer_Parse_Results.Is_Success (Result),
              "Port 3000 should pass type-level validator");
   end Test_Type_Validator;

   ---------------------------------------------------------------------------
   --  Test Case: Signed Integer Types
   ---------------------------------------------------------------------------
   type Signed_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Signed_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Signed_Test_Case);

   procedure Test_Negative_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Signed_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Signed Integer Type Tests");
   end Name;

   procedure Register_Tests (T : in out Signed_Test_Case) is
   begin
      Register_Routine (T, Test_Negative_Values'Access,
                        "Parse and store negative values");
      Register_Routine (T, Test_Range_Description'Access,
                        "Range description for signed type");
   end Register_Tests;

   procedure Test_Negative_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Integer_Holder := Temp_Args.Create_Option
        (Long_Name   => "temperature",
         Short_Name  => 't',
         Description => "Temperature in Celsius");
      Result : Temp_Args.Parse_Result;
   begin
      --  Parse negative value
      Temp_Args.Add_Value (Temp_Opt, "-20", Result);
      Assert (Temp_Args.Integer_Parse_Results.Is_Success (Result),
              "Parsing '-20' should succeed");
      Assert (Temp_Args.Get_Value (Temp_Opt) = -20,
              "Value should be -20");

      --  Parse at lower bound
      Temp_Args.Add_Value (Temp_Opt, "-40", Result);
      Assert (Temp_Args.Integer_Parse_Results.Is_Success (Result),
              "Parsing '-40' (lower bound) should succeed");

      --  Parse below lower bound should fail
      Temp_Args.Add_Value (Temp_Opt, "-50", Result);
      Assert (Temp_Args.Integer_Parse_Results.Is_Failure (Result),
              "Parsing '-50' should fail (out of range)");
   end Test_Negative_Values;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String := Temp_Args.Range_Description;
   begin
      --  Should contain both bounds
      Assert (Desc'Length > 0, "Range description should not be empty");
      --  The exact format is "-40 .. 85"
      Assert (Desc = "-40 .. 85",
              "Temperature range should be '-40 .. 85', got '" & Desc & "'");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Test Case: Arguments (Positional)
   ---------------------------------------------------------------------------
   type Argument_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Test_Case);

   procedure Test_Create_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Required_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Argument_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Positional Argument Tests");
   end Name;

   procedure Register_Tests (T : in out Argument_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Argument'Access,
                        "Create positional argument");
      Register_Routine (T, Test_Required_Argument'Access,
                        "Required vs optional arguments");
   end Register_Tests;

   procedure Test_Create_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pct_Arg : Percent_Args.Integer_Holder := Percent_Args.Create_Argument
        (Name        => "quality",
         Description => "Quality percentage (0-100)");
   begin
      Assert (Percent_Args.Get_Name (Pct_Arg) = "quality",
              "Name should be 'quality'");
      Assert (not Percent_Args.Is_Option (Pct_Arg),
              "Should not be identified as an option");
      Assert (Percent_Args.Is_Required (Pct_Arg),
              "Arguments should be required by default");
   end Test_Create_Argument;

   procedure Test_Required_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Req_Arg : Percent_Args.Integer_Holder := Percent_Args.Create_Argument
        (Name     => "required_pct",
         Required => True);
      Opt_Arg : Percent_Args.Integer_Holder := Percent_Args.Create_Argument
        (Name     => "optional_pct",
         Required => False);
   begin
      Assert (Percent_Args.Is_Required (Req_Arg),
              "Required argument should be required");
      Assert (not Percent_Args.Is_Required (Opt_Arg),
              "Optional argument should not be required");
   end Test_Required_Argument;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Port_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Signed_Test_Case);
      Result.Add_Test (new Argument_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Integers_Tests;
