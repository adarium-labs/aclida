-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Fixed_Point_Tests - Tests for Fixed-Point Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Arguments;
with Aclida.Errors;
with String_Types;          use String_Types;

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
   end Register_Tests;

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
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("99.99"));
      Assert (Currency_Args.Has_Value (Amount_Opt), "Should have a value after successful parse");
      Assert
        (abs (Long_Float (Currency_Args.Get_Value (Amount_Opt)) - 99.99) < 0.02,
         "Parsed value should be approximately 99.99");
   end Test_Parse_Valid_Currency;

   procedure Test_Parse_Invalid_Currency_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Amount_Opt   : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
      Parse_Failed : Boolean := False;
   begin
      --  Exceeds maximum
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("2000000.00"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '2000000.00' should fail (out of range)");

      --  Negative (below minimum)
      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("-50.00"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-50.00' should fail (negative)");
   end Test_Parse_Invalid_Currency_Out_Of_Range;

   procedure Test_Parse_Invalid_Currency_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt   : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("abc"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing 'abc' should fail (not a number)");
   end Test_Parse_Invalid_Currency_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained fixed-point package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Amount_Opt : constant Currency_Args.Argument_Access :=
        Currency_Args.Create_Option (Long_Name => To_String_Type ("amount"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("10.50"));
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("25.00"));
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("99.99"));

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
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("5.00"));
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
      Aclida.CLI.Arguments.Add_Value_From_String (Amount_Opt.all, To_String_Type ("0.50"));
      Result := Aclida.CLI.Arguments.Validate (Amount_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Amount 0.50 should fail min transaction validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result))
         = To_String_Type ("Minimum transaction amount is 1.00"),
         "the validator message must be preserved, got '"
         & As_UTF_8 (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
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
      Dur_Opt      : constant Duration_Args.Argument_Access :=
        Duration_Args.Create_Option (Long_Name => To_String_Type ("duration"));
      Parse_Failed : Boolean;
   begin
      --  Valid duration
      Aclida.CLI.Arguments.Add_Value_From_String (Dur_Opt.all, To_String_Type ("3600.5"));
      Assert (Duration_Args.Has_Value (Dur_Opt), "Parsing '3600.5' should succeed (1 hour in seconds)");

      --  At boundaries
      Aclida.CLI.Arguments.Add_Value_From_String (Dur_Opt.all, To_String_Type ("0.0"));
      Aclida.CLI.Arguments.Add_Value_From_String (Dur_Opt.all, To_String_Type ("86400.0"));

      --  Out of range
      Aclida.CLI.Arguments.Reset (Dur_Opt.all);
      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Dur_Opt.all, To_String_Type ("100000.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '100000.0' should fail (exceeds 24 hours)");

      Parse_Failed := False;
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Dur_Opt.all, To_String_Type ("-1.0"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing '-1.0' should fail (negative)");
   end Test_Duration_Range;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered
      pragma Unreferenced (T);
      Desc : constant String_Type := Duration_Args.Range_Description;
   begin
      Assert (Length (Desc) > 0, "Range description should not be empty");
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Currency_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Duration_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Fixed_Point_Tests;
