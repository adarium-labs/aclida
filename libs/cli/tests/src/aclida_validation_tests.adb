-------------------------------------------------------------------------------
--  Aclida_Validation_Tests - Tests for Validation Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-006)

with Ada.Containers;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.UTF_8;
with Aclida.CLI.Validation.Effect_Interface;

package body Aclida_Validation_Tests is
   use type Ada.Containers.Count_Type;

   use Aclida.CLI.Validation;

   ---------------------------------------------------------------------------
   --  Test Case: Basic Validation Results
   ---------------------------------------------------------------------------
   type Result_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Result_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Result_Test_Case);

   procedure Test_Validation_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Validation_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Aggregate_Add_Errors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Aggregate_To_Single (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_All_Errors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Aggregate_Capacity_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Result_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validation Result Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Result_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Validation_Success'Access, AUnit.Format ("Create success result")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Validation_Failure'Access, AUnit.Format ("Create failure result")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Aggregate_Empty'Access, AUnit.Format ("Empty aggregate result")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Aggregate_Add_Errors'Access, AUnit.Format ("Add errors to aggregate")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Aggregate_To_Single'Access, AUnit.Format ("Convert aggregate to single")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Get_All_Errors'Access, AUnit.Format ("Get all errors as string")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Aggregate_Capacity_Overflow'Access, AUnit.Format ("Aggregate beyond capacity (C7)")));
   end Register_Tests;

   procedure Test_Validation_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Validation_Result constructors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Validation_Result := Validation_Success;
   begin
      Assert (Single_Results.Is_Success (Result), "Validation_Success should create success result");
   end Test_Validation_Success;

   procedure Test_Validation_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Validation_Result constructors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Validation_Result := Validation_Failure (To_String_Type ("Test error"));
   begin
      Assert (Single_Results.Is_Failure (Result), "Validation_Failure should create failure result");
   end Test_Validation_Failure;

   procedure Test_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Agg : constant Aggregate_Result := Create_Aggregate;
   begin
      Assert (Is_Valid (Agg), "Empty aggregate should be valid");
      Assert (not Has_Errors (Agg), "Empty aggregate should not have errors");
      Assert (Error_Count (Agg) = 0, "Empty aggregate should have 0 errors");
   end Test_Aggregate_Empty;

   procedure Test_Aggregate_Add_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Agg : Aggregate_Result := Create_Aggregate;
   begin
      Add_Error (Agg, To_String_Type ("Error 1"));
      Assert (Has_Errors (Agg), "Aggregate should have errors after adding");
      Assert (Error_Count (Agg) = 1, "Should have 1 error");

      Add_Error (Agg, To_String_Type ("Error 2"));
      Assert (Error_Count (Agg) = 2, "Should have 2 errors");

      Add_Error (Agg, To_String_Type ("Error 3"));
      Assert (Error_Count (Agg) = 3, "Should have 3 errors");
   end Test_Aggregate_Add_Errors;

   procedure Test_Aggregate_To_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Agg_Empty   : constant Aggregate_Result := Create_Aggregate;
      Agg_Error   : Aggregate_Result := Create_Aggregate;
      Single_OK   : Validation_Result;
      Single_Fail : Validation_Result;
   begin
      Single_OK := To_Single_Result (Agg_Empty);
      Assert (Single_Results.Is_Success (Single_OK), "Empty aggregate should convert to success");

      Add_Error (Agg_Error, To_String_Type ("First error"));
      Add_Error (Agg_Error, To_String_Type ("Second error"));
      Single_Fail := To_Single_Result (Agg_Error);
      Assert (Single_Results.Is_Failure (Single_Fail), "Aggregate with errors should convert to failure");
   end Test_Aggregate_To_Single;

   procedure Test_Get_All_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Agg : Aggregate_Result := Create_Aggregate;
      Msg : constant String := As_UTF_8 (Get_All_Errors (Create_Aggregate));
   begin
      Assert (Msg'Length = 0, "Empty aggregate should return empty string");

      Add_Error (Agg, To_String_Type ("Error A"));
      Add_Error (Agg, To_String_Type ("Error B"));
      declare
         Combined : constant String := As_UTF_8 (Get_All_Errors (Agg));
      begin
         Assert (Combined'Length > 0, "Should have combined error message");
      end;
   end Test_Get_All_Errors;

   --  The aggregate's capacity is tied to its storage: an out-of-range
   --  Max_Errors is refused by the subtype, and filling past a lower
   --  discriminant is bounded without an index failure.
   procedure Test_Aggregate_Capacity_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Agg : Aggregate_Result := Create_Aggregate (Max_Errors => 2);
   begin
      Add_Error (Agg, To_String_Type ("error 1"));
      Add_Error (Agg, To_String_Type ("error 2"));
      Assert (not Is_Truncated (Agg), "no truncation below capacity");

      --  The third error is refused without an index failure, and the
      --  refusal is observable.
      Add_Error (Agg, To_String_Type ("error 3"));
      Assert (Error_Count (Agg) = 2, "the aggregate keeps its capacity");
      Assert (Is_Truncated (Agg), "the dropped error is observable");
      Assert (Has_Errors (Agg), "the two kept errors remain");
   end Test_Aggregate_Capacity_Overflow;

   ---------------------------------------------------------------------------
   --  Test Case: Validator Chain
   ---------------------------------------------------------------------------
   type Chain_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Chain_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Chain_Test_Case);

   procedure Test_Empty_Chain (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Validator (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Validate_First_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parameterized_Validators_In_Chain (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Chain_Capacity_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Chain_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validator Chain Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Chain_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Chain'Access, AUnit.Format ("Empty validator chain")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Single_Validator'Access, AUnit.Format ("Chain with single validator")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Validators'Access, AUnit.Format ("Chain with multiple validators")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Validate_First_Failure'Access, AUnit.Format ("Validate first failure mode")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parameterized_Validators_In_Chain'Access, AUnit.Format ("Parameterized validators in a chain (C6)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Chain_Capacity_Truncation'Access, AUnit.Format ("Chain beyond capacity (C7)")));
   end Register_Tests;

   procedure Test_Empty_Chain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: an empty Validator_Chain runs no validator; no value validation is exercised
      pragma Unreferenced (T);
      Chain  : constant Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Assert (Validator_Count (Chain) = 0, "Empty chain should have 0 validators");
      Result := Validate_All (Chain, To_String_Type ("anything"));
      Assert (Is_Valid (Result), "Empty chain should validate anything");
   end Test_Empty_Chain;

   procedure Test_Single_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain       : Validator_Chain := Create_Chain;
      Result_OK   : Aggregate_Result := Create_Aggregate;
      Result_Fail : Aggregate_Result := Create_Aggregate;
   begin
      Add_String_Validator (Chain, Not_Empty'Access);
      Assert (Validator_Count (Chain) = 1, "Chain should have 1 validator");

      Result_OK := Validate_All (Chain, To_String_Type ("hello"));
      Assert (Is_Valid (Result_OK), "Non-empty string should pass");

      Result_Fail := Validate_All (Chain, Empty_String);
      Assert (Has_Errors (Result_Fail), "Empty string should fail");
   end Test_Single_Validator;

   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Add_String_Validator (Chain, Not_Empty'Access);
      Add_String_Validator (Chain, Alphanumeric_Only'Access);
      Assert (Validator_Count (Chain) = 2, "Chain should have 2 validators");

      --  Valid input
      Result := Validate_All (Chain, To_String_Type ("hello123"));
      Assert (Is_Valid (Result), "Alphanumeric non-empty should pass both");

      --  Fails alphanumeric
      Result := Validate_All (Chain, To_String_Type ("hello world"));
      Assert (Has_Errors (Result), "String with space should fail alphanumeric");
      Assert (Error_Count (Result) = 1, "Should have 1 error");

      --  Fails both (empty is non-alphanumeric too, but Not_Empty fails first)
      Result := Validate_All (Chain, Empty_String);
      Assert (Has_Errors (Result), "Empty should fail");
   end Test_Multiple_Validators;

   procedure Test_Validate_First_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Validation_Result;
   begin
      Add_String_Validator (Chain, Not_Empty'Access);
      Add_String_Validator (Chain, Alphanumeric_Only'Access);

      Result := Validate_First_Failure (Chain, To_String_Type ("hello"));
      Assert (Single_Results.Is_Success (Result), "Valid input should pass");

      Result := Validate_First_Failure (Chain, Empty_String);
      Assert (Single_Results.Is_Failure (Result), "Empty should fail first");

      Result := Validate_First_Failure (Chain, To_String_Type ("hello!"));
      Assert (Single_Results.Is_Failure (Result), "Non-alphanumeric should fail");
   end Test_Validate_First_Failure;

   --  A chain entry built by a factory keeps its own parameter, and the
   --  Add_String_Validator overload accepts it directly.
   procedure Test_Parameterized_Validators_In_Chain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Add_String_Validator (Chain, Make_Max_Length_Validator (3));
      Add_String_Validator (Chain, Make_Min_Length_Validator (2));
      Assert (Validator_Count (Chain) = 2, "the chain holds both validators");

      Result := Validate_All (Chain, To_String_Type ("abcd"));
      Assert (Error_Count (Result) = 1, "'abcd' violates the max of 3 only");

      Result := Validate_All (Chain, To_String_Type ("abc"));
      Assert (Is_Valid (Result), "'abc' satisfies both");

      Result := Validate_All (Chain, To_String_Type ("a"));
      Assert (Error_Count (Result) = 1, "'a' violates the min of 2 only");
   end Test_Parameterized_Validators_In_Chain;

   --  Beyond the chain capacity the dropped validator is observable.
   procedure Test_Chain_Capacity_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Validator_Chain capacity bookkeeping is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Chain : Validator_Chain := Create_Chain;
   begin
      for I in 1 .. Max_Chain_Validators loop
         Add_String_Validator (Chain, Not_Empty'Access);
      end loop;
      Assert (Validator_Count (Chain) = Max_Chain_Validators, "the chain is full");
      Assert (not Is_Truncated (Chain), "no truncation at capacity");

      Add_String_Validator (Chain, Not_Empty'Access);
      Assert (Validator_Count (Chain) = Max_Chain_Validators, "the overflow is refused");
      Assert (Is_Truncated (Chain), "the refusal is observable");
   end Test_Chain_Capacity_Truncation;

   ---------------------------------------------------------------------------
   --  Test Case: Built-in String Validators
   ---------------------------------------------------------------------------
   type String_Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : String_Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out String_Validator_Test_Case);

   procedure Test_Not_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Not_Blank (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Max_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Min_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alphanumeric_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Letters_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Digits_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Matches_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Matches_Pattern_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : String_Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Built-in String Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out String_Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Not_Empty'Access, AUnit.Format ("Not_Empty validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Not_Blank'Access, AUnit.Format ("Not_Blank validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Max_Length'Access, AUnit.Format ("Max_Length validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Min_Length'Access, AUnit.Format ("Min_Length validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Alphanumeric_Only'Access, AUnit.Format ("Alphanumeric_Only validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Letters_Only'Access, AUnit.Format ("Letters_Only validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Digits_Only'Access, AUnit.Format ("Digits_Only validator")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Matches_Pattern'Access, AUnit.Format ("Matches_Pattern validator")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Matches_Pattern_Code_Points'Access,
          AUnit.Format ("KI-046 H: Matches_Pattern '?' matches one code point")));
   end Register_Tests;

   procedure Test_Not_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Not_Empty (To_String_Type ("hello"))), "'hello' should not be empty");
      Assert
        (Single_Results.Is_Success (Not_Empty (To_String_Type (" "))), "' ' should not be empty (whitespace counts)");
      Assert (Single_Results.Is_Failure (Not_Empty (Empty_String)), "'' should be empty");
   end Test_Not_Empty;

   procedure Test_Not_Blank (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Not_Blank (To_String_Type ("hello"))), "'hello' should not be blank");
      Assert (Single_Results.Is_Success (Not_Blank (To_String_Type (" a "))), "' a ' should not be blank");
      Assert (Single_Results.Is_Failure (Not_Blank (Empty_String)), "'' should be blank");
      Assert (Single_Results.Is_Failure (Not_Blank (To_String_Type ("   "))), "'   ' should be blank");
      Assert (Single_Results.Is_Failure (Not_Blank (To_String_Type (String'(1 => ASCII.HT)))), "tab should be blank");
   end Test_Not_Blank;

   procedure Test_Max_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Max_Length (To_String_Type ("hi"), 5)), "'hi' should pass max length 5");
      Assert
        (Single_Results.Is_Success (Max_Length (To_String_Type ("hello"), 5)),
         "'hello' should pass max length 5 (exact)");
      Assert
        (Single_Results.Is_Failure (Max_Length (To_String_Type ("hello!"), 5)), "'hello!' should fail max length 5");
   end Test_Max_Length;

   procedure Test_Min_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Min_Length (To_String_Type ("hello"), 3)), "'hello' should pass min length 3");
      Assert
        (Single_Results.Is_Success (Min_Length (To_String_Type ("abc"), 3)), "'abc' should pass min length 3 (exact)");
      Assert (Single_Results.Is_Failure (Min_Length (To_String_Type ("ab"), 3)), "'ab' should fail min length 3");
   end Test_Min_Length;

   procedure Test_Alphanumeric_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert
        (Single_Results.Is_Success (Alphanumeric_Only (To_String_Type ("Hello123"))),
         "'Hello123' should be alphanumeric");
      Assert (Single_Results.Is_Success (Alphanumeric_Only (To_String_Type ("ABC"))), "'ABC' should be alphanumeric");
      Assert (Single_Results.Is_Success (Alphanumeric_Only (To_String_Type ("123"))), "'123' should be alphanumeric");
      Assert
        (Single_Results.Is_Failure (Alphanumeric_Only (To_String_Type ("hello world"))),
         "'hello world' should fail (space)");
      Assert
        (Single_Results.Is_Failure (Alphanumeric_Only (To_String_Type ("hello!"))),
         "'hello!' should fail (punctuation)");
   end Test_Alphanumeric_Only;

   procedure Test_Letters_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Letters_Only (To_String_Type ("Hello"))), "'Hello' should be letters only");
      Assert
        (Single_Results.Is_Failure (Letters_Only (To_String_Type ("Hello1"))), "'Hello1' should fail (contains digit)");
   end Test_Letters_Only;

   procedure Test_Digits_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Digits_Only (To_String_Type ("12345"))), "'12345' should be digits only");
      Assert
        (Single_Results.Is_Failure (Digits_Only (To_String_Type ("123a5"))), "'123a5' should fail (contains letter)");
      Assert (Single_Results.Is_Failure (Digits_Only (To_String_Type ("12.34"))), "'12.34' should fail (contains dot)");
   end Test_Digits_Only;

   procedure Test_Matches_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      --  Literal matching (case-insensitive)
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("hello"))),
         "'hello' should match 'hello'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("HELLO"), To_String_Type ("hello"))),
         "'HELLO' should match 'hello' (case-insensitive)");

      --  Wildcard ?
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("h?llo"))),
         "'hello' should match 'h?llo'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hallo"), To_String_Type ("h?llo"))),
         "'hallo' should match 'h?llo'");

      --  Wildcard *
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("*"))),
         "'hello' should match '*'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("h*"))),
         "'hello' should match 'h*'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("*o"))),
         "'hello' should match '*o'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("h*o"))),
         "'hello' should match 'h*o'");
      Assert
        (Single_Results.Is_Success (Matches_Pattern (To_String_Type ("hello world"), To_String_Type ("hello*"))),
         "'hello world' should match 'hello*'");

      --  Non-matches
      Assert
        (Single_Results.Is_Failure (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("world"))),
         "'hello' should not match 'world'");
      Assert
        (Single_Results.Is_Failure (Matches_Pattern (To_String_Type ("hello"), To_String_Type ("h?o"))),
         "'hello' should not match 'h?o'");
   end Test_Matches_Pattern;

   --  Fixture: a value built from UTF-8 bytes, so every back end carries the
   --  same code points (KI-046 H).
   function From_Bytes (Raw : String) return String_Type is
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: the bytes must decode on every back end");
      return String_Types.Get_Value (Decoded);
   end From_Bytes;

   --  '?' is one code point, '*' any sequence of code points, on every back
   --  end (KI-046 H, 2026-11-18): U+00E9 is 2 bytes on standard and U+1F600
   --  is 4 bytes on standard and 2 UTF-16 units on wide_string.
   procedure Test_Matches_Pattern_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      E_Acute : constant String_Type := From_Bytes ([Character'Val (16#C3#), Character'Val (16#A9#)]);
      Smile   : constant String_Type :=
        From_Bytes ([Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#98#), Character'Val (16#80#)]);
      A_E_C   : constant String_Type :=
        From_Bytes ([Character'Val (16#61#), Character'Val (16#C3#), Character'Val (16#A9#), Character'Val (16#63#)]);
      A_S_C   : constant String_Type :=
        From_Bytes
          ([Character'Val (16#61#),
            Character'Val (16#F0#),
            Character'Val (16#9F#),
            Character'Val (16#98#),
            Character'Val (16#80#),
            Character'Val (16#63#)]);
      Q       : constant String_Type := To_String_Type ("?");
      QQ      : constant String_Type := To_String_Type ("??");
      A_Q_C   : constant String_Type := To_String_Type ("a?c");
      Star    : constant String_Type := To_String_Type ("*");
      A_Star  : constant String_Type := To_String_Type ("a*c");

      function Matches (Value, Pattern : String_Type) return Boolean
      is (Single_Results.Is_Success (Matches_Pattern (Value, Pattern)));
   begin
      Assert (Matches (E_Acute, Q), "U+00E9 must match '?'");
      Assert (Matches (Smile, Q), "U+1F600 must match '?'");
      Assert (not Matches (E_Acute, QQ), "U+00E9 is one code point: '??' must not match");
      Assert (not Matches (Smile, QQ), "U+1F600 is one code point: '??' must not match");
      Assert (Matches (A_E_C, A_Q_C), "'aéc' must match 'a?c'");
      Assert (Matches (A_S_C, A_Q_C), "'a' U+1F600 'c' must match 'a?c'");
      Assert (Matches (E_Acute, Star), "U+00E9 must match '*'");
      Assert (Matches (Smile, Star), "U+1F600 must match '*'");
      Assert (Matches (A_E_C, A_Star), "'aéc' must match 'a*c'");
      Assert (Matches (A_S_C, A_Star), "'a' U+1F600 'c' must match 'a*c'");
      Assert (Matches (E_Acute, E_Acute), "a literal U+00E9 must match itself");
      Assert (Matches (Smile, Smile), "a literal U+1F600 must match itself");
      Assert (not Matches (E_Acute, Smile), "U+00E9 must not match a literal U+1F600");
      Assert (not Matches (Smile, E_Acute), "U+1F600 must not match a literal U+00E9");
   end Test_Matches_Pattern_Code_Points;

   ---------------------------------------------------------------------------
   --  Test Case: Factory Functions
   ---------------------------------------------------------------------------
   type Factory_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Factory_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Factory_Test_Case);

   procedure Test_Make_Max_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Min_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Max_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Min_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Pattern_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Five_Max_Length_Validators_Independent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Factory_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validator Factory Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Factory_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Make_Max_Length'Access, AUnit.Format ("Make_Max_Length_Validator factory")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Make_Min_Length'Access, AUnit.Format ("Make_Min_Length_Validator factory")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Make_Pattern'Access, AUnit.Format ("Make_Pattern_Validator factory")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Max_Length_Validators'Access, AUnit.Format ("Multiple Max_Length validators")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Min_Length_Validators'Access, AUnit.Format ("Multiple Min_Length validators")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Pattern_Validators'Access, AUnit.Format ("Multiple Pattern validators")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Five_Max_Length_Validators_Independent'Access,
          AUnit.Format ("Five Max_Length validators stay independent (C6)")));
   end Register_Tests;

   procedure Test_Make_Max_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V : constant Parameterized_Validator := Make_Max_Length_Validator (10);
   begin
      Assert (Single_Results.Is_Success (Apply (V, To_String_Type ("hello"))), "'hello' should pass max 10");
      Assert
        (Single_Results.Is_Failure (Apply (V, To_String_Type ("hello world!"))), "'hello world!' should fail max 10");
   end Test_Make_Max_Length;

   procedure Test_Make_Min_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V : constant Parameterized_Validator := Make_Min_Length_Validator (5);
   begin
      Assert (Single_Results.Is_Success (Apply (V, To_String_Type ("hello"))), "'hello' should pass min 5");
      Assert (Single_Results.Is_Failure (Apply (V, To_String_Type ("hi"))), "'hi' should fail min 5");
   end Test_Make_Min_Length;

   procedure Test_Make_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V : constant Parameterized_Validator := Make_Pattern_Validator (To_String_Type ("*.txt"));
   begin
      Assert (Single_Results.Is_Success (Apply (V, To_String_Type ("file.txt"))), "'file.txt' should match '*.txt'");
      Assert
        (Single_Results.Is_Failure (Apply (V, To_String_Type ("file.doc"))), "'file.doc' should not match '*.txt'");
   end Test_Make_Pattern;

   procedure Test_Multiple_Max_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V2 : constant Parameterized_Validator := Make_Max_Length_Validator (20);
      V3 : constant Parameterized_Validator := Make_Max_Length_Validator (30);
      V4 : constant Parameterized_Validator := Make_Max_Length_Validator (40);
      V5 : constant Parameterized_Validator := Make_Max_Length_Validator (50);
   begin
      Assert (Single_Results.Is_Success (Apply (V2, To_String_Type ("short"))), "V2 should pass short string");
      Assert (Single_Results.Is_Success (Apply (V3, To_String_Type ("medium length"))), "V3 should pass medium string");
      Assert
        (Single_Results.Is_Success (Apply (V4, To_String_Type ("this is a longer string"))),
         "V4 should pass longer string");
      Assert
        (Single_Results.Is_Success (Apply (V5, To_String_Type ("this is an even longer test string here"))),
         "V5 should pass long string");
   end Test_Multiple_Max_Length_Validators;

   procedure Test_Multiple_Min_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V2 : constant Parameterized_Validator := Make_Min_Length_Validator (2);
      V3 : constant Parameterized_Validator := Make_Min_Length_Validator (3);
      V4 : constant Parameterized_Validator := Make_Min_Length_Validator (4);
      V5 : constant Parameterized_Validator := Make_Min_Length_Validator (1);
   begin
      Assert (Single_Results.Is_Success (Apply (V2, To_String_Type ("ab"))), "V2 should pass 2-char string");
      Assert (Single_Results.Is_Success (Apply (V3, To_String_Type ("abc"))), "V3 should pass 3-char string");
      Assert (Single_Results.Is_Success (Apply (V4, To_String_Type ("abcd"))), "V4 should pass 4-char string");
      Assert (Single_Results.Is_Success (Apply (V5, To_String_Type ("x"))), "V5 should pass 1-char string");
   end Test_Multiple_Min_Length_Validators;

   procedure Test_Multiple_Pattern_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V2 : constant Parameterized_Validator := Make_Pattern_Validator (To_String_Type ("*.doc"));
      V3 : constant Parameterized_Validator := Make_Pattern_Validator (To_String_Type ("*.pdf"));
      V4 : constant Parameterized_Validator := Make_Pattern_Validator (To_String_Type ("*.jpg"));
      V5 : constant Parameterized_Validator := Make_Pattern_Validator (To_String_Type ("*.png"));
   begin
      Assert (Single_Results.Is_Success (Apply (V2, To_String_Type ("file.doc"))), "V2 should match *.doc");
      Assert (Single_Results.Is_Success (Apply (V3, To_String_Type ("file.pdf"))), "V3 should match *.pdf");
      Assert (Single_Results.Is_Success (Apply (V4, To_String_Type ("file.jpg"))), "V4 should match *.jpg");
      Assert (Single_Results.Is_Success (Apply (V5, To_String_Type ("file.png"))), "V5 should match *.png");
   end Test_Multiple_Pattern_Validators;

   --  C6: a factory returns a validator that carries its own parameter, so
   --  creating many of them never rewrites an earlier one.
   procedure Test_Five_Max_Length_Validators_Independent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      V1 : constant Parameterized_Validator := Make_Max_Length_Validator (1);
      V2 : constant Parameterized_Validator := Make_Max_Length_Validator (2);
      V3 : constant Parameterized_Validator := Make_Max_Length_Validator (3);
      V4 : constant Parameterized_Validator := Make_Max_Length_Validator (4);
      V5 : constant Parameterized_Validator := Make_Max_Length_Validator (5);
   begin
      --  Each validator keeps the bound it was created with; creating the
      --  fifth must not rewrite the first.
      Assert (Single_Results.Is_Failure (Apply (V1, To_String_Type ("ab"))), "V1 keeps its bound 1");
      Assert (Single_Results.Is_Success (Apply (V2, To_String_Type ("ab"))), "V2 keeps its bound 2");
      Assert (Single_Results.Is_Success (Apply (V3, To_String_Type ("abc"))), "V3 keeps its bound 3");
      Assert (Single_Results.Is_Success (Apply (V4, To_String_Type ("abcd"))), "V4 keeps its bound 4");
      Assert (Single_Results.Is_Success (Apply (V5, To_String_Type ("abcde"))), "V5 keeps its bound 5");
      Assert (Single_Results.Is_Failure (Apply (V5, To_String_Type ("abcdef"))), "V5 rejects a 6-char value");
   end Test_Five_Max_Length_Validators_Independent;

   ---------------------------------------------------------------------------
   --  Application-defined conditions and effects (T8)
   --
   --  The obsolescent primitives (Get_Primary_Option_Name and
   --  Get_Referenced_Arguments) carry neutral defaults, so an application type
   --  that overrides neither still compiles and evaluates.  This section
   --  compiles only under that contract.
   ---------------------------------------------------------------------------

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;
   package Args renames Aclida.CLI.Arguments;

   --  An application condition that implements only the live contract.
   type Application_Condition is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Application_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is (True);

   overriding
   function To_String (Self : Application_Condition) return Aclida.UTF_8.UTF_8_String
   is ("application condition");

   --  An application effect that implements only the live contract.
   type Application_Effect is new Eff_If.Effect_Interface with null record;

   overriding
   function Evaluate
     (Self       : Application_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is (Validation_Success);

   overriding
   function To_String (Self : Application_Effect) return Aclida.UTF_8.UTF_8_String
   is ("application effect");

   function Always_Absent (Argument_Ref : Args.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return False;
   end Always_Absent;

   type Application_Interface_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Application_Interface_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Application_Interface_Test);

   procedure Test_Application_Condition_Compiles_And_Evaluates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Application_Effect_Compiles_And_Evaluates (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Application_Interface_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Application Interface Defaults Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Application_Interface_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Application_Condition_Compiles_And_Evaluates'Access,
          AUnit.Format ("Application condition compiles without obsolescent primitive (T8)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Application_Effect_Compiles_And_Evaluates'Access,
          AUnit.Format ("Application effect compiles without obsolescent primitive (T8)")));
   end Register_Tests;

   procedure Test_Application_Condition_Compiles_And_Evaluates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Condition  : constant Cond_If.Condition_Interface_Ref := new Application_Condition;
      Present_Fn : constant Cond_If.Argument_Present_Function := Always_Absent'Access;
   begin
      Assert (Condition.Evaluate (Present_Fn, null), "application condition evaluates");
      --  RRG-F1: the default derives from To_String, not the empty string,
      --  so a non-overriding application condition still names itself.
      Assert
        (Condition.Get_Primary_Option_Name = "application condition", "Get_Primary_Option_Name derives from To_String");
   end Test_Application_Condition_Compiles_And_Evaluates;

   procedure Test_Application_Effect_Compiles_And_Evaluates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Effect     : constant Eff_If.Effect_Interface_Ref := new Application_Effect;
      Present_Fn : constant Eff_If.Argument_Present_Function := Always_Absent'Access;
      Result     : constant Validation_Result := Effect.Evaluate (Present_Fn, null);
   begin
      Assert (Single_Results.Is_Success (Result), "application effect evaluates");
      Assert
        (Eff_If.Text_Vectors.Length (Effect.Get_Referenced_Arguments) = 0,
         "the obsolescent Get_Referenced_Arguments has a neutral default");
   end Test_Application_Effect_Compiles_And_Evaluates;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Result_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Chain_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new String_Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Factory_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Application_Interface_Test));
      return Result;
   end Suite;

end Aclida_Validation_Tests;
