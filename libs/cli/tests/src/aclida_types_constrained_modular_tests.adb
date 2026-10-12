-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Modular_Tests - Tests for Modular Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Arguments;
with Aclida.Errors;
with String_Types;          use String_Types;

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
      Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("1000000"));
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
      Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("4294967295"));
      Assert (Hash_Args.Get_Value (Hash_Opt) = 4294967295, "Parsed value should be 4294967295");
   end Test_Parse_Large_Hash;

   procedure Test_Parse_Invalid_Hash_Negative (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Hash_Opt     : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("-1"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-1' should fail (modular types are unsigned)");
   end Test_Parse_Invalid_Hash_Negative;

   procedure Test_Parse_Invalid_Hash_Too_Large (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Hash_Opt     : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
      Parse_Failed : Boolean := False;
   begin
      --  Exceeds 32-bit max: 4294967296
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("4294967296"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '4294967296' should fail (exceeds modulus)");
   end Test_Parse_Invalid_Hash_Too_Large;

   procedure Test_Parse_Invalid_Hash_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt     : constant Hash_Args.Argument_Access :=
        Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("abcd"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing 'abcd' should fail (not a decimal number)");
   end Test_Parse_Invalid_Hash_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained modular package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Hash_Opt : constant Hash_Args.Argument_Access := Hash_Args.Create_Option (Long_Name => To_String_Type ("hash"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("100"));
      Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("200"));
      Aclida.CLI.Arguments.Add_Value_From_String (Hash_Opt.all, To_String_Type ("300"));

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
      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("100"));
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
      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("255"));
      Result := Aclida.CLI.Arguments.Validate (Byte_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Byte 255 should fail reserved validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result))
         = To_String_Type ("Byte value 255 (0xFF) is reserved"),
         "the validator message must be preserved, got '"
         & As_UTF_8 (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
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
      Byte_Opt     : constant Byte_Args.Argument_Access :=
        Byte_Args.Create_Option (Long_Name => To_String_Type ("byte"));
      Parse_Failed : Boolean;
   begin
      --  Valid byte values
      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("0"));
      Assert (Byte_Args.Has_Value (Byte_Opt), "Parsing '0' should succeed");

      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("255"));
      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("128"));

      --  Out of range
      Aclida.CLI.Arguments.Reset (Byte_Opt.all);
      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("256"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '256' should fail (exceeds byte range)");

      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Byte_Opt.all, To_String_Type ("-1"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-1' should fail (negative)");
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
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Hash_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Byte_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Modular_Tests;
