-------------------------------------------------------------------------------
--  Aclida_Validation_Tests - Tests for Validation Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-006)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Validation;

package body Aclida_Validation_Tests is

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
   end Register_Tests;

   procedure Test_Validation_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Result : Validation_Result := Validation_Success;
   begin
      Assert (Single_Results.Is_Success (Result), "Validation_Success should create success result");
   end Test_Validation_Success;

   procedure Test_Validation_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Result : Validation_Result := Validation_Failure (To_String_Type ("Test error"));
   begin
      Assert (Single_Results.Is_Failure (Result), "Validation_Failure should create failure result");
   end Test_Validation_Failure;

   procedure Test_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Agg : Aggregate_Result := Create_Aggregate;
   begin
      Assert (Is_Valid (Agg), "Empty aggregate should be valid");
      Assert (not Has_Errors (Agg), "Empty aggregate should not have errors");
      Assert (Error_Count (Agg) = 0, "Empty aggregate should have 0 errors");
   end Test_Aggregate_Empty;

   procedure Test_Aggregate_Add_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Agg_Empty   : Aggregate_Result := Create_Aggregate;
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
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
   end Register_Tests;

   procedure Test_Empty_Chain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Assert (Validator_Count (Chain) = 0, "Empty chain should have 0 validators");
      Result := Validate_All (Chain, To_String_Type ("anything"));
      Assert (Is_Valid (Result), "Empty chain should validate anything");
   end Test_Empty_Chain;

   procedure Test_Single_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
      --  (covers inherited from the suite banner above; review)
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
      --  (covers inherited from the suite banner above; review)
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
   end Register_Tests;

   procedure Test_Not_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Not_Empty (To_String_Type ("hello"))), "'hello' should not be empty");
      Assert
        (Single_Results.Is_Success (Not_Empty (To_String_Type (" "))), "' ' should not be empty (whitespace counts)");
      Assert (Single_Results.Is_Failure (Not_Empty (Empty_String)), "'' should be empty");
   end Test_Not_Empty;

   procedure Test_Not_Blank (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
      --  (covers inherited from the suite banner above; review)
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
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Min_Length (To_String_Type ("hello"), 3)), "'hello' should pass min length 3");
      Assert
        (Single_Results.Is_Success (Min_Length (To_String_Type ("abc"), 3)), "'abc' should pass min length 3 (exact)");
      Assert (Single_Results.Is_Failure (Min_Length (To_String_Type ("ab"), 3)), "'ab' should fail min length 3");
   end Test_Min_Length;

   procedure Test_Alphanumeric_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Letters_Only (To_String_Type ("Hello"))), "'Hello' should be letters only");
      Assert
        (Single_Results.Is_Failure (Letters_Only (To_String_Type ("Hello1"))), "'Hello1' should fail (contains digit)");
   end Test_Letters_Only;

   procedure Test_Digits_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert (Single_Results.Is_Success (Digits_Only (To_String_Type ("12345"))), "'12345' should be digits only");
      Assert
        (Single_Results.Is_Failure (Digits_Only (To_String_Type ("123a5"))), "'123a5' should fail (contains letter)");
      Assert (Single_Results.Is_Failure (Digits_Only (To_String_Type ("12.34"))), "'12.34' should fail (contains dot)");
   end Test_Digits_Only;

   procedure Test_Matches_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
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
        (T,
         (Test_Multiple_Max_Length_Validators'Access,
          AUnit.Format ("Multiple Max_Length validators (slots 2-4 + fallback)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Min_Length_Validators'Access,
          AUnit.Format ("Multiple Min_Length validators (slots 2-4 + fallback)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Pattern_Validators'Access,
          AUnit.Format ("Multiple Pattern validators (slots 2-4 + fallback)")));
   end Register_Tests;

   procedure Test_Make_Max_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V : String_Validator_Function := Make_Max_Length_Validator (10);
   begin
      Assert (Single_Results.Is_Success (V.all (To_String_Type ("hello"))), "'hello' should pass max 10");
      Assert (Single_Results.Is_Failure (V.all (To_String_Type ("hello world!"))), "'hello world!' should fail max 10");
   end Test_Make_Max_Length;

   procedure Test_Make_Min_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V : String_Validator_Function := Make_Min_Length_Validator (5);
   begin
      Assert (Single_Results.Is_Success (V.all (To_String_Type ("hello"))), "'hello' should pass min 5");
      Assert (Single_Results.Is_Failure (V.all (To_String_Type ("hi"))), "'hi' should fail min 5");
   end Test_Make_Min_Length;

   procedure Test_Make_Pattern (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V : String_Validator_Function := Make_Pattern_Validator (To_String_Type ("*.txt"));
   begin
      Assert (Single_Results.Is_Success (V.all (To_String_Type ("file.txt"))), "'file.txt' should match '*.txt'");
      Assert (Single_Results.Is_Failure (V.all (To_String_Type ("file.doc"))), "'file.doc' should not match '*.txt'");
   end Test_Make_Pattern;

   procedure Test_Multiple_Max_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V2 : String_Validator_Function := Make_Max_Length_Validator (20);
      V3 : String_Validator_Function := Make_Max_Length_Validator (30);
      V4 : String_Validator_Function := Make_Max_Length_Validator (40);
      V5 : String_Validator_Function := Make_Max_Length_Validator (50);
   begin
      Assert (Single_Results.Is_Success (V2.all (To_String_Type ("short"))), "V2 should pass short string");
      Assert (Single_Results.Is_Success (V3.all (To_String_Type ("medium length"))), "V3 should pass medium string");
      Assert
        (Single_Results.Is_Success (V4.all (To_String_Type ("this is a longer string"))),
         "V4 should pass longer string");
      Assert
        (Single_Results.Is_Success (V5.all (To_String_Type ("this is an even longer test string here"))),
         "V5 (fallback) should pass long string");
   end Test_Multiple_Max_Length_Validators;

   procedure Test_Multiple_Min_Length_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V2 : String_Validator_Function := Make_Min_Length_Validator (2);
      V3 : String_Validator_Function := Make_Min_Length_Validator (3);
      V4 : String_Validator_Function := Make_Min_Length_Validator (4);
      V5 : String_Validator_Function := Make_Min_Length_Validator (1);
   begin
      Assert (Single_Results.Is_Success (V2.all (To_String_Type ("ab"))), "V2 should pass 2-char string");
      Assert (Single_Results.Is_Success (V3.all (To_String_Type ("abc"))), "V3 should pass 3-char string");
      Assert (Single_Results.Is_Success (V4.all (To_String_Type ("abcd"))), "V4 should pass 4-char string");
      Assert (Single_Results.Is_Success (V5.all (To_String_Type ("x"))), "V5 (fallback) should pass 1-char string");
   end Test_Multiple_Min_Length_Validators;

   procedure Test_Multiple_Pattern_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      V2 : String_Validator_Function := Make_Pattern_Validator (To_String_Type ("*.doc"));
      V3 : String_Validator_Function := Make_Pattern_Validator (To_String_Type ("*.pdf"));
      V4 : String_Validator_Function := Make_Pattern_Validator (To_String_Type ("*.jpg"));
      V5 : String_Validator_Function := Make_Pattern_Validator (To_String_Type ("*.png"));
   begin
      Assert (Single_Results.Is_Success (V2.all (To_String_Type ("file.doc"))), "V2 should match *.doc");
      Assert (Single_Results.Is_Success (V3.all (To_String_Type ("file.pdf"))), "V3 should match *.pdf");
      Assert (Single_Results.Is_Success (V4.all (To_String_Type ("file.jpg"))), "V4 should match *.jpg");
      Assert (Single_Results.Is_Success (V5.all (To_String_Type ("file.png"))), "V5 (fallback) should match *.png");
   end Test_Multiple_Pattern_Validators;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Result_Test_Case);
      Result.Add_Test (new Chain_Test_Case);
      Result.Add_Test (new String_Validator_Test_Case);
      Result.Add_Test (new Factory_Test_Case);
      return Result;
   end Suite;

end Aclida_Validation_Tests;
