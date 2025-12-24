-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Modular_Tests - Tests for Modular Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Modular;

package body Aclida_Types_Constrained_Modular_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Modular Types for Testing
   ---------------------------------------------------------------------------

   --  32-bit hash value
   type Hash_32 is mod 2**32;

   --  8-bit byte value
   type Byte is mod 256;

   --  16-bit port number (alternative to range type)
   type Port_Mod is mod 65536;

   --  Instantiate the generic for each test type
   package Hash_Args is new Aclida.CLI.Types.Constrained.Modular (T => Hash_32);
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);
   package Port_Args is new Aclida.CLI.Types.Constrained.Modular (T => Port_Mod);

   ---------------------------------------------------------------------------
   --  Test Case: Hash Operations
   ---------------------------------------------------------------------------
   type Hash_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Hash_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Hash_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Hash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Large_Hash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Hash_Negative (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Hash_Too_Large (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Hash_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Hash_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Hash Modular Type Tests");
   end Name;

   procedure Register_Tests (T : in out Hash_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Option_No_Default'Access,
                        "Create option without default");
      Register_Routine (T, Test_Create_Option_With_Default'Access,
                        "Create option with default value");
      Register_Routine (T, Test_Parse_Valid_Hash'Access,
                        "Parse valid hash");
      Register_Routine (T, Test_Parse_Large_Hash'Access,
                        "Parse large hash value");
      Register_Routine (T, Test_Parse_Invalid_Hash_Negative'Access,
                        "Parse negative value (invalid)");
      Register_Routine (T, Test_Parse_Invalid_Hash_Too_Large'Access,
                        "Parse value exceeding modulus");
      Register_Routine (T, Test_Parse_Invalid_Hash_Not_Number'Access,
                        "Parse non-numeric hash");
      Register_Routine (T, Test_Multiple_Values'Access,
                        "Store and retrieve multiple values");
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name   => "hash",
         Short_Name  => 'h',
         Description => "Hash value (32-bit)");
   begin
      Assert (not Hash_Args.Has_Value (Hash_Opt),
              "Option without default should have no value");
      Assert (Hash_Args.Value_Count (Hash_Opt) = 0,
              "Value count should be 0");
      Assert (Hash_Args.Get_Name (Hash_Opt) = "hash",
              "Name should be 'hash'");
      Assert (Hash_Args.Get_Short_Name (Hash_Opt) = 'h',
              "Short name should be 'h'");
      Assert (Hash_Args.Is_Option (Hash_Opt),
              "Should be identified as an option");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name   => "hash",
         Short_Name  => 'h',
         Description => "Hash value",
         Default     => 12345);
   begin
      Assert (Hash_Args.Has_Value (Hash_Opt),
              "Option with default should have a value");
      Assert (Hash_Args.Value_Count (Hash_Opt) = 1,
              "Value count should be 1");
      Assert (Hash_Args.Get_Value (Hash_Opt) = 12345,
              "Default value should be 12345");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Hash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      Hash_Args.Add_Value (Hash_Opt, "1000000", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Success (Result),
              "Parsing '1000000' should succeed");
      Assert (Hash_Args.Has_Value (Hash_Opt),
              "Should have a value after successful parse");
      Assert (Hash_Args.Get_Value (Hash_Opt) = 1000000,
              "Parsed value should be 1000000");
   end Test_Parse_Valid_Hash;

   procedure Test_Parse_Large_Hash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      --  Maximum value for 32-bit: 4294967295
      Hash_Args.Add_Value (Hash_Opt, "4294967295", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Success (Result),
              "Parsing '4294967295' (max 32-bit) should succeed");
      Assert (Hash_Args.Get_Value (Hash_Opt) = 4294967295,
              "Parsed value should be 4294967295");
   end Test_Parse_Large_Hash;

   procedure Test_Parse_Invalid_Hash_Negative (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      Hash_Args.Add_Value (Hash_Opt, "-1", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Failure (Result),
              "Parsing '-1' should fail (modular types are unsigned)");
      Assert (not Hash_Args.Has_Value (Hash_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Hash_Negative;

   procedure Test_Parse_Invalid_Hash_Too_Large (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      --  Exceeds 32-bit max: 4294967296
      Hash_Args.Add_Value (Hash_Opt, "4294967296", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Failure (Result),
              "Parsing '4294967296' should fail (exceeds modulus)");
      Assert (not Hash_Args.Has_Value (Hash_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Hash_Too_Large;

   procedure Test_Parse_Invalid_Hash_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      Hash_Args.Add_Value (Hash_Opt, "abcd", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Failure (Result),
              "Parsing 'abcd' should fail (not a decimal number)");
      Assert (not Hash_Args.Has_Value (Hash_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Hash_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Hash_Opt : Hash_Args.Modular_Holder := Hash_Args.Create_Option
        (Long_Name => "hash");
      Result : Hash_Args.Parse_Result;
   begin
      Hash_Args.Add_Value (Hash_Opt, "100", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Success (Result), "Parse 100 should succeed");

      Hash_Args.Add_Value (Hash_Opt, "200", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Success (Result), "Parse 200 should succeed");

      Hash_Args.Add_Value (Hash_Opt, "300", Result);
      Assert (Hash_Args.Modular_Parse_Results.Is_Success (Result), "Parse 300 should succeed");

      Assert (Hash_Args.Value_Count (Hash_Opt) = 3,
              "Should have 3 values");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 1) = 100,
              "First value should be 100");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 2) = 200,
              "Second value should be 200");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 3) = 300,
              "Third value should be 300");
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
      return AUnit.Format ("Custom Modular Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Success'Access,
                        "Custom validator passes valid value");
      Register_Routine (T, Test_Custom_Validator_Failure'Access,
                        "Custom validator rejects invalid value");
   end Register_Tests;

   --  Custom validator: Byte must not be 0xFF (reserved)
   function Validate_Not_Reserved (Value : Byte) return Validation_Result is
   begin
      if Value = 255 then
         return Validation_Failure ("Byte value 255 (0xFF) is reserved");
      end if;
      return Validation_Success;
   end Validate_Not_Reserved;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Byte_Opt : Byte_Args.Modular_Holder := Byte_Args.Create_Option
        (Long_Name => "byte");
      Result : Byte_Args.Parse_Result;
   begin
      Byte_Args.Add_Validator (Byte_Opt, Validate_Not_Reserved'Access);
      Byte_Args.Add_Value (Byte_Opt, "100", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Success (Result),
              "Byte 100 should pass reserved validation");
      Assert (Byte_Args.Get_Value (Byte_Opt) = 100,
              "Value should be 100");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Byte_Opt : Byte_Args.Modular_Holder := Byte_Args.Create_Option
        (Long_Name => "byte");
      Result : Byte_Args.Parse_Result;
   begin
      Byte_Args.Add_Validator (Byte_Opt, Validate_Not_Reserved'Access);
      Byte_Args.Add_Value (Byte_Opt, "255", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Failure (Result),
              "Byte 255 should fail reserved validation");
      Assert (not Byte_Args.Has_Value (Byte_Opt),
              "Should not store value when validation fails");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Byte Type
   ---------------------------------------------------------------------------
   type Byte_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Byte_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Byte_Test_Case);

   procedure Test_Byte_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Byte_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Byte Modular Type Tests");
   end Name;

   procedure Register_Tests (T : in out Byte_Test_Case) is
   begin
      Register_Routine (T, Test_Byte_Range'Access,
                        "Byte range validation (0-255)");
      Register_Routine (T, Test_Range_Description'Access,
                        "Range description for byte");
   end Register_Tests;

   procedure Test_Byte_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Byte_Opt : Byte_Args.Modular_Holder := Byte_Args.Create_Option
        (Long_Name => "byte");
      Result : Byte_Args.Parse_Result;
   begin
      --  Valid byte values
      Byte_Args.Add_Value (Byte_Opt, "0", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Success (Result),
              "Parsing '0' should succeed");

      Byte_Args.Add_Value (Byte_Opt, "255", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Success (Result),
              "Parsing '255' should succeed");

      Byte_Args.Add_Value (Byte_Opt, "128", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Success (Result),
              "Parsing '128' should succeed");

      --  Out of range
      Byte_Args.Clear_Values (Byte_Opt);
      Byte_Args.Add_Value (Byte_Opt, "256", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Failure (Result),
              "Parsing '256' should fail (exceeds byte range)");

      Byte_Args.Add_Value (Byte_Opt, "-1", Result);
      Assert (Byte_Args.Modular_Parse_Results.Is_Failure (Result),
              "Parsing '-1' should fail (negative)");
   end Test_Byte_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String := Byte_Args.Range_Description;
   begin
      Assert (Desc'Length > 0, "Range description should not be empty");
      --  Should contain "0" and "255"
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Hash_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Byte_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Modular_Tests;
