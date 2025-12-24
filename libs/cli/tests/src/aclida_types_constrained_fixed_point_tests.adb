-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Fixed_Point_Tests - Tests for Fixed-Point Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Fixed_Point;

package body Aclida_Types_Constrained_Fixed_Point_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Fixed-Point Types for Testing
   ---------------------------------------------------------------------------

   --  Currency with 2 decimal places (ordinary fixed-point)
   type Currency is delta 0.01 range 0.00 .. 999_999.99;

   --  Duration in seconds with millisecond precision (ordinary fixed-point)
   type Duration_Seconds is delta 0.001 range 0.0 .. 86400.0;

   --  Instantiate the generic for each test type
   package Currency_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Currency);
   package Duration_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Duration_Seconds);

   ---------------------------------------------------------------------------
   --  Test Case: Currency Operations
   ---------------------------------------------------------------------------
   type Currency_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Currency_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Currency_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Currency (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Currency_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Currency_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Currency_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Currency Fixed-Point Type Tests");
   end Name;

   procedure Register_Tests (T : in out Currency_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Option_No_Default'Access,
                        "Create option without default");
      Register_Routine (T, Test_Create_Option_With_Default'Access,
                        "Create option with default value");
      Register_Routine (T, Test_Parse_Valid_Currency'Access,
                        "Parse valid currency");
      Register_Routine (T, Test_Parse_Invalid_Currency_Out_Of_Range'Access,
                        "Parse out of range currency");
      Register_Routine (T, Test_Parse_Invalid_Currency_Not_Number'Access,
                        "Parse non-numeric currency");
      Register_Routine (T, Test_Multiple_Values'Access,
                        "Store and retrieve multiple values");
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name   => "amount",
         Short_Name  => 'a',
         Description => "Transaction amount");
   begin
      Assert (not Currency_Args.Has_Value (Amount_Opt),
              "Option without default should have no value");
      Assert (Currency_Args.Value_Count (Amount_Opt) = 0,
              "Value count should be 0");
      Assert (Currency_Args.Get_Name (Amount_Opt) = "amount",
              "Name should be 'amount'");
      Assert (Currency_Args.Get_Short_Name (Amount_Opt) = 'a',
              "Short name should be 'a'");
      Assert (Currency_Args.Is_Option (Amount_Opt),
              "Should be identified as an option");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name   => "amount",
         Short_Name  => 'a',
         Description => "Transaction amount",
         Default     => 100.00);
   begin
      Assert (Currency_Args.Has_Value (Amount_Opt),
              "Option with default should have a value");
      Assert (Currency_Args.Value_Count (Amount_Opt) = 1,
              "Value count should be 1");
      Assert (Currency_Args.Get_Value (Amount_Opt) = 100.00,
              "Default value should be 100.00");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Currency (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      Currency_Args.Add_Value (Amount_Opt, "99.99", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Success (Result),
              "Parsing '99.99' should succeed");
      Assert (Currency_Args.Has_Value (Amount_Opt),
              "Should have a value after successful parse");
      Assert (abs (Long_Float (Currency_Args.Get_Value (Amount_Opt)) - 99.99) < 0.02,
              "Parsed value should be approximately 99.99");
   end Test_Parse_Valid_Currency;

   procedure Test_Parse_Invalid_Currency_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      --  Exceeds maximum
      Currency_Args.Add_Value (Amount_Opt, "2000000.00", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Parsing '2000000.00' should fail (out of range)");
      Assert (not Currency_Args.Has_Value (Amount_Opt),
              "Should not have a value after failed parse");

      --  Negative (below minimum)
      Currency_Args.Add_Value (Amount_Opt, "-50.00", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Parsing '-50.00' should fail (negative)");
   end Test_Parse_Invalid_Currency_Out_Of_Range;

   procedure Test_Parse_Invalid_Currency_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      Currency_Args.Add_Value (Amount_Opt, "abc", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Parsing 'abc' should fail (not a number)");
      Assert (not Currency_Args.Has_Value (Amount_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Currency_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      Currency_Args.Add_Value (Amount_Opt, "10.50", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Success (Result), "Parse 10.50 should succeed");

      Currency_Args.Add_Value (Amount_Opt, "25.00", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Success (Result), "Parse 25.00 should succeed");

      Currency_Args.Add_Value (Amount_Opt, "99.99", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Success (Result), "Parse 99.99 should succeed");

      Assert (Currency_Args.Value_Count (Amount_Opt) = 3,
              "Should have 3 values");
      Assert (abs (Long_Float (Currency_Args.Get_Value_At (Amount_Opt, 1)) - 10.50) < 0.02,
              "First value should be approximately 10.50");
      Assert (Currency_Args.Get_Value_At (Amount_Opt, 2) = 25.00,
              "Second value should be 25.00");
      Assert (abs (Long_Float (Currency_Args.Get_Value_At (Amount_Opt, 3)) - 99.99) < 0.02,
              "Third value should be approximately 99.99");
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
      return AUnit.Format ("Custom Fixed-Point Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Success'Access,
                        "Custom validator passes valid value");
      Register_Routine (T, Test_Custom_Validator_Failure'Access,
                        "Custom validator rejects invalid value");
   end Register_Tests;

   --  Custom validator: Currency must be >= 1.00 (minimum transaction)
   function Validate_Min_Transaction (Value : Currency) return Validation_Result is
   begin
      if Value < 1.00 then
         return Validation_Failure ("Minimum transaction amount is 1.00");
      end if;
      return Validation_Success;
   end Validate_Min_Transaction;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      Currency_Args.Add_Validator (Amount_Opt, Validate_Min_Transaction'Access);
      Currency_Args.Add_Value (Amount_Opt, "5.00", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Success (Result),
              "Amount 5.00 should pass min transaction validation");
      Assert (Currency_Args.Get_Value (Amount_Opt) = 5.00,
              "Value should be 5.00");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Amount_Opt : Currency_Args.Fixed_Holder := Currency_Args.Create_Option
        (Long_Name => "amount");
      Result : Currency_Args.Parse_Result;
   begin
      Currency_Args.Add_Validator (Amount_Opt, Validate_Min_Transaction'Access);
      Currency_Args.Add_Value (Amount_Opt, "0.50", Result);
      Assert (Currency_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Amount 0.50 should fail min transaction validation");
      Assert (not Currency_Args.Has_Value (Amount_Opt),
              "Should not store value when validation fails");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Duration Type
   ---------------------------------------------------------------------------
   type Duration_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Duration_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Duration_Test_Case);

   procedure Test_Duration_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Duration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Duration Fixed-Point Type Tests");
   end Name;

   procedure Register_Tests (T : in out Duration_Test_Case) is
   begin
      Register_Routine (T, Test_Duration_Range'Access,
                        "Duration range validation");
      Register_Routine (T, Test_Range_Description'Access,
                        "Range description for duration");
   end Register_Tests;

   procedure Test_Duration_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dur_Opt : Duration_Args.Fixed_Holder := Duration_Args.Create_Option
        (Long_Name => "duration");
      Result : Duration_Args.Parse_Result;
   begin
      --  Valid duration
      Duration_Args.Add_Value (Dur_Opt, "3600.5", Result);
      Assert (Duration_Args.Fixed_Parse_Results.Is_Success (Result),
              "Parsing '3600.5' should succeed (1 hour in seconds)");

      --  At boundaries
      Duration_Args.Add_Value (Dur_Opt, "0.0", Result);
      Assert (Duration_Args.Fixed_Parse_Results.Is_Success (Result),
              "Parsing '0.0' should succeed");

      Duration_Args.Add_Value (Dur_Opt, "86400.0", Result);
      Assert (Duration_Args.Fixed_Parse_Results.Is_Success (Result),
              "Parsing '86400.0' should succeed (24 hours)");

      --  Out of range
      Duration_Args.Clear_Values (Dur_Opt);
      Duration_Args.Add_Value (Dur_Opt, "100000.0", Result);
      Assert (Duration_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Parsing '100000.0' should fail (exceeds 24 hours)");

      Duration_Args.Add_Value (Dur_Opt, "-1.0", Result);
      Assert (Duration_Args.Fixed_Parse_Results.Is_Failure (Result),
              "Parsing '-1.0' should fail (negative)");
   end Test_Duration_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String := Duration_Args.Range_Description;
   begin
      Assert (Desc'Length > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Currency_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Duration_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Fixed_Point_Tests;
