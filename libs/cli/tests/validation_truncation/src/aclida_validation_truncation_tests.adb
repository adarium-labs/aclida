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

   type Sequence_Type is array (1 .. 3) of Natural;

   --  Number of validators run by the current test, and the order in which they ran.
   Runs  : Natural := 0;
   Trace : Sequence_Type := [others => 0];

   procedure Record_Step (Step : Positive) is
   begin
      Runs := Runs + 1;
      Trace (Runs) := Step;
   end Record_Step;

   function Step_One_Failing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      Record_Step (1);
      return Validation_Failure ("step one failure");
   end Step_One_Failing;

   function Step_Two_Failing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      Record_Step (2);
      return Validation_Failure ("step two failure");
   end Step_Two_Failing;

   function Step_Three_Failing (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      pragma Unreferenced (Value);
   begin
      Record_Step (3);
      return Validation_Failure ("step three failure");
   end Step_Three_Failing;

   procedure Test_Two_Failures_Are_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Failure_Is_Not_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Every_Validator_Runs_After_The_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);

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
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Every_Validator_Runs_After_The_Cut'Access, "every validator runs, also after the result is full");
   end Register_Tests;

   procedure Test_Two_Failures_Are_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.39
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
      --@covers llr_9_val.39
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

   procedure Test_Every_Validator_Runs_After_The_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.39
      pragma Unreferenced (T);
      Chain  : Validator_Chain := Create_Chain;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Runs  := 0;
      Trace := [others => 0];
      Add_String_Validator (Chain, Step_One_Failing'Access);
      Add_String_Validator (Chain, Step_Two_Failing'Access);
      Add_String_Validator (Chain, Step_Three_Failing'Access);

      Result := Validate_All (Chain, "value");

      Assert (Runs = 3, "the second and third validators run although the result is full");
      Assert (Trace = [1, 2, 3], "the validators run in chain order, the cut does not stop them");
      Assert (Error_Count (Result) = 1, "the result keeps one error");
      Assert
        (Aclida.Errors.Message (Get_Error (Result, 1)) = "step one failure",
         "the kept error is the first failure, the later ones are cut");
      Assert (Is_Truncated (Result), "the failures beyond the capacity are cut");
   end Test_Every_Validator_Runs_After_The_Cut;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Truncation_Test_Case));
      return Result;
   end Suite;

end Aclida_Validation_Truncation_Tests;
