-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Enumerations_Tests - Tests for Enumeration Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;

package body Aclida_Types_Constrained_Enumerations_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Enumeration Types for Testing
   ---------------------------------------------------------------------------

   --  Log level enumeration
   type Log_Level is (Debug, Info, Warning, Error, Critical);

   --  Output format enumeration
   type Output_Format is (JSON, XML, CSV, Plain_Text);

   --  Compression type enumeration
   type Compression is (None, Gzip, Bzip2, Lzma);

   --  Instantiate the generic for each test type
   package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);
   package Comp_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Compression);

   ---------------------------------------------------------------------------
   --  Test Case: Log Level Operations
   ---------------------------------------------------------------------------
   type Log_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Log_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Log_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Log_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Log Level Enumeration Type Tests");
   end Name;

   procedure Register_Tests (T : in out Log_Test_Case) is
   begin
      Register_Routine (T, Test_Create_Option_No_Default'Access,
                        "Create option without default");
      Register_Routine (T, Test_Create_Option_With_Default'Access,
                        "Create option with default value");
      Register_Routine (T, Test_Parse_Valid_Enum'Access,
                        "Parse valid enumeration");
      Register_Routine (T, Test_Parse_Case_Insensitive'Access,
                        "Parse case-insensitive enumeration");
      Register_Routine (T, Test_Parse_Invalid_Enum'Access,
                        "Parse invalid enumeration");
      Register_Routine (T, Test_Multiple_Values'Access,
                        "Store and retrieve multiple values");
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name   => "log-level",
         Short_Name  => 'l',
         Description => "Logging verbosity");
   begin
      Assert (not Log_Args.Has_Value (Log_Opt),
              "Option without default should have no value");
      Assert (Log_Args.Value_Count (Log_Opt) = 0,
              "Value count should be 0");
      Assert (Log_Args.Get_Name (Log_Opt) = "log-level",
              "Name should be 'log-level'");
      Assert (Log_Args.Get_Short_Name (Log_Opt) = 'l',
              "Short name should be 'l'");
      Assert (Log_Args.Is_Option (Log_Opt),
              "Should be identified as an option");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name   => "log-level",
         Short_Name  => 'l',
         Description => "Logging verbosity",
         Default     => Info);
   begin
      Assert (Log_Args.Has_Value (Log_Opt),
              "Option with default should have a value");
      Assert (Log_Args.Value_Count (Log_Opt) = 1,
              "Value count should be 1");
      Assert (Log_Args.Get_Value (Log_Opt) = Info,
              "Default value should be Info");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      Log_Args.Add_Value (Log_Opt, "Warning", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'Warning' should succeed");
      Assert (Log_Args.Has_Value (Log_Opt),
              "Should have a value after successful parse");
      Assert (Log_Args.Get_Value (Log_Opt) = Warning,
              "Parsed value should be Warning");
   end Test_Parse_Valid_Enum;

   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      --  Test lowercase
      Log_Args.Add_Value (Log_Opt, "debug", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'debug' (lowercase) should succeed");
      Assert (Log_Args.Get_Value (Log_Opt) = Debug,
              "Parsed value should be Debug");

      --  Test uppercase
      Log_Args.Add_Value (Log_Opt, "ERROR", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'ERROR' (uppercase) should succeed");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Error,
              "Parsed value should be Error");

      --  Test mixed case
      Log_Args.Add_Value (Log_Opt, "CrItIcAl", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'CrItIcAl' (mixed case) should succeed");
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Critical,
              "Parsed value should be Critical");
   end Test_Parse_Case_Insensitive;

   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      Log_Args.Add_Value (Log_Opt, "verbose", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Failure (Result),
              "Parsing 'verbose' should fail (not a valid enum)");
      Assert (not Log_Args.Has_Value (Log_Opt),
              "Should not have a value after failed parse");
   end Test_Parse_Invalid_Enum;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      Log_Args.Add_Value (Log_Opt, "debug", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result), "Parse debug should succeed");

      Log_Args.Add_Value (Log_Opt, "info", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result), "Parse info should succeed");

      Log_Args.Add_Value (Log_Opt, "error", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result), "Parse error should succeed");

      Assert (Log_Args.Value_Count (Log_Opt) = 3,
              "Should have 3 values");
      Assert (Log_Args.Get_Value_At (Log_Opt, 1) = Debug,
              "First value should be Debug");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Info,
              "Second value should be Info");
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Error,
              "Third value should be Error");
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
      return AUnit.Format ("Custom Enumeration Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Success'Access,
                        "Custom validator passes valid value");
      Register_Routine (T, Test_Custom_Validator_Failure'Access,
                        "Custom validator rejects invalid value");
   end Register_Tests;

   --  Custom validator: Only allow production-safe log levels (no Debug)
   function Validate_Production_Safe (Value : Log_Level) return Validation_Result is
   begin
      if Value = Debug then
         return Validation_Failure ("Debug level not allowed in production");
      end if;
      return Validation_Success;
   end Validate_Production_Safe;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Log_Args.Add_Value (Log_Opt, "info", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Success (Result),
              "Info level should pass production-safe validation");
      Assert (Log_Args.Get_Value (Log_Opt) = Info,
              "Value should be Info");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Enum_Holder := Log_Args.Create_Option
        (Long_Name => "log-level");
      Result : Log_Args.Parse_Result;
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Log_Args.Add_Value (Log_Opt, "debug", Result);
      Assert (Log_Args.Enum_Parse_Results.Is_Failure (Result),
              "Debug level should fail production-safe validation");
      Assert (not Log_Args.Has_Value (Log_Opt),
              "Should not store value when validation fails");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Output Format Type
   ---------------------------------------------------------------------------
   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case);

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Output Format Enumeration Type Tests");
   end Name;

   procedure Register_Tests (T : in out Format_Test_Case) is
   begin
      Register_Routine (T, Test_Valid_Values_Description'Access,
                        "Valid values description");
      Register_Routine (T, Test_Underscore_Enum'Access,
                        "Parse enum with underscore");
   end Register_Tests;

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String := Format_Args.Valid_Values_Description;
   begin
      Assert (Desc'Length > 0, "Valid values description should not be empty");
      --  Should contain "json", "xml", "csv", "plain_text"
   end Test_Valid_Values_Description;

   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Format_Opt : Format_Args.Enum_Holder := Format_Args.Create_Option
        (Long_Name => "format");
      Result : Format_Args.Parse_Result;
   begin
      --  Test parsing enum with underscore
      Format_Args.Add_Value (Format_Opt, "plain_text", Result);
      Assert (Format_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'plain_text' should succeed");
      Assert (Format_Args.Get_Value (Format_Opt) = Plain_Text,
              "Parsed value should be Plain_Text");

      --  Test uppercase with underscore
      Format_Args.Add_Value (Format_Opt, "PLAIN_TEXT", Result);
      Assert (Format_Args.Enum_Parse_Results.Is_Success (Result),
              "Parsing 'PLAIN_TEXT' should succeed");
   end Test_Underscore_Enum;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Log_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Format_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Enumerations_Tests;
