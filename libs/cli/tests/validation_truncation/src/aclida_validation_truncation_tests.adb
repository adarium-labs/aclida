-------------------------------------------------------------------------------
--  Aclida_Validation_Truncation_Tests - Validate_All on a result that holds one error (A-U5b-53-15)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Validation;
with Aclida.Errors;
with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Validation_Truncation_Tests is

   use Aclida.CLI.Validation;

   type Truncation_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Truncation_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Truncation_Test_Case);

   function First_Failing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Validation_Failure ("first failure");
   end First_Failing;

   function Second_Failing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Validation_Failure ("second failure");
   end Second_Failing;

   function Passing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Validation_Success;
   end Passing;

   procedure Test_Two_Failures_Are_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Failure_Is_Not_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Truncation_Test_Case) return AUnit.Message_String
   is (AUnit.Format ("Validate_All with a capacity of one error"));

   overriding
   procedure Register_Tests (T : in out Truncation_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Two_Failures_Are_Cut'Access, "two failing validators fill the result and the second is cut");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_One_Failure_Is_Not_Cut'Access, "one failing validator among two keeps one error, not cut");
   end Register_Tests;

   procedure Test_Two_Failures_Are_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the collection cap of Validate_All is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Add_String_Validator (Chain, First_Failing'Access);
      Add_String_Validator (Chain, Second_Failing'Access);

      Result := Validate_All (Chain, "value");

      Assert (Error_Count (Result) = 1, "the result keeps one error");
      Assert
        (Aclida.Errors.Message (Get_Error (Result, 1)) = "first failure",
         "the kept error is the first failure, in chain order");
      Assert (Is_Truncated (Result), "the second failure is cut and the cut is observable");
   end Test_Two_Failures_Are_Cut;

   procedure Test_One_Failure_Is_Not_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the collection cap of Validate_All is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Add_String_Validator (Chain, Passing'Access);
      Add_String_Validator (Chain, Second_Failing'Access);

      Result := Validate_All (Chain, "value");

      Assert (Error_Count (Result) = 1, "the result keeps the one failure");
      Assert (Aclida.Errors.Message (Get_Error (Result, 1)) = "second failure", "the kept error is the failure");
      Assert (not Is_Truncated (Result), "nothing is cut when the result is not full");
   end Test_One_Failure_Is_Not_Cut;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Truncation_Test_Case));
      return Result;
   end Suite;

end Aclida_Validation_Truncation_Tests;
