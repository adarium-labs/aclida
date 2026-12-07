-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Modular_Tests - Tests for Modular Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Arguments;
with Aclida.CLI.Value_Source;
with Aclida.Errors;
with String_Types;          use String_Types;

with Aclida_Value_Support;

package body Aclida_Types_Constrained_Modular_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Modular Types for Testing
   ---------------------------------------------------------------------------

   --  32-bit hash value
   type Hash_32 is mod 2**32;

   --  8-bit byte value
   type Byte is mod 256;

   --  Instantiate the generic for each test type
   package Hash_Args is new Aclida.CLI.Types.Constrained.Modular (T => Hash_32);
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   use type Aclida.CLI.Arguments.Category_Access;
   use type Aclida.CLI.Value_Source.Value_Source;

   --  Test category constant (Category_Access references long-lived storage).
   Digest_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Digest Options"), Description => Empty_String);

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result;

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result (To_String_Type ("100"), To_String_Type ("Example hash"));
   end Static_Completion_Provider;

   function Make_Hash_Vector (A, B : Hash_32) return Hash_Args.Value_Vector is
      Result : Hash_Args.Value_Vector;
   begin
      Hash_Args.Value_Vectors.Append (Result, A);
      Hash_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Hash_Vector;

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
   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Hash_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Hash Modular Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Hash_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Hash'Access, AUnit.Format ("Parse valid hash")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Large_Hash'Access, AUnit.Format ("Parse large hash value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Hash_Negative'Access, AUnit.Format ("Parse negative value (invalid)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Hash_Too_Large'Access, AUnit.Format ("Parse value exceeding modulus")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Hash_Not_Number'Access, AUnit.Format ("Parse non-numeric hash")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata_Parity'Access, AUnit.Format ("Create option with full metadata parity")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Default_Collection'Access, AUnit.Format ("Create argument with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create option with default collection")));
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option
          (Long_Name   => To_String_Type ("hash"),
           Short_Name  => 'h',
           Description => To_String_Type ("Hash value (32-bit)"));
   begin
      Assert (not Hash_Args.Has_Value (Hash_Opt), "Option without default should have no value");
      Assert (Hash_Args.Value_Count (Hash_Opt) = 0, "Value count should be 0");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Hash_Opt)) = "hash", "Name should be 'hash'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Hash_Opt) = 'h', "Short name should be 'h'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option
          (Long_Name   => To_String_Type ("hash"),
           Short_Name  => 'h',
           Description => To_String_Type ("Hash value"),
           Default     => 12345);
   begin
      Assert (Hash_Args.Has_Value (Hash_Opt), "Option with default should have a value");
      Assert (Hash_Args.Value_Count (Hash_Opt) = 1, "Value count should be 1");
      Assert (Hash_Args.Get_Value (Hash_Opt) = 12345, "Default value should be 12345");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Hash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: conversion of a valid literal through the constrained modular package is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      Aclida_Value_Support.Add_Accepted (Hash_Opt.all, To_String_Type ("1000000"));
      Assert (Hash_Args.Has_Value (Hash_Opt), "Should have a value after successful parse");
      Assert (Hash_Args.Get_Value (Hash_Opt) = 1000000, "Parsed value should be 1000000");
   end Test_Parse_Valid_Hash;

   procedure Test_Parse_Large_Hash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: conversion of a valid literal through the constrained modular package is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      --  Maximum value for 32-bit: 4294967295
      Aclida_Value_Support.Add_Accepted (Hash_Opt.all, To_String_Type ("4294967295"));
      Assert (Hash_Args.Get_Value (Hash_Opt) = 4294967295, "Parsed value should be 4294967295");
   end Test_Parse_Large_Hash;

   procedure Test_Parse_Invalid_Hash_Negative (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Hash_Opt.all'Access, To_String_Type ("-1"))
         = "value '-1' is not an integer in the range 0 .. 4294967295",
         "Parsing '-1' should fail (modular types are unsigned)");
   end Test_Parse_Invalid_Hash_Negative;

   procedure Test_Parse_Invalid_Hash_Too_Large (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      --  Exceeds 32-bit max: 4294967296
      Assert
        (Aclida_Value_Support.Rejection_Message (Hash_Opt.all'Access, To_String_Type ("4294967296"))
         = "value '4294967296' is not an integer in the range 0 .. 4294967295",
         "Parsing '4294967296' should fail (exceeds modulus)");
   end Test_Parse_Invalid_Hash_Too_Large;

   procedure Test_Parse_Invalid_Hash_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Hash_Opt.all'Access, To_String_Type ("abcd"))
         = "value 'abcd' is not an integer in the range 0 .. 4294967295",
         "Parsing 'abcd' should fail (not a decimal number)");
   end Test_Parse_Invalid_Hash_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained modular package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      Aclida_Value_Support.Add_Accepted (Hash_Opt.all, To_String_Type ("100"));
      Aclida_Value_Support.Add_Accepted (Hash_Opt.all, To_String_Type ("200"));
      Aclida_Value_Support.Add_Accepted (Hash_Opt.all, To_String_Type ("300"));

      Assert (Hash_Args.Value_Count (Hash_Opt) = 3, "Should have 3 values");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 1) = 100, "First value should be 100");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 2) = 200, "Second value should be 200");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 3) = 300, "Third value should be 300");
   end Test_Multiple_Values;

   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option metadata-parity surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option
          (Long_Name           => To_String_Type ("hash"),
           Short_Name          => 'h',
           Description         => To_String_Type ("Hash value (32-bit)"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("Use --checksum instead"),
           Group_ID            => To_String_Type ("digest"),
           Category            => Digest_Options_Cat'Access,
           Hidden              => True,
           Inheritable         => False,
           Value_Hint          => File_Path,
           Completion_Provider => Static_Completion_Provider'Access,
           Env_Name            => To_String_Type ("APP_HASH"),
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Allow_Empty_Env     => True,
           Default             => 12345);
   begin
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Description (Hash_Opt)) = "Hash value (32-bit)",
         "Description should match");
      Assert (Aclida.CLI.Arguments.Is_Deprecated (Hash_Opt), "Option should be deprecated");
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Deprecation_Message (Hash_Opt)) = "Use --checksum instead",
         "Deprecation message should match");
      Assert (Aclida.CLI.Arguments.Get_Group_ID (Hash_Opt) = To_String_Type ("digest"), "Group ID should match");
      Assert (Aclida.CLI.Arguments.Get_Category (Hash_Opt) = Digest_Options_Cat'Access, "Category should match");
      Assert (Aclida.CLI.Arguments.Is_Hidden (Hash_Opt), "Option should be hidden");
      Assert (Aclida.CLI.Arguments.Is_Inheritable (Hash_Opt) = False, "Option should not be inheritable");
      Assert (Aclida.CLI.Arguments.Get_Value_Hint (Hash_Opt) = File_Path, "Value hint should match");
      Assert
        (Aclida.CLI.Arguments.Get_Completion_Provider (Hash_Opt) = Static_Completion_Provider'Access,
         "Completion provider should match");
      Assert (Aclida.CLI.Arguments.Get_Env_Name (Hash_Opt) = To_String_Type ("APP_HASH"), "Env name should match");
      Assert (Aclida.CLI.Arguments.Is_Env_Explicit (Hash_Opt), "Env should be explicit");
      Assert (Aclida.CLI.Arguments.Is_Sensitive (Hash_Opt), "Sensitive flag should match");
      Assert (Aclida.CLI.Arguments.Has_Allow_Empty_Env (Hash_Opt), "Allow_Empty_Env should match");
   end Test_Create_Option_With_Metadata_Parity;

   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Hash_Args.Value_Vector := Make_Hash_Vector (100, 200);
      Hash_Arg : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Argument (Name => To_String_Type ("hashes"), Defaults => Defaults);
   begin
      Assert (Hash_Args.Has_Value (Hash_Arg), "Argument with defaults should have value");
      Assert (Hash_Args.Value_Count (Hash_Arg) = 2, "Argument should expose both default values");
      Assert (Hash_Args.Get_Value_At (Hash_Arg, 1) = 100, "First default should match");
      Assert (Hash_Args.Get_Value_At (Hash_Arg, 2) = 200, "Second default should match");
   end Test_Create_Argument_Default_Collection;

   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Hash_Args.Value_Vector := Make_Hash_Vector (100, 200);
      Hash_Opt : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option (Long_Name => To_String_Type ("hashes"), Defaults => Defaults);
   begin
      Assert (Hash_Args.Has_Value (Hash_Opt), "Option with defaults should have value");
      Assert (Hash_Args.Value_Count (Hash_Opt) = 2, "Option should expose both default values");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 1) = 100, "First default should match");
      Assert (Hash_Args.Get_Value_At (Hash_Opt, 2) = 200, "Second default should match");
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
      return AUnit.Format ("Custom Modular Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
   end Register_Tests;

   --  Custom validator: Byte must not be 0xFF (reserved)
   function Validate_Not_Reserved (Value : Byte) return Validation_Result is
   begin
      if Value = 255 then
         return Validation_Failure (To_String_Type ("Byte value 255 (0xFF) is reserved"));
      end if;
      return Validation_Success;
   end Validate_Not_Reserved;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Byte_Opt : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => To_String_Type ("byte"));
   begin
      Byte_Args.Add_Validator (Byte_Opt, Validate_Not_Reserved'Access);
      Aclida_Value_Support.Add_Accepted (Byte_Opt.all, To_String_Type ("100"));
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Byte_Opt)),
         "Byte 100 should pass reserved validation");
      Assert (Byte_Args.Get_Value (Byte_Opt) = 100, "Value should be 100");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Byte_Opt : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => To_String_Type ("byte"));
      Result   : Validation_Result;
   begin
      Byte_Args.Add_Validator (Byte_Opt, Validate_Not_Reserved'Access);
      Aclida_Value_Support.Add_Accepted (Byte_Opt.all, To_String_Type ("255"));
      Result := Aclida.CLI.Arguments.Validate (Byte_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Byte 255 should fail reserved validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Byte value 255 (0xFF) is reserved",
         "the validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");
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

   overriding
   function Name (T : Byte_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Byte Modular Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Byte_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Byte_Range'Access, AUnit.Format ("Byte range validation (0-255)")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_Description'Access, AUnit.Format ("Range description for byte")));
   end Register_Tests;

   procedure Test_Byte_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Byte_Opt : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => To_String_Type ("byte"));
   begin
      --  Valid byte values
      Aclida_Value_Support.Add_Accepted (Byte_Opt.all, To_String_Type ("0"));
      Assert (Byte_Args.Has_Value (Byte_Opt), "Parsing '0' should succeed");

      Aclida_Value_Support.Add_Accepted (Byte_Opt.all, To_String_Type ("255"));
      Aclida_Value_Support.Add_Accepted (Byte_Opt.all, To_String_Type ("128"));

      --  Out of range
      Aclida.CLI.Arguments.Reset (Byte_Opt.all);
      Assert
        (Aclida_Value_Support.Rejection_Message (Byte_Opt.all'Access, To_String_Type ("256"))
         = "value '256' is not an integer in the range 0 .. 255",
         "Parsing '256' should fail (exceeds byte range)");

      Assert
        (Aclida_Value_Support.Rejection_Message (Byte_Opt.all'Access, To_String_Type ("-1"))
         = "value '-1' is not an integer in the range 0 .. 255",
         "Parsing '-1' should fail (negative)");
   end Test_Byte_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered
      pragma Unreferenced (T);
      Desc : constant String_Type := Byte_Args.Range_Description;
   begin
      Assert (Length (Desc) > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   ---------------------------------------------------------------------------
   --  Test Case: Raw Values by Kind, Empty Received Octets and Reset
   ---------------------------------------------------------------------------
   type Raw_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case);

   procedure Test_Raw_Values_By_Kind (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Received_Octets_Use_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reset_Clears_Raw_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unset_Environment_Uses_Default_Or_Absence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Raw_Value_At_Received (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Raw_Value_At_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Modular Raw Values, Empty Octets and Reset");
   end Name;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Values_By_Kind'Access,
          AUnit.Format ("Raw values of an argument, an option and an environment variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Received_Octets_Use_Text'Access,
          AUnit.Format ("Raw value without received octets is the text or the rendered default")));
      AUnit.Test_Cases.Add_Routine
        (T,
          (Test_Empty_Raw_Is_Not_Absence'Access,
           AUnit.Format ("An empty received raw value is kept, not replaced by the default text")));
      AUnit.Test_Cases.Add_Routine
         (T, (Test_Reset_Clears_Raw_Values'Access, AUnit.Format ("Reset clears the raw values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Values_Of_Foreign_Handle_Is_Empty'Access,
          AUnit.Format ("Raw values of a handle of another kind are empty")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unset_Environment_Uses_Default_Or_Absence'Access,
          AUnit.Format ("An unset environment variable has its default, or no value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Raw_Value_At_Received'Access, AUnit.Format ("Get_Raw_Value_At gives the received octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Raw_Value_At_Default'Access, AUnit.Format ("Get_Raw_Value_At gives the rendered default")));
   end Register_Tests;

   --  The received octets are kept as the raw value of each kind: the command-line argument and option
    --  (llr_8_parse.58),
    --  and the environment
   --  variable (llr_17_env.35).
   procedure Test_Raw_Values_By_Kind (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58 llr_17_env.35
      pragma Unreferenced (T);
      Arg     : constant Byte_Args.Argument_Access := Byte_Args.Create_Argument (Name => To_String_Type ("byte"));
      Opt     : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => To_String_Type ("option"));
      Env     : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Environment_Variable (Name => To_String_Type ("BYTE"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("200"), "0200", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Byte_Args.Get_Value (Arg) = Byte'(200), "The argument must store 200");
      Assert (Byte_Args.Get_Raw_Value (Arg) = "0200", "The argument raw value must keep the received octets");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Opt.all, To_String_Type ("7"), "07", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Byte_Args.Get_Value (Opt) = Byte'(7), "The option must store 7");
      Assert (Byte_Args.Get_Raw_Value (Opt) = "07", "The option raw value must keep the received octets");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env.all, To_String_Type ("255"), "0255", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert (Byte_Args.Get_Value (Env) = Byte'(255), "The environment must store 255");
      Assert (Byte_Args.Get_Raw_Value (Env) = "0255", "The environment raw value must keep the received text");
   end Test_Raw_Values_By_Kind;

   --  Without received octets the raw value is the text of the value, or the rendered default (llr_8_parse.60).
   procedure Test_Empty_Received_Octets_Use_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Default_Option : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Option (Long_Name => To_String_Type ("share"), Default => Byte'(255));
   begin
      Assert
        (Byte_Args.Get_Raw_Value (Default_Option) = "255",
         "The raw value of a default must be its rendered text");
   end Test_Empty_Received_Octets_Use_Text;

   --  A reset removes the values and their raw octets (llr_8_parse.62).
   procedure Test_Reset_Clears_Raw_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.62
      pragma Unreferenced (T);
      Argument_Value    : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Argument (Name => To_String_Type ("byte"));
      Environment_Value : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Environment_Variable (Name => To_String_Type ("BYTE"));
      Outcome           : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Argument_Value.all, To_String_Type ("7"), "7", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Byte_Args.Value_Count (Argument_Value) = 1, "The argument must hold one value before the reset");
      Assert (Byte_Args.Get_Raw_Value (Argument_Value) = "7", "The argument must hold its raw value before the reset");
      Aclida.CLI.Arguments.Reset (Argument_Value.all);
      Assert (Byte_Args.Value_Count (Argument_Value) = 0, "A reset argument must hold no value");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Byte_Args.Get_Raw_Values (Argument_Value))) = 0,
         "A reset argument must hold no raw value");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Environment_Value.all, To_String_Type ("9"), "9", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert (Byte_Args.Value_Count (Environment_Value) = 1, "The environment must hold one value before the reset");
      Assert
        (Byte_Args.Get_Raw_Value (Environment_Value) = "9",
         "The environment must hold its raw value before the reset");
      Aclida.CLI.Arguments.Reset (Environment_Value.all);
      Assert (Byte_Args.Value_Count (Environment_Value) = 0, "A reset environment variable must hold no value");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Byte_Args.Get_Raw_Values (Environment_Value))) = 0,
         "A reset environment variable must hold no raw value");
   end Test_Reset_Clears_Raw_Values;

   --  A stored raw value that is empty is a received value: the default does not replace it (llr_8_parse.58).
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Option_Arg : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Option (Long_Name => To_String_Type ("share"), Default => Byte'(255));
      Outcome    : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Arg.all, To_String_Type ("7"), "", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Byte_Args.Get_Value (Option_Arg) = Byte'(7), "The option must store 7");
      Assert
        (Byte_Args.Get_Raw_Value (Option_Arg) = "",
         "An empty received raw value must not become the default text");
      declare
         Raw_Values : constant Aclida.CLI.Native_Vectors.Vector := Byte_Args.Get_Raw_Values (Option_Arg);
      begin
         Assert
           (Natural (Aclida.CLI.Native_Vectors.Length (Raw_Values)) = 1,
            "Get_Raw_Values must hold one raw value");
         Assert
           (Aclida.CLI.Native_Vectors.Element (Raw_Values, 1) = "",
            "Get_Raw_Values must hold an empty raw value");
      end;
   end Test_Empty_Raw_Is_Not_Absence;

   --  A handle of another kind has no raw values of this type: Get_Raw_Values is empty.
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Flag : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Arguments.To_Argument_Access
          (Aclida.CLI.Arguments.New_Flag (Long_Name => To_String_Type ("verbose")));
      Raws : constant Aclida.CLI.Native_Vectors.Vector := Byte_Args.Get_Raw_Values (Flag);
   begin
      Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 0, "A handle of another kind has no raw values");
   end Test_Raw_Values_Of_Foreign_Handle_Is_Empty;

   --  llr_17_env.4 clauses 1 and 2: an unset environment variable takes its declared default (Default source,
   --  set), else it is absent (Unset source, not set). The out-of-range refusal is the ingress check of the type.
   procedure Test_Unset_Environment_Uses_Default_Or_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.4
      pragma Unreferenced (T);
      Absent_Env  : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Environment_Variable (Name => To_String_Type ("BYTE"));
      Default_Env : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Environment_Variable (Name => To_String_Type ("BYTE"), Default => Byte'(16));
      Outcome     : Aclida.CLI.Types.Validation_Result;
   begin
      Assert (Byte_Args.Value_Count (Absent_Env) = 0, "An unset variable without default has no value");
      Assert (not Byte_Args.Has_Typed_Value (Absent_Env), "An unset variable without default is not typed");
      Assert (not Aclida.CLI.Arguments.Is_Set (Absent_Env), "An unset variable without default is not set");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Absent_Env) = Aclida.CLI.Value_Source.Unset,
         "An unset variable without default has the Unset source");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Default_Env) = Aclida.CLI.Value_Source.Default,
         "An unset variable with default has the Default source");
      Assert (Aclida.CLI.Arguments.Is_Set (Default_Env), "An unset variable with default is set");

      Assert (Byte_Args.Value_Count (Default_Env) = 1, "An unset variable with default holds the default");
      Assert (Byte_Args.Has_Typed_Value (Default_Env), "An unset variable with default is typed");
      Assert (Byte_Args.Get_Value (Default_Env) = Byte'(16), "The default must be 16");
      Assert (Byte_Args.Get_Value_At (Default_Env, 1) = Byte'(16), "The default collection must hold 16 at 1");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Absent_Env.all, To_String_Type ("300"), "300", Outcome);
      Assert (not Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "An out-of-range value must be refused");
      Assert (Byte_Args.Value_Count (Absent_Env) = 0, "A refused value must leave the variable without value");
   end Test_Unset_Environment_Uses_Default_Or_Absence;

   --  The received octets of a modular argument are its raw value at index 1 (llr_8_parse.58).
   procedure Test_Get_Raw_Value_At_Received (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Byte_Args.Argument_Access := Byte_Args.Create_Argument (Name => To_String_Type ("level"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("7"), "007", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Byte_Args.Get_Raw_Value_At (Arg, 1) = "007", "The raw value at 1 must keep the received octets");
   end Test_Get_Raw_Value_At_Received;

   --  An option without received value renders its default as raw value at index 1 (llr_8_parse.60).
   procedure Test_Get_Raw_Value_At_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Option_Arg : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Option (Long_Name => To_String_Type ("share"), Default => Byte'(255));
   begin
      Assert (Byte_Args.Get_Raw_Value_At (Option_Arg, 1) = "255", "The raw value at 1 of a default must be its text");
   end Test_Get_Raw_Value_At_Default;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Hash_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Byte_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Modular_Tests;
