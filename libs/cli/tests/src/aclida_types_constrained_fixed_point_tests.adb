-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Fixed_Point_Tests - Tests for Fixed-Point Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Substitution;
with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.Conversion;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Arguments;
with Aclida.CLI.Value_Source;
with Aclida.Errors;
with Aclida_UTF8_Test_Text; use Aclida_UTF8_Test_Text;
with String_Types;          use String_Types;

with Aclida_Value_Support;

package body Aclida_Types_Constrained_Fixed_Point_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Fixed-Point Types for Testing
   ---------------------------------------------------------------------------

   --  Currency with 2 decimal places (ordinary fixed-point)
   type Currency is delta 0.01 range 0.00 .. 999_999.99;
   for Currency'Small use 0.01;

   --  Duration in seconds with millisecond precision (ordinary fixed-point)
   type Duration_Seconds is delta 0.001 range 0.0 .. 86400.0;
   for Duration_Seconds'Small use 0.001;

   --  Instantiate the generic for each test type
   package Currency_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Currency);
   package Duration_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Duration_Seconds);

   use type Aclida.CLI.Arguments.Category_Access;
   use type Aclida.CLI.Value_Source.Value_Source;

   --  Test category constant (Category_Access references long-lived storage).
   Payment_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Payment Options"), Description => Empty_String);

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result;

   function Static_Completion_Provider (Incomplete : String_Type) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result (To_String_Type ("10.00"), To_String_Type ("Example amount"));
   end Static_Completion_Provider;

   function Make_Currency_Vector (A, B : Currency) return Currency_Args.Value_Vector is
      Result : Currency_Args.Value_Vector;
   begin
      Currency_Args.Value_Vectors.Append (Result, A);
      Currency_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Currency_Vector;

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
   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Currency_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Currency Fixed-Point Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Currency_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Currency'Access, AUnit.Format ("Parse valid currency")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Currency_Out_Of_Range'Access, AUnit.Format ("Parse out of range currency")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Currency_Not_Number'Access, AUnit.Format ("Parse non-numeric currency")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata_Parity'Access, AUnit.Format ("Create option with full metadata parity")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Default_Collection'Access, AUnit.Format ("Create argument with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create option with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Multibyte_Description_Intact'Access, AUnit.Format ("Long multibyte description comes out intact")));
   end Register_Tests;

   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the text of a user-supplied description is not governed by a test-verified LLR
      pragma Unreferenced (T);
      --  One unit: U+00E9 (C3 A9), U+20AC (E2 82 AC), U+1F600 (F0 9F 98 80): 9 octets, 3 code points.
      Unit : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Desc : String (1 .. 9 * 20_000);
   begin
      for I in 0 .. 19_999 loop
         Desc (9 * I + 1 .. 9 * I + 9) := Unit;
      end loop;
      declare
         Opt : constant Currency_Args.Argument_Access :=
           Currency_Args.Create_Option (Long_Name => "amount", Description => Desc, Default => 1.00);
      begin
         Assert
           (Desc'Length = 180_000 and then As_UTF_8 (Aclida.CLI.Arguments.Get_Description (Opt)) = Desc,
            "Description should come out byte for byte, above any conversion bound");
      end;
   end Test_Long_Multibyte_Description_Intact;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option
          (Long_Name   => To_String_Type ("amount"),
           Short_Name  => 'a',
           Description => To_String_Type ("Transaction amount"));
   begin
      Assert (not Currency_Args.Has_Value (Amount_Opt), "Option without default should have no value");
      Assert (Currency_Args.Value_Count (Amount_Opt) = 0, "Value count should be 0");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Amount_Opt)) = "amount", "Name should be 'amount'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Amount_Opt) = 'a', "Short name should be 'a'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option
          (Long_Name   => To_String_Type ("amount"),
           Short_Name  => 'a',
           Description => To_String_Type ("Transaction amount"),
           Default     => 100.00);
   begin
      Assert (Currency_Args.Has_Value (Amount_Opt), "Option with default should have a value");
      Assert (Currency_Args.Value_Count (Amount_Opt) = 1, "Value count should be 1");
      Assert (Currency_Args.Get_Value (Amount_Opt) = 100.00, "Default value should be 100.00");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Currency (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: conversion of a valid literal through the constrained fixed-point package is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("99.99"));
      Assert (Currency_Args.Has_Value (Amount_Opt), "Should have a value after successful parse");
      Assert
        (abs (Long_Float (Currency_Args.Get_Value (Amount_Opt)) - 99.99) < 0.02,
         "Parsed value should be approximately 99.99");
   end Test_Parse_Valid_Currency;

   procedure Test_Parse_Invalid_Currency_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      --  Exceeds maximum
      Assert
        (Aclida_Value_Support.Rejection_Message (Amount_Opt.all'Access, To_String_Type ("2000000.00"))
         = "value '2000000.00' is not a number in the range " & Currency_Args.Range_Description,
         "Parsing '2000000.00' should fail (out of range)");

      --  Negative (below minimum)
      Assert
        (Aclida_Value_Support.Rejection_Message (Amount_Opt.all'Access, To_String_Type ("-50.00"))
         = "value '-50.00' is not a number in the range " & Currency_Args.Range_Description,
         "Parsing '-50.00' should fail (negative)");
   end Test_Parse_Invalid_Currency_Out_Of_Range;

   procedure Test_Parse_Invalid_Currency_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Amount_Opt.all'Access, To_String_Type ("abc"))
         = "value 'abc' is not a number in the range " & Currency_Args.Range_Description,
         "Parsing 'abc' should fail (not a number)");
   end Test_Parse_Invalid_Currency_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained fixed-point package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("10.50"));
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("25.00"));
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("99.99"));

      Assert (Currency_Args.Value_Count (Amount_Opt) = 3, "Should have 3 values");
      Assert
        (abs (Long_Float (Currency_Args.Get_Value_At (Amount_Opt, 1)) - 10.50) < 0.02,
         "First value should be approximately 10.50");
      Assert (Currency_Args.Get_Value_At (Amount_Opt, 2) = 25.00, "Second value should be 25.00");
      Assert
        (abs (Long_Float (Currency_Args.Get_Value_At (Amount_Opt, 3)) - 99.99) < 0.02,
         "Third value should be approximately 99.99");
   end Test_Multiple_Values;

   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option metadata-parity surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option
          (Long_Name           => To_String_Type ("amount"),
           Short_Name          => 'a',
           Description         => To_String_Type ("Transaction amount"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("Use --value instead"),
           Group_ID            => To_String_Type ("payments"),
           Category            => Payment_Options_Cat'Access,
           Hidden              => True,
           Inheritable         => False,
           Value_Hint          => File_Path,
           Completion_Provider => Static_Completion_Provider'Access,
           Env_Name            => To_String_Type ("APP_AMOUNT"),
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Allow_Empty_Env     => True,
           Default             => 100.00);
   begin
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Description (Amount_Opt)) = "Transaction amount",
         "Description should match");
      Assert (Aclida.CLI.Arguments.Is_Deprecated (Amount_Opt), "Option should be deprecated");
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Deprecation_Message (Amount_Opt)) = "Use --value instead",
         "Deprecation message should match");
      Assert (Aclida.CLI.Arguments.Get_Group_ID (Amount_Opt) = To_String_Type ("payments"), "Group ID should match");
      Assert (Aclida.CLI.Arguments.Get_Category (Amount_Opt) = Payment_Options_Cat'Access, "Category should match");
      Assert (Aclida.CLI.Arguments.Is_Hidden (Amount_Opt), "Option should be hidden");
      Assert (Aclida.CLI.Arguments.Is_Inheritable (Amount_Opt) = False, "Option should not be inheritable");
      Assert (Aclida.CLI.Arguments.Get_Value_Hint (Amount_Opt) = File_Path, "Value hint should match");
      Assert
        (Aclida.CLI.Arguments.Get_Completion_Provider (Amount_Opt) = Static_Completion_Provider'Access,
         "Completion provider should match");
      Assert (Aclida.CLI.Arguments.Get_Env_Name (Amount_Opt) = To_String_Type ("APP_AMOUNT"), "Env name should match");
      Assert (Aclida.CLI.Arguments.Is_Env_Explicit (Amount_Opt), "Env should be explicit");
      Assert (Aclida.CLI.Arguments.Is_Sensitive (Amount_Opt), "Sensitive flag should match");
      Assert (Aclida.CLI.Arguments.Has_Allow_Empty_Env (Amount_Opt), "Allow_Empty_Env should match");
   end Test_Create_Option_With_Metadata_Parity;

   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults   : constant Currency_Args.Value_Vector := Make_Currency_Vector (10.00, 25.00);
      Amount_Arg : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Argument (Name => To_String_Type ("amounts"), Defaults => Defaults);
   begin
      Assert (Currency_Args.Has_Value (Amount_Arg), "Argument with defaults should have value");
      Assert (Currency_Args.Value_Count (Amount_Arg) = 2, "Argument should expose both default values");
      Assert (Currency_Args.Get_Value_At (Amount_Arg, 1) = 10.00, "First default should match");
      Assert (Currency_Args.Get_Value_At (Amount_Arg, 2) = 25.00, "Second default should match");
   end Test_Create_Argument_Default_Collection;

   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults   : constant Currency_Args.Value_Vector := Make_Currency_Vector (10.00, 25.00);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amounts"), Defaults => Defaults);
   begin
      Assert (Currency_Args.Has_Value (Amount_Opt), "Option with defaults should have value");
      Assert (Currency_Args.Value_Count (Amount_Opt) = 2, "Option should expose both default values");
      Assert (Currency_Args.Get_Value_At (Amount_Opt, 1) = 10.00, "First default should match");
      Assert (Currency_Args.Get_Value_At (Amount_Opt, 2) = 25.00, "Second default should match");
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
      return AUnit.Format ("Custom Fixed-Point Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
   end Register_Tests;

   --  Custom validator: Currency must be >= 1.00 (minimum transaction)
   function Validate_Min_Transaction (Value : Currency) return Validation_Result is
   begin
      if Value < 1.00 then
         return Validation_Failure (To_String_Type ("Minimum transaction amount is 1.00"));
      end if;
      return Validation_Success;
   end Validate_Min_Transaction;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      Currency_Args.Add_Validator (Amount_Opt, Validate_Min_Transaction'Access);
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("5.00"));
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Amount_Opt)),
         "Amount 5.00 should pass min transaction validation");
      Assert (Currency_Args.Get_Value (Amount_Opt) = 5.00, "Value should be 5.00");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
      Result     : Validation_Result;
   begin
      Currency_Args.Add_Validator (Amount_Opt, Validate_Min_Transaction'Access);
      Aclida_Value_Support.Add_Accepted (Amount_Opt.all, To_String_Type ("0.50"));
      Result := Aclida.CLI.Arguments.Validate (Amount_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Amount 0.50 should fail min transaction validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Minimum transaction amount is 1.00",
         "the validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");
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

   overriding
   function Name (T : Duration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Duration Fixed-Point Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Duration_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Duration_Range'Access, AUnit.Format ("Duration range validation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Description'Access, AUnit.Format ("Range description for duration")));
   end Register_Tests;

   procedure Test_Duration_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Dur_Opt : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Option (Long_Name => To_String_Type ("duration"));
   begin
      --  Valid duration
      Aclida_Value_Support.Add_Accepted (Dur_Opt.all, To_String_Type ("3600.5"));
      Assert (Duration_Args.Has_Value (Dur_Opt), "Parsing '3600.5' should succeed (1 hour in seconds)");

      --  At boundaries
      Aclida_Value_Support.Add_Accepted (Dur_Opt.all, To_String_Type ("0.0"));
      Aclida_Value_Support.Add_Accepted (Dur_Opt.all, To_String_Type ("86400.0"));

      --  Out of range
      Aclida.CLI.Arguments.Reset (Dur_Opt.all);
      Assert
        (Aclida_Value_Support.Rejection_Message (Dur_Opt.all'Access, To_String_Type ("100000.0"))
         = "value '100000.0' is not a number in the range " & Duration_Args.Range_Description,
         "Parsing '100000.0' should fail (exceeds 24 hours)");

      Assert
        (Aclida_Value_Support.Rejection_Message (Dur_Opt.all'Access, To_String_Type ("-1.0"))
         = "value '-1.0' is not a number in the range " & Duration_Args.Range_Description,
         "Parsing '-1.0' should fail (negative)");
   end Test_Duration_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered
      pragma Unreferenced (T);
      Desc : constant Aclida.UTF_8.UTF_8_String := Duration_Args.Range_Description;
   begin
      Assert (Desc'Length > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   ---------------------------------------------------------------------------
   --  Test Case: Bounded fixed-point conversion (llr_9_val.30, llr_9_val.31)
   --
   --  Aclida.Conversion.Fixed_Point_Conversion, which every fixed-point option
   --  uses, on inputs that once exhausted the bignum, and on the rounding rule.
   ---------------------------------------------------------------------------
   type Huge_Delta_Fixed is delta 1.0e37 range -1.0e38 .. 1.0e38;
   package Huge_Delta_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Huge_Delta_Fixed);

   type Tiny_Range_Fixed is delta 2.0**(-127) range -0.125 .. 0.0;
   package Tiny_Range_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Tiny_Range_Fixed);

   --  The smallest Small the SPARK generics accept (2.0**(-127)).
   type Wide_Small_Fixed is delta 2.0**(-127) range -(2.0**(-66)) .. 2.0**(-66);
   package Wide_Small_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Wide_Small_Fixed);

   type Whole_Fixed is delta 1.0 range -(2.0**60) .. 2.0**60 - 1.0;
   package Whole_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Whole_Fixed);

   --  A Small of 3.0**(-70) = 2**-110.9: its odd denominator has 111 bits, so
   --  a 1,900-digit numeral makes the dividend exceed the 6,400-bit budget.
   type Odd_Denominator_Fixed is delta 1.0e-30 range -256.0 .. 256.0;
   for Odd_Denominator_Fixed'Small use 1.0 / 3.0**70;
   package Odd_Denominator_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Odd_Denominator_Fixed);

   type Positive_Fixed is delta 0.5 range 1.0 .. 2.0;
   package Positive_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Positive_Fixed);

   --  A Small of 5 * 10**160 + 1 over 10**161: its denominator has more than
   --  the 512 bits that are read, so every numeral is reported as too precise.
   type Beyond_Budget_Fixed is delta 1.0 range -1.0 .. 1.0;
   for Beyond_Budget_Fixed'Small use 0.5 + 1.0E-161;
   package Beyond_Budget_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Beyond_Budget_Fixed);

   type Bounded_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Bounded_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Bounded_Test_Case);

   procedure Test_Range_Comparison_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rounding_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Wide_Small (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rounding_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Too_Precise (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Too_Precise_Dividend (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Bounded_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Bounded Fixed-Point Conversion Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Bounded_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Comparison_Bounded'Access, AUnit.Format ("A 1,900-digit input is range-checked")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rounding_Bounded'Access, AUnit.Format ("A 1,900-digit input with e-1900 is rounded")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Wide_Small'Access, AUnit.Format ("Small = 2**-127 converts")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rounding_Rule'Access, AUnit.Format ("Nearest, ties away from zero")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Too_Precise'Access, AUnit.Format ("A Small beyond the working bits is too precise")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_Edges'Access, AUnit.Format ("Range edges, signs and zero")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Too_Precise_Dividend'Access, AUnit.Format ("1,900 digits over a 111-bit odd denominator")));
   end Register_Tests;

   procedure Test_Range_Comparison_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Nines  : constant String := "0." & [1 .. 1_899 => '9'];
      Result : constant Huge_Delta_Conv.Fixed_Results.Result :=
        Huge_Delta_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Nines)));
   begin
      --  0.99...9 is far below half of Small (2**122): it rounds to zero.
      Assert (Huge_Delta_Conv.Fixed_Results.Is_Success (Result), "0.999... converts, without a Storage_Error");
      Assert (Huge_Delta_Conv.Fixed_Results.Get_Value (Result) = 0.0, "0.999... rounds to zero for Small = 2**122");
      Assert
        (Huge_Delta_Conv.Fixed_Results.Is_Failure
           (Huge_Delta_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("1.0e39")))),
         "1.0e39 is above the range");
   end Test_Range_Comparison_Bounded;

   procedure Test_Rounding_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Ones   : constant String := "-" & [1 .. 1_900 => '1'] & "e-1900";
      Result : constant Tiny_Range_Conv.Fixed_Results.Result :=
        Tiny_Range_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Ones)));
   begin
      Assert (Tiny_Range_Conv.Fixed_Results.Is_Success (Result), "-0.111... converts, without a Storage_Error");
      Assert
        (abs (Long_Float (Tiny_Range_Conv.Fixed_Results.Get_Value (Result)) + 1.0 / 9.0) < 1.0e-15,
         "-0.111... is about -1/9");
      Assert
        (Tiny_Range_Conv.Fixed_Results.Is_Failure
           (Tiny_Range_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0.5")))),
         "0.5 is above the range -0.125 .. 0.0");
   end Test_Rounding_Bounded;

   procedure Test_Wide_Small (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Result : constant Wide_Small_Conv.Fixed_Results.Result :=
        Wide_Small_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("1.0e-20")));
   begin
      Assert (Wide_Small_Conv.Fixed_Results.Is_Success (Result), "1.0e-20 converts for Small = 2**-127");
      Assert
        (abs (Long_Float (Wide_Small_Conv.Fixed_Results.Get_Value (Result)) - 1.0e-20) < 1.0e-30,
         "1.0e-20 is kept to Small");
      Assert
        (Wide_Small_Conv.Fixed_Results.Is_Failure
           (Wide_Small_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("1.0e-19")))),
         "1.0e-19 is above the range");
      Assert
        (Wide_Small_Conv.Fixed_Results.Get_Value
           (Wide_Small_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0"))))
         = 0.0,
         "0 converts");
   end Test_Wide_Small;

   procedure Test_Rounding_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      use Whole_Conv.Fixed_Results;
   begin
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0.5")))) = 1.0,
         "0.5 rounds to 1.0");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("-0.5")))) = -1.0,
         "-0.5 rounds to -1.0");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("2.5")))) = 3.0,
         "2.5 rounds to 3.0");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("2.4999")))) = 2.0,
         "2.4999 rounds to 2.0");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("-2.5")))) = -3.0,
         "-2.5 rounds to -3.0");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0.4999")))) = 0.0,
         "0.4999 rounds to 0.0");
   end Test_Rounding_Rule;

   procedure Test_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      use Whole_Conv.Fixed_Results;

      function Whole_Ok (Image : String) return Boolean
      is (Is_Success (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Image)))));

      function Pos_Ok (Image : String) return Boolean
      is (Positive_Conv.Fixed_Results.Is_Success
            (Positive_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Image)))));

      function Tiny_Ok (Image : String) return Boolean
      is (Tiny_Range_Conv.Fixed_Results.Is_Success
            (Tiny_Range_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Image)))));

      function Huge_Ok (Image : String) return Boolean
      is (Huge_Delta_Conv.Fixed_Results.Is_Success
            (Huge_Delta_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed ((Image)))));
   begin
      --  Whole_Fixed spans -2**60 .. 2**60 - 1 (Small = 1.0).
      Assert (Whole_Ok ("-1152921504606846976"), "-2**60 is in range");
      Assert (not Whole_Ok ("-1152921504606846977"), "-2**60 - 1 is out of range");
      Assert (Whole_Ok ("1152921504606846975"), "2**60 - 1 is in range");
      Assert (not Whole_Ok ("1152921504606846976"), "2**60 is out of range");
      Assert (Whole_Ok ("-0") and then Whole_Ok ("-0.0"), "a negative zero is zero");
      Assert
        (Get_Value (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("-1.5")))) = -2.0,
         "-1.5 rounds to -2.0");
      Assert (not Whole_Ok ("1" & [1 .. 100 => '0'] & "e-1"), "1 followed by 100 zeros, e-1, is above the range");
      Assert (not Whole_Ok ("-1" & [1 .. 100 => '0'] & "e-1"), "and so is its negative");

      --  Positive_Fixed spans 1.0 .. 2.0 (Small = 0.5): neither zero nor a negative is in range.
      Assert (Pos_Ok ("1.5") and then Pos_Ok ("1.9") and then Pos_Ok ("1.0") and then Pos_Ok ("2.0"), "1.0 .. 2.0");
      Assert (not Pos_Ok ("0.7") and then not Pos_Ok ("0") and then not Pos_Ok ("2.5"), "outside 1.0 .. 2.0");
      Assert (not Pos_Ok ("-1") and then not Pos_Ok ("-1.5"), "a negative is outside 1.0 .. 2.0");

      --  Tiny_Range_Fixed spans -0.125 .. 0.0.
      Assert (Tiny_Ok ("-0.125") and then Tiny_Ok ("0") and then Tiny_Ok ("-0.0625"), "-0.125 .. 0.0");
      Assert (not Tiny_Ok ("-0.1250000001") and then not Tiny_Ok ("-0.2"), "below -0.125");
      Assert (not Tiny_Ok ("0.0000001") and then not Tiny_Ok ("1"), "above 0.0");

      --  Huge_Delta_Fixed has Small = 2**122: a small value rounds to zero, a huge one is out of range.
      Assert (Huge_Ok ("5") and then Huge_Ok ("-5") and then Huge_Ok ("1e30"), "small values round to zero");
      Assert (not Huge_Ok ("1e60") and then not Huge_Ok ("-1e60"), "1e60 is out of range");
   end Test_Range_Edges;

   procedure Test_Too_Precise_Dividend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.31
      pragma Unreferenced (T);
      Long  : constant Odd_Denominator_Conv.Fixed_Results.Result :=
        Odd_Denominator_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (([1 .. 1_900 => '9'] & "e-1900")));
      Short : constant Odd_Denominator_Conv.Fixed_Results.Result :=
        Odd_Denominator_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0.5")));
   begin
      Assert (Odd_Denominator_Conv.Fixed_Results.Is_Failure (Long), "1,900 digits over a 111-bit denominator");
      Assert
        (Ada.Strings.Fixed.Index
           ((Aclida.Errors.Get_Message (Odd_Denominator_Conv.Fixed_Results.Get_Error (Long))), "too precise")
         > 0,
         "the Failure says the value is too precise");
      Assert (Odd_Denominator_Conv.Fixed_Results.Is_Success (Short), "0.5 converts for the same Small");
      Assert
        (abs (Long_Float (Odd_Denominator_Conv.Fixed_Results.Get_Value (Short)) - 0.5) < 1.0e-30,
         "0.5 is kept to Small");
   end Test_Too_Precise_Dividend;

   procedure Test_Too_Precise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.31
      pragma Unreferenced (T);
      Result  : constant Beyond_Budget_Conv.Fixed_Results.Result :=
        Beyond_Budget_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("0.5")));
      Message : constant String := (Aclida.Errors.Get_Message (Beyond_Budget_Conv.Fixed_Results.Get_Error (Result)));
   begin
      Assert (Beyond_Budget_Conv.Fixed_Results.Is_Failure (Result), "a Small beyond 512 bits is a Failure");
      Assert (Ada.Strings.Fixed.Index (Message, "too precise") > 0, "the Failure says the value is too precise");
      Assert
        (Ada.Strings.Fixed.Index
           ((Aclida.Errors.Get_Message
               (Whole_Conv.Fixed_Results.Get_Error
                  (Whole_Conv.To_Fixed (Aclida.UTF_8.Substitution.To_Well_Formed (("1x")))))),
            "too precise")
         = 0,
         "a malformed numeral is not reported as too precise");
   end Test_Too_Precise;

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
      return AUnit.Format ("Fixed-Point Raw Values, Empty Octets and Reset");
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
   --  (llr_8_parse.58) and the environment variable (llr_17_env.35). Only these clauses are asserted here.
   procedure Test_Raw_Values_By_Kind (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58 llr_17_env.35
      pragma Unreferenced (T);
      Argument_Value    : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Argument (Name => To_String_Type ("amount"));
      Option_Value      : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
      Environment_Value : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Environment_Variable (Name => To_String_Type ("TIMEOUT"));
      Outcome           : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Argument_Value.all, To_String_Type ("7.25"), "7.250", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Currency_Args.Get_Value (Argument_Value) = Currency'(7.25), "The argument must store 7.25");
      Assert
        (Currency_Args.Get_Raw_Value (Argument_Value) = "7.250",
         "The argument raw value must keep the received octets");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Value.all, To_String_Type ("12.5"), "12.50", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Currency_Args.Get_Value (Option_Value) = Currency'(12.5), "The option must store 12.5");
      Assert
        (Currency_Args.Get_Raw_Value (Option_Value) = "12.50", "The option raw value must keep the received octets");

      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Environment_Value.all, To_String_Type ("3600.5"), "3600.500", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert
        (Duration_Args.Get_Value (Environment_Value) = Duration_Seconds'(3600.5), "The environment must store 3600.5");
      Assert
        (Duration_Args.Get_Raw_Value (Environment_Value) = "3600.500",
         "The environment raw value must keep the received octets");
   end Test_Raw_Values_By_Kind;

   --  Without received octets the raw value is the text of the value, or the rendered default (llr_8_parse.60).
   procedure Test_Empty_Received_Octets_Use_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Option_Value   : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
      Default_Option : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("fee"), Default => Currency'(1.5));
      Outcome        : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Option_Value.all, To_String_Type ("19.25"), Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option text must be accepted");
      Assert
        (Currency_Args.Get_Raw_Value (Option_Value) = "19.25", "The option raw value must be the text of the value");
      Assert
        (Currency_Args.Get_Raw_Value (Default_Option)
         = As_UTF_8 (Aclida.CLI.Arguments.Get_Default_Value_As_String (Default_Option)),
         "The raw value of a default must be its rendered text");
   end Test_Empty_Received_Octets_Use_Text;

   --  A reset removes the values and their raw octets (llr_8_parse.62).
   procedure Test_Reset_Clears_Raw_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.62
      pragma Unreferenced (T);
      Argument_Value    : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Argument (Name => To_String_Type ("amount"));
      Environment_Value : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Environment_Variable (Name => To_String_Type ("TIMEOUT"));
      Outcome           : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Argument_Value.all, To_String_Type ("7.25"), "7.25", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Currency_Args.Value_Count (Argument_Value) = 1, "The argument must hold one value before the reset");
      Assert
        (Currency_Args.Get_Raw_Value (Argument_Value) = "7.25",
         "The argument must hold its raw value before the reset");
      Aclida.CLI.Arguments.Reset (Argument_Value.all);
      Assert (Currency_Args.Value_Count (Argument_Value) = 0, "A reset argument must hold no value");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Currency_Args.Get_Raw_Values (Argument_Value))) = 0,
         "A reset argument must hold no raw value");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Environment_Value.all, To_String_Type ("60.5"), "60.5", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert
        (Duration_Args.Value_Count (Environment_Value) = 1, "The environment must hold one value before the reset");
      Assert
        (Duration_Args.Get_Raw_Value (Environment_Value) = "60.5",
         "The environment must hold its raw value before the reset");
      Aclida.CLI.Arguments.Reset (Environment_Value.all);
      Assert (Duration_Args.Value_Count (Environment_Value) = 0, "A reset environment variable must hold no value");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Duration_Args.Get_Raw_Values (Environment_Value))) = 0,
         "A reset environment variable must hold no raw value");
   end Test_Reset_Clears_Raw_Values;

   --  A stored raw value that is empty is a received value: the default does not replace it (llr_8_parse.58).
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Option_Value : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"), Default => Currency'(1.5));
      Outcome      : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Value.all, To_String_Type ("19.25"), "", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Currency_Args.Get_Value (Option_Value) = Currency'(19.25), "The option must store 19.25");
      Assert
        (Currency_Args.Get_Raw_Value (Option_Value) = "",
         "An empty received raw value must not become the default text");
      declare
         Raw_Values : constant Aclida.CLI.Native_Vectors.Vector := Currency_Args.Get_Raw_Values (Option_Value);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raw_Values)) = 1, "Get_Raw_Values must hold one raw value");
         Assert (Aclida.CLI.Native_Vectors.Element (Raw_Values, 1) = "", "Get_Raw_Values must hold an empty raw value");
      end;
   end Test_Empty_Raw_Is_Not_Absence;

   --  A handle of another kind has no raw values of this type: Get_Raw_Values is empty.
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a flag is not a value-bearing handle; no LLR states this boundary, it is not a clause
      pragma Unreferenced (T);
      Flag : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Arguments.To_Argument_Access
          (Aclida.CLI.Arguments.New_Flag (Long_Name => To_String_Type ("verbose")));
      Raws : constant Aclida.CLI.Native_Vectors.Vector := Currency_Args.Get_Raw_Values (Flag);
   begin
      Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 0, "A handle of another kind has no raw values");
   end Test_Raw_Values_Of_Foreign_Handle_Is_Empty;

   --  llr_17_env.4 clause 2: an unset environment variable without declared default is absent (Unset source, not
   --  set); its declared default is its value (the Default source is recorded at binding, see Root_Command tests).
   --  The out-of-range refusal is the ingress check of the type.
   procedure Test_Unset_Environment_Uses_Default_Or_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.4
      pragma Unreferenced (T);
      Absent_Env  : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Environment_Variable (Name => To_String_Type ("TIMEOUT"));
      Default_Env : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Environment_Variable
          (Name => To_String_Type ("TIMEOUT"), Default => Duration_Seconds'(60.0));
      Outcome     : Aclida.CLI.Types.Validation_Result;
   begin
      Assert (Duration_Args.Value_Count (Absent_Env) = 0, "An unset variable without default has no value");
      Assert (not Duration_Args.Has_Typed_Value (Absent_Env), "An unset variable without default is not typed");
      Assert (not Aclida.CLI.Arguments.Is_Set (Absent_Env), "An unset variable without default is not set");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Absent_Env) = Aclida.CLI.Value_Source.Unset,
         "An unset variable without default has the Unset source");

      Assert (Duration_Args.Value_Count (Default_Env) = 1, "An unset variable with default holds the default");
      Assert (Duration_Args.Has_Typed_Value (Default_Env), "An unset variable with default is typed");
      Assert (Duration_Args.Get_Value (Default_Env) = Duration_Seconds'(60.0), "The default must be 60.0");
      Assert
        (Duration_Args.Get_Value_At (Default_Env, 1) = Duration_Seconds'(60.0),
         "The default collection must hold the default at 1");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Absent_Env.all, To_String_Type ("90000"), "90000", Outcome);
      Assert (not Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "An out-of-range value must be refused");
      Assert (Duration_Args.Value_Count (Absent_Env) = 0, "A refused value must leave the variable without value");
   end Test_Unset_Environment_Uses_Default_Or_Absence;

   --  The received octets of a fixed-point argument are its raw value at index 1 (llr_8_parse.58).
   procedure Test_Get_Raw_Value_At_Received (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Argument (Name => To_String_Type ("amount"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("7.25"), "7.250", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Currency_Args.Get_Raw_Value_At (Arg, 1) = "7.250", "The raw value at 1 must keep the received octets");
   end Test_Get_Raw_Value_At_Received;

   --  An option without received value renders its default as raw value at index 1 (llr_8_parse.60).
   procedure Test_Get_Raw_Value_At_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Option_Arg : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("fee"), Default => Currency'(1.5));
   begin
      Assert
        (Currency_Args.Get_Raw_Value_At (Option_Arg, 1)
         = As_UTF_8 (Aclida.CLI.Arguments.Get_Default_Value_As_String (Option_Arg)),
         "The raw value at 1 of a default must be its rendered text");
   end Test_Get_Raw_Value_At_Default;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Bounded_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Currency_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Duration_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Fixed_Point_Tests;
