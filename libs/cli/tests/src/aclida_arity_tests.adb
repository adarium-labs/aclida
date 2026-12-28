-------------------------------------------------------------------------------
--  Aclida_Arity_Tests - Tests for Value Arity and Delimiter Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-014) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)

with Ada.Assertions;
with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arity; use Aclida.CLI.Arity;
with Aclida.CLI.Validation;
with Aclida.UTF_8.Substitution;
with Aclida.CLI.I18n;

package body Aclida_Arity_Tests is

   ---------------------------------------------------------------------------
   --  Test adapters: the arity API reads and takes UTF-8 text (A-U5e-7.2);
   --  these read and build the String_Type texts the tests compare with.
   --  Test-only, one line each, at the call.
   ---------------------------------------------------------------------------

   function Is_Valid (Result : Arity_Result) return Boolean
   is (Is_Valid_Of (Result));

   function Error_Message (Result : Arity_Result) return String_Type
   is (To_String_Type (Error_Message_Of (Result)));

   function Get_Value (List : Value_List; Index : Positive) return String_Type
   is (To_String_Type (Aclida.CLI.Arity.Get_Value (List, Index)));

   function Describe_Arity (Spec : Arity) return String_Type
   is (To_String_Type (Aclida.CLI.Arity.Describe_Arity (Spec)));

   function Split_By_Delimiter (Input : String_Type; Spec : Delimiter_Spec) return Value_List
   is (Aclida.CLI.Arity.Split_By_Delimiter (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Input)), Spec));

   ---------------------------------------------------------------------------
   --  Test Case: Arity Constructors
   ---------------------------------------------------------------------------
   type Constructor_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constructor_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Constructor_Test_Case);

   procedure Test_Exactly_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Least_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Most_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Convenience_Constructors (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Constructor_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Constructor Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Constructor_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_Constructor'Access, AUnit.Format ("Exactly(N) constructor")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_Constructor'Access, AUnit.Format ("At_Least(N) constructor")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Most_Constructor'Access, AUnit.Format ("At_Most(N) constructor")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Constructor'Access, AUnit.Format ("In_Range(Min, Max) constructor")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Convenience_Constructors'Access, AUnit.Format ("Convenience constructors")));
   end Register_Tests;

   procedure Test_Exactly_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      A : constant Arity := Exactly (3);
   begin
      Assert (A.Kind = Exactly_N, "Kind should be Exactly_N");
      Assert (A.Exact_Count = 3, "Exact_Count should be 3");
   end Test_Exactly_Constructor;

   procedure Test_At_Least_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      A : constant Arity := At_Least (2);
   begin
      Assert (A.Kind = At_Least_N, "Kind should be At_Least_N");
      Assert (A.Min_Count = 2, "Min_Count should be 2");
   end Test_At_Least_Constructor;

   procedure Test_At_Most_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      A : constant Arity := At_Most (5);
   begin
      Assert (A.Kind = At_Most_N, "Kind should be At_Most_N");
      Assert (A.Max_Count = 5, "Max_Count should be 5");
   end Test_At_Most_Constructor;

   procedure Test_Range_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      A : constant Arity := In_Range (1, 4);
   begin
      Assert (A.Kind = Range_N_M, "Kind should be Range_N_M");
      Assert (A.Range_Min = 1, "Range_Min should be 1");
      Assert (A.Range_Max = 4, "Range_Max should be 4");
   end Test_Range_Constructor;

   procedure Test_Convenience_Constructors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
   begin
      Assert (Optional.Kind = Zero_Or_One, "Optional should be Zero_Or_One");
      --  Required and One_Plus are inherited by Option_Arity (ADR-0031 §1):
      --  a selected component of the bare call is ambiguous, hence Arity'(...)
      --  (FUNC-PARSE-024).
      Assert (Arity'(Required).Kind = Exactly_N, "Required should be Exactly_N");
      Assert (Arity'(Required).Exact_Count = 1, "Required exact count should be 1");
      Assert (Any_Count.Kind = Zero_Or_More, "Any_Count should be Zero_Or_More");
      Assert (Arity'(One_Plus).Kind = One_Or_More, "One_Plus should be One_Or_More");
   end Test_Convenience_Constructors;

   ---------------------------------------------------------------------------
   --  Test Case: Arity Validation - Exactly N
   ---------------------------------------------------------------------------
   type Exactly_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Exactly_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Exactly_Test_Case);

   procedure Test_Exactly_Match (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exactly_Too_Few (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exactly_Too_Many (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Exactly_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Validation: Exactly N");
   end Name;

   overriding
   procedure Register_Tests (T : in out Exactly_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_Match'Access, AUnit.Format ("Exactly(2) accepts 2 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_Too_Few'Access, AUnit.Format ("Exactly(2) rejects 1 value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_Too_Many'Access, AUnit.Format ("Exactly(2) rejects 3 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Exactly_One'Access, AUnit.Format ("Exactly(1) error message")));
   end Register_Tests;

   procedure Test_Exactly_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 2);
   begin
      Assert (Is_Valid (Result), "Exactly(2) should accept 2 values");
   end Test_Exactly_Match;

   procedure Test_Exactly_Too_Few (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (not Is_Valid (Result), "Exactly(2) should reject 1 value");
      Assert (Index (Error_Message (Result), String'("exactly 2")) > 0, "Error should mention 'exactly 2'");
      Assert (Index (Error_Message (Result), String'("got 1")) > 0, "Error should mention 'got 1'");
   end Test_Exactly_Too_Few;

   procedure Test_Exactly_Too_Many (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (not Is_Valid (Result), "Exactly(2) should reject 3 values");
      Assert (Index (Error_Message (Result), String'("got 3")) > 0, "Error should mention 'got 3'");
   end Test_Exactly_Too_Many;

   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (1);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Is_Valid (Result), "Exactly(1) should reject 0 values");
      Assert
        (Index (Error_Message (Result), String'("exactly 1 value")) > 0,
         "Error should mention 'exactly 1 value' (singular)");
   end Test_Exactly_One;

   ---------------------------------------------------------------------------
   --  Test Case: Arity Validation - At Least N
   ---------------------------------------------------------------------------
   type At_Least_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : At_Least_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out At_Least_Test_Case);

   procedure Test_At_Least_Minimum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Least_Above_Min (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Least_Below_Min (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : At_Least_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Validation: At Least N");
   end Name;

   overriding
   procedure Register_Tests (T : in out At_Least_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_Minimum'Access, AUnit.Format ("At_Least(2) accepts 2 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_Above_Min'Access, AUnit.Format ("At_Least(2) accepts 5 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_Below_Min'Access, AUnit.Format ("At_Least(2) rejects 1 value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Least_One'Access, AUnit.Format ("At_Least(1) error message")));
   end Register_Tests;

   procedure Test_At_Least_Minimum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 2);
   begin
      Assert (Is_Valid (Result), "At_Least(2) should accept 2 values");
   end Test_At_Least_Minimum;

   procedure Test_At_Least_Above_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (Is_Valid (Result), "At_Least(2) should accept 5 values");
   end Test_At_Least_Above_Min;

   procedure Test_At_Least_Below_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (not Is_Valid (Result), "At_Least(2) should reject 1 value");
      Assert (Index (Error_Message (Result), String'("at least 2")) > 0, "Error should mention 'at least 2'");
   end Test_At_Least_Below_Min;

   procedure Test_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (1);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Is_Valid (Result), "At_Least(1) should reject 0 values");
      Assert
        (Index (Error_Message (Result), String'("at least 1 value")) > 0, "Error should mention 'at least 1 value'");
   end Test_At_Least_One;

   ---------------------------------------------------------------------------
   --  Test Case: Arity Validation - At Most N
   ---------------------------------------------------------------------------
   type At_Most_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : At_Most_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out At_Most_Test_Case);

   procedure Test_At_Most_Maximum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Most_Below_Max (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Most_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_At_Most_Exceeded (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : At_Most_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Validation: At Most N");
   end Name;

   overriding
   procedure Register_Tests (T : in out At_Most_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Most_Maximum'Access, AUnit.Format ("At_Most(3) accepts 3 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Most_Below_Max'Access, AUnit.Format ("At_Most(3) accepts 1 value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Most_Zero'Access, AUnit.Format ("At_Most(0) accepts 0 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_At_Most_Exceeded'Access, AUnit.Format ("At_Most(3) rejects 5 values")));
   end Register_Tests;

   procedure Test_At_Most_Maximum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (Is_Valid (Result), "At_Most(3) should accept 3 values");
   end Test_At_Most_Maximum;

   procedure Test_At_Most_Below_Max (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (Is_Valid (Result), "At_Most(3) should accept 1 value");
   end Test_At_Most_Below_Max;

   procedure Test_At_Most_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (0);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (Is_Valid (Result), "At_Most(0) should accept 0 values");
   end Test_At_Most_Zero;

   procedure Test_At_Most_Exceeded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (not Is_Valid (Result), "At_Most(3) should reject 5 values");
      Assert (Index (Error_Message (Result), String'("at most 3")) > 0, "Error should mention 'at most 3'");
      Assert (Index (Error_Message (Result), String'("got 5")) > 0, "Error should mention 'got 5'");
   end Test_At_Most_Exceeded;

   ---------------------------------------------------------------------------
   --  Test Case: Arity Validation - Range N..M
   ---------------------------------------------------------------------------
   type Range_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Range_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Range_Test_Case);

   procedure Test_Range_Within (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_At_Min (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_At_Max (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Below (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Above (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Range_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Validation: Range N..M");
   end Name;

   overriding
   procedure Register_Tests (T : in out Range_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_Within'Access, AUnit.Format ("Range(1,5) accepts 3 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_At_Min'Access, AUnit.Format ("Range(1,5) accepts 1 value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_At_Max'Access, AUnit.Format ("Range(1,5) accepts 5 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_Below'Access, AUnit.Format ("Range(2,5) rejects 0 values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Range_Above'Access, AUnit.Format ("Range(1,5) rejects 7 values")));
   end Register_Tests;

   procedure Test_Range_Within (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (Is_Valid (Result), "Range(1,5) should accept 3 values");
   end Test_Range_Within;

   procedure Test_Range_At_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (Is_Valid (Result), "Range(1,5) should accept 1 value");
   end Test_Range_At_Min;

   procedure Test_Range_At_Max (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (Is_Valid (Result), "Range(1,5) should accept 5 values");
   end Test_Range_At_Max;

   procedure Test_Range_Below (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (2, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Is_Valid (Result), "Range(2,5) should reject 0 values");
      Assert (Index (Error_Message (Result), String'("2 to 5")) > 0, "Error should mention '2 to 5'");
   end Test_Range_Below;

   procedure Test_Range_Above (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 7);
   begin
      Assert (not Is_Valid (Result), "Range(1,5) should reject 7 values");
   end Test_Range_Above;

   ---------------------------------------------------------------------------
   --  Test Case: Arity Helper Functions
   ---------------------------------------------------------------------------
   type Helper_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Helper_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Helper_Test_Case);

   procedure Test_Minimum_Required (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Maximum_Allowed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Describe_Arity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Satisfies_Arity (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Helper_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Helper Function Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Helper_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Minimum_Required'Access, AUnit.Format ("Minimum_Required for various arities")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Maximum_Allowed'Access, AUnit.Format ("Maximum_Allowed for various arities")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Describe_Arity'Access, AUnit.Format ("Describe_Arity human-readable output")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Satisfies_Arity'Access, AUnit.Format ("Satisfies_Arity boolean check")));
   end Register_Tests;

   --  The query tests below qualify the inherited constructors with
   --  Arity'(...): Option_Arity inherits every constructor and query
   --  (ADR-0031 §1, FUNC-PARSE-024), so Minimum_Required (Exactly (3)) is
   --  ambiguous between the Arity and the Option_Arity chains.
   procedure Test_Minimum_Required (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
   begin
      Assert (Minimum_Required (Arity'(Exactly (3))) = 3, "Exactly(3) min = 3");
      Assert (Minimum_Required (Arity'(At_Least (2))) = 2, "At_Least(2) min = 2");
      Assert (Minimum_Required (At_Most (5)) = 0, "At_Most(5) min = 0");
      Assert (Minimum_Required (Arity'(In_Range (1, 4))) = 1, "Range(1,4) min = 1");
      Assert (Minimum_Required (Optional) = 0, "Optional min = 0");
      Assert (Minimum_Required (Any_Count) = 0, "Any_Count min = 0");
      Assert (Minimum_Required (Arity'(One_Plus)) = 1, "One_Plus min = 1");
   end Test_Minimum_Required;

   procedure Test_Maximum_Allowed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
   begin
      Assert (Maximum_Allowed (Arity'(Exactly (3))) = 3, "Exactly(3) max = 3");
      Assert (Maximum_Allowed (Arity'(At_Least (2))) = Natural'Last, "At_Least unbounded");
      Assert (Maximum_Allowed (At_Most (5)) = 5, "At_Most(5) max = 5");
      Assert (Maximum_Allowed (Arity'(In_Range (1, 4))) = 4, "Range(1,4) max = 4");
      Assert (Maximum_Allowed (Optional) = 1, "Optional max = 1");
      Assert (Maximum_Allowed (Any_Count) = Natural'Last, "Any_Count unbounded");
      Assert (Maximum_Allowed (Arity'(One_Plus)) = Natural'Last, "One_Plus unbounded");
   end Test_Maximum_Allowed;

   procedure Test_Describe_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
   begin
      Assert (As_UTF_8 (Describe_Arity (Arity'(Exactly (1)))) = "exactly 1", "Exactly(1) description");
      Assert (As_UTF_8 (Describe_Arity (Arity'(Exactly (3)))) = "exactly 3", "Exactly(3) description");
      Assert (As_UTF_8 (Describe_Arity (Arity'(At_Least (2)))) = "at least 2", "At_Least(2) description");
      Assert (As_UTF_8 (Describe_Arity (At_Most (5))) = "at most 5", "At_Most(5) description");
      Assert (As_UTF_8 (Describe_Arity (Arity'(In_Range (1, 4)))) = "1 to 4", "Range description");
      Assert (As_UTF_8 (Describe_Arity (Optional)) = "0 or 1", "Optional description");
      Assert (As_UTF_8 (Describe_Arity (Any_Count)) = "any number", "Any_Count description");
      Assert (As_UTF_8 (Describe_Arity (Arity'(One_Plus))) = "1 or more", "One_Plus description");
   end Test_Describe_Arity;

   procedure Test_Satisfies_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
   begin
      Assert (Satisfies_Arity (Arity'(Exactly (2)), 2), "Exactly(2) satisfied by 2");
      Assert (not Satisfies_Arity (Arity'(Exactly (2)), 3), "Exactly(2) not by 3");
      Assert (Satisfies_Arity (Any_Count, 100), "Any_Count satisfied by 100");
      Assert (Satisfies_Arity (Arity'(One_Plus), 1), "One_Plus satisfied by 1");
      Assert (not Satisfies_Arity (Arity'(One_Plus), 0), "One_Plus not by 0");
   end Test_Satisfies_Arity;

   ---------------------------------------------------------------------------
   --  Test Case: Delimiter Parsing
   ---------------------------------------------------------------------------
   type Delimiter_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Delimiter_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Delimiter_Test_Case);

   procedure Test_Comma_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Colon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Semicolon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pipe_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Segments (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Raw_Counts_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Split_Capacity_Minus_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Split_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Split_Capacity_Plus_One (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Delimiter_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Delimiter Parsing Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Delimiter_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Comma_Delimiter'Access, AUnit.Format ("Split by comma")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Colon_Delimiter'Access, AUnit.Format ("Split by colon")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Semicolon_Delimiter'Access, AUnit.Format ("Split by semicolon")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Pipe_Delimiter'Access, AUnit.Format ("Split by pipe")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Custom_Delimiter'Access, AUnit.Format ("Split by custom character")));
      AUnit.Test_Cases.Add_Routine (T, (Test_No_Delimiter'Access, AUnit.Format ("No delimiter returns single value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Segments'Access, AUnit.Format ("Handle empty segments")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Input'Access, AUnit.Format ("Empty input is one empty value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Empty_Raw_Counts_One_Value'Access, AUnit.Format ("Empty raw value counts as one value (030)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Split_Capacity_Minus_One'Access, AUnit.Format ("Split: Max_Values - 1 fields are kept")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Split_Capacity'Access, AUnit.Format ("Split: Max_Values fields are kept")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Split_Capacity_Plus_One'Access, AUnit.Format ("Split: Max_Values + 1 fields are reported truncated")));
   end Register_Tests;

   --  Count comma-separated fields, "a,a,...,a".
   function Fields (Count : Positive) return String_Type
   is (To_String_Type ("a" & Ada.Strings.Fixed."*" (Count - 1, ",a")));

   procedure Test_Split_Capacity_Minus_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (Fields (Max_Values - 1), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = Max_Values - 1, "every field is kept");
      Assert (not Truncated_Of (Result), "nothing is truncated");
   end Test_Split_Capacity_Minus_One;

   procedure Test_Split_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (Fields (Max_Values), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = Max_Values, "every field is kept");
      Assert (not Truncated_Of (Result), "nothing is truncated");
   end Test_Split_Capacity;

   procedure Test_Split_Capacity_Plus_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (Fields (Max_Values + 1), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = Max_Values, "the first Max_Values fields are kept");
      Assert (Truncated_Of (Result), "the loss is reported");
   end Test_Split_Capacity_Plus_One;

   procedure Test_Comma_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a.txt,b.txt,c.txt"), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 values");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "a.txt", "First = a.txt");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "b.txt", "Second = b.txt");
      Assert (To_Latin_1 (Get_Value (Result, 3)) = "c.txt", "Third = c.txt");
   end Test_Comma_Delimiter;

   procedure Test_Colon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Result : constant Value_List :=
        Split_By_Delimiter (To_String_Type ("/usr/bin:/bin:/usr/local/bin"), Colon_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 paths");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "/usr/bin", "First path");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "/bin", "Second path");
   end Test_Colon_Delimiter;

   procedure Test_Semicolon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("red;green;blue"), Semi_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 colors");
   end Test_Semicolon_Delimiter;

   procedure Test_Pipe_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("opt1|opt2"), Pipe_Delimiter);
   begin
      Assert (Value_Count (Result) = 2, "Should have 2 options");
   end Test_Pipe_Delimiter;

   procedure Test_Custom_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Custom : constant Delimiter_Spec := Custom_Delimiter ('#');
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a#b#c#d"), Custom);
   begin
      Assert (Value_Count (Result) = 4, "Should have 4 values");
      Assert (To_Latin_1 (Get_Value (Result, 4)) = "d", "Fourth = d");
   end Test_Custom_Delimiter;

   procedure Test_No_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: No_Split keeps the word whole; llr_8_parse.18 is about splitting a delimited option
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("single,value"), No_Split);
   begin
      Assert (Value_Count (Result) = 1, "Should have 1 value (no splitting)");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "single,value", "Keep original");
   end Test_No_Delimiter;

   procedure Test_Empty_Segments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a,,b"), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 values including empty");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "", "Middle is empty");
   end Test_Empty_Segments;

   procedure Test_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.49
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (Empty_String, Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 1, "Empty input produces one empty value");
      Assert (not Is_Empty (Result), "one empty value is still a value");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "", "The single value is empty");
   end Test_Empty_Input;

   --  llr_8_parse.49: an empty raw value counts toward the arity as ONE empty
   --  value (splitting "" into one empty value for a delimited option), and
   --  its acceptability is decided by the argument's conversion/validators.
   procedure Test_Empty_Raw_Counts_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.49
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result := Parse_And_Validate ("", Comma_Delimiter, One_Plus, Values);
      Assert
        (Value_Count (Values) = 1,
         "llr_8_parse.49: an empty raw value SHALL split to one empty value, got" & Value_Count (Values)'Image);
      Assert (To_Latin_1 (Get_Value (Values, 1)) = "", "llr_8_parse.49: the single value SHALL be empty");
      Assert (Is_Valid (Result), "llr_8_parse.49: one empty value SHALL satisfy a One_Or_More arity");
   end Test_Empty_Raw_Counts_One_Value;

   ---------------------------------------------------------------------------
   --  Test Case: Combined Delimiter + Arity
   ---------------------------------------------------------------------------
   type Combined_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Combined_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Combined_Test_Case);

   procedure Test_Parse_And_Validate_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_And_Validate_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Value_List_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integration_With_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Combined_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Combined Delimiter + Arity Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Combined_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_And_Validate_Success'Access, AUnit.Format ("Parse and validate succeeds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_And_Validate_Failure'Access, AUnit.Format ("Parse and validate fails with error")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Value_List_Validation'Access, AUnit.Format ("Validate value list directly")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Integration_With_Validation'Access, AUnit.Format ("Integration with validation framework")));
   end Register_Tests;

   procedure Test_Parse_And_Validate_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16 llr_8_parse.18
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result :=
        Parse_And_Validate
          (Input      => "file1.txt,file2.txt,file3.txt",
           Delim      => Comma_Delimiter,
           Arity_Spec => In_Range (1, 5),
           Values     => Values);
      Assert (Is_Valid (Result), "Should validate successfully");
      Assert (Value_Count (Values) = 3, "Should have 3 files");
   end Test_Parse_And_Validate_Success;

   procedure Test_Parse_And_Validate_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16 llr_8_parse.18
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result :=
        Parse_And_Validate
          (Input => "a,b,c,d,e,f", Delim => Comma_Delimiter, Arity_Spec => At_Most (3), Values => Values);
      Assert (not Is_Valid (Result), "Should fail validation");
      Assert (Index (Error_Message (Result), To_String_Type ("at most 3")) > 0, "Error should mention limit");
   end Test_Parse_And_Validate_Failure;

   procedure Test_Value_List_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Values : Value_List := Empty_Value_List;
      Result : Arity_Result;
   begin
      Append (Values, ("item1"));
      Append (Values, ("item2"));
      Result := Validate_Value_List (Values, Exactly (2));
      Assert (Is_Valid (Result), "List with 2 items should match Exactly(2)");

      Result := Validate_Value_List (Values, Exactly (3));
      Assert (not Is_Valid (Result), "List with 2 items should fail Exactly(3)");
   end Test_Value_List_Validation;

   procedure Test_Integration_With_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the arity/validation-result bridge is not cited by a test-verified LLR
      pragma Unreferenced (T);
      use Aclida.CLI.Validation;
      Arity_Res : constant Arity_Result := Validate_Arity (Arity'(At_Least (3)), 1);
      Val_Res   : Validation_Result;
      Aggregate : Aggregate_Result := Create_Aggregate;
   begin
      --  Convert to validation result
      Val_Res := To_Validation_Result (Arity_Res);
      Assert (Single_Results.Is_Failure (Val_Res), "Should convert to failure result");

      --  Add to aggregate
      Add_Arity_Result (Aggregate, Arity_Res);
      Assert (Has_Errors (Aggregate), "Aggregate should have error");
      Assert (Error_Count (Aggregate) = 1, "Should have 1 error");
   end Test_Integration_With_Validation;

   ---------------------------------------------------------------------------
   --  Test Case: Option_Arity (ADR-0031 §1, FUNC-PARSE-024 amended)
   ---------------------------------------------------------------------------
   --  Option_Arity is declared after the queries, so every constructor and
   --  query is inherited; its predicate rejects a minimum of 0.  The
   --  positional-only Optional / Any_Count / At_Most are abstract for it:
   --  passing them where an Option_Arity is expected does not compile, which
   --  cannot be asserted by a run-time test (see aclida_option_arity_tests,
   --  AC2).

   type Option_Arity_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Option_Arity_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Option_Arity_Test_Case);

   procedure Test_Option_Arity_Inherited_Constructors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Arity_Inherited_Queries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Arity_Predicate_Rejects_Minimum_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Arity_Positional_Arity_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Word_Capture_Mode_Literals (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Option_Arity_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option_Arity Tests (FUNC-PARSE-024)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Option_Arity_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Arity_Inherited_Constructors'Access,
          AUnit.Format ("Option_Arity: inherited constructors written without qualification")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Arity_Inherited_Queries'Access,
          AUnit.Format ("Option_Arity: inherited queries apply without conversion")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Arity_Predicate_Rejects_Minimum_Zero'Access,
          AUnit.Format ("Option_Arity: the predicate rejects a minimum of 0")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Arity_Positional_Arity_Unchanged'Access,
          AUnit.Format ("Arity keeps accepting Optional / Any_Count / At_Most")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Word_Capture_Mode_Literals'Access, AUnit.Format ("Word_Capture_Mode: One_Word, Variadic")));
   end Register_Tests;

   --  Converts an Arity to an Option_Arity at run time (the predicate is
   --  checked on the conversion; a parameter keeps the check dynamic).
   function To_Option_Arity (Spec : Arity) return Option_Arity
   is (Option_Arity (Spec));

   --  True when converting Spec to an Option_Arity fails the predicate.
   function Fails_Option_Predicate (Spec : Arity) return Boolean is
   begin
      declare
         Converted : constant Option_Arity := To_Option_Arity (Spec);
         pragma Unreferenced (Converted);
      begin
         return False;
      end;
   exception
      when Ada.Assertions.Assertion_Error =>
         return True;
   end Fails_Option_Predicate;

   --  AC12: Exactly (2), At_Least (1), One_Plus, In_Range (2, 4) and Required
   --  are accepted as option arities, written without a type qualification.
   --  @relation(FUNC-PARSE-024)
   procedure Test_Option_Arity_Inherited_Constructors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.30
      pragma Unreferenced (T);
      Two      : constant Option_Arity := Exactly (2);
      One_Up   : constant Option_Arity := At_Least (1);
      Plus     : constant Option_Arity := One_Plus;
      Two_Four : constant Option_Arity := In_Range (2, 4);
      Req      : constant Option_Arity := Required;
   begin
      Assert (Two.Kind = Exactly_N and then Two.Exact_Count = 2, "Exactly (2) as an Option_Arity");
      Assert (One_Up.Kind = At_Least_N and then One_Up.Min_Count = 1, "At_Least (1) as an Option_Arity");
      Assert (Plus.Kind = One_Or_More, "One_Plus as an Option_Arity");
      Assert
        (Two_Four.Kind = Range_N_M and then Two_Four.Range_Min = 2 and then Two_Four.Range_Max = 4,
         "In_Range (2, 4) as an Option_Arity");
      Assert (Req.Kind = Exactly_N and then Req.Exact_Count = 1, "Required as an Option_Arity (exactly 1)");
   end Test_Option_Arity_Inherited_Constructors;

   --  Every query is inherited: no Arity (...) conversion is needed.
   --  @relation(FUNC-PARSE-024)
   procedure Test_Option_Arity_Inherited_Queries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.30
      pragma Unreferenced (T);
      Two_Four : constant Option_Arity := In_Range (2, 4);
      Plus     : constant Option_Arity := One_Plus;
   begin
      Assert (Minimum_Required (Two_Four) = 2, "inherited Minimum_Required");
      Assert (Maximum_Allowed (Two_Four) = 4, "inherited Maximum_Allowed");
      Assert (Maximum_Allowed (Plus) = Natural'Last, "inherited Maximum_Allowed, unbounded");
      Assert (Satisfies_Arity (Two_Four, 3), "inherited Satisfies_Arity (3 in 2..4)");
      Assert (not Satisfies_Arity (Two_Four, 5), "inherited Satisfies_Arity (5 not in 2..4)");
      Assert (not Is_Valid (Validate_Arity (Two_Four, 1)), "inherited Validate_Arity rejects 1 value");
      Assert (As_UTF_8 (Describe_Arity (Arity (Two_Four))) = "2 to 4", "inherited Describe_Arity");
   end Test_Option_Arity_Inherited_Queries;

   --  AC2 (second sentence): an option arity whose minimum is 0 fails the
   --  Option_Arity predicate when it is created or converted.
   --  @relation(FUNC-PARSE-024)
   procedure Test_Option_Arity_Predicate_Rejects_Minimum_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.30
      pragma Unreferenced (T);
   begin
      Assert (Fails_Option_Predicate (In_Range (0, 2)), "In_Range (0, 2) as an Option_Arity fails the predicate");
      Assert (Fails_Option_Predicate (Optional), "Option_Arity (Arity'(Optional)) fails the predicate");
      Assert (Fails_Option_Predicate (Any_Count), "Option_Arity (Arity'(Any_Count)) fails the predicate");
      Assert (Fails_Option_Predicate (At_Most (3)), "Option_Arity (Arity'(At_Most (3))) fails the predicate");
      Assert (not Fails_Option_Predicate (Exactly (1)), "Exactly (1) satisfies the predicate");
      Assert (not Fails_Option_Predicate (In_Range (1, 3)), "In_Range (1, 3) satisfies the predicate");
   end Test_Option_Arity_Predicate_Rejects_Minimum_Zero;

   --  Positional arities keep the Arity type and its full constructor set.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-014)
   procedure Test_Option_Arity_Positional_Arity_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.16
      pragma Unreferenced (T);
      Opt  : constant Arity := Optional;
      Any  : constant Arity := Any_Count;
      Most : constant Arity := At_Most (2);
   begin
      Assert (Minimum_Required (Opt) = 0 and then Maximum_Allowed (Opt) = 1, "Optional stays 0..1");
      Assert (Minimum_Required (Any) = 0, "Any_Count stays 0..unbounded");
      Assert (Maximum_Allowed (Most) = 2, "At_Most (2) stays 0..2");
   end Test_Option_Arity_Positional_Arity_Unchanged;

   --  @relation(FUNC-PARSE-015)
   procedure Test_Word_Capture_Mode_Literals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: checks the enumeration literals only; llr_8_parse.17's option declaration is not run
      pragma Unreferenced (T);
   begin
      Assert (Word_Capture_Mode'First = One_Word, "One_Word is the first (default) mode");
      Assert (Word_Capture_Mode'Last = Variadic, "Variadic is the opt-in mode");
      Assert (Word_Capture_Mode'Pos (Variadic) = 1, "two modes only");
   end Test_Word_Capture_Mode_Literals;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Test Case: non-ASCII values (UTF-8 values, truncation at Max_Values)
   ---------------------------------------------------------------------------
   type UTF_8_Values_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : UTF_8_Values_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out UTF_8_Values_Test_Case);

   procedure Test_Non_ASCII_Values_Truncated_At_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : UTF_8_Values_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity UTF-8 Value Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out UTF_8_Values_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Values_Truncated_At_Capacity'Access,
          AUnit.Format ("257 two-octet values keep 256 as UTF-8 and report the truncation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Error_Message'Access, AUnit.Format ("a host message with octets C3 A9 is kept")));
   end Register_Tests;

   procedure Test_Non_ASCII_Values_Truncated_At_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      --  "é" is C3 A9: 257 of them, separated by commas, give 770 octets.
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Text    : String (1 .. 770);
      Pos     : Natural := 0;
   begin
      for Index in 1 .. 257 loop
         Text (Pos + 1 .. Pos + 2) := E_Acute;
         Pos := Pos + 2;
         if Index < 257 then
            Text (Pos + 1) := ',';
            Pos := Pos + 1;
         end if;
      end loop;

      declare
         Values : constant Value_List := Aclida.CLI.Arity.Split_By_Delimiter (Text, Comma_Delimiter);
      begin
         Assert (Value_Count (Values) = Max_Values, "the list keeps Max_Values values");
         Assert (Truncated_Of (Values), "the 257th value is reported as truncated");
         Assert
           (Aclida.CLI.Arity.Get_Value (Values, Max_Values) = E_Acute, "the last kept value keeps its octets C3 A9");
      end;
   end Test_Non_ASCII_Values_Truncated_At_Capacity;

   procedure Test_Non_ASCII_Field_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the field spans are code-point ranges of the raw value (study section 3.8)
      pragma Unreferenced (T);
      --  "café,✓": the comma is code point 5 and the check mark is code point 6.
      Accented : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Check    : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Pieces   : constant Delimited_Split :=
        Aclida.CLI.Arity.Split_Delimited (Accented & "," & Check, ",", Positive'Last);
      Second   : constant Delimited_Field := Aclida.CLI.Arity.Delimited_Field_Vectors.Element (Pieces.Fields, 2);
      Span     : constant Field_Span := Aclida.CLI.Arity.Delimited_Fields.Span_Of (Second);
   begin
      Assert (Natural (Aclida.CLI.Arity.Delimited_Field_Vectors.Length (Pieces.Fields)) = 2, "two fields");
      Assert
        (Aclida.CLI.Arity.Delimited_Fields.Value_Of (Second) = Check, "the second field keeps the octets E2 9C 93");
      Assert (Span.First = 6 and then Span.Last = 6, "the second field is code point 6 of the raw value");
   end Test_Non_ASCII_Field_Spans;

   procedure Test_High_Index_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: index arithmetic at Positive'Last (a delimiter that ends the raw value, a field that ends it)
      pragma Unreferenced (T);
      E_Acute_Octets      : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      --  Raw values whose last octet sits at Positive'Last: "a,é," (ends with a delimiter) and "é,b".
      Ends_With_Delimiter : constant String (Positive'Last - 4 .. Positive'Last) := "a," & E_Acute_Octets & ",";
      Ends_With_Field     : constant String (Positive'Last - 3 .. Positive'Last) := E_Acute_Octets & ",b";
      Final               : constant Delimited_Split :=
        Aclida.CLI.Arity.Split_Delimited (Ends_With_Delimiter, ",", Positive'Last);
      Plain               : constant Delimited_Split :=
        Aclida.CLI.Arity.Split_Delimited (Ends_With_Field, ",", Positive'Last);
      Values              : constant Value_List := Split_By_Delimiter (Ends_With_Delimiter, Comma_Delimiter);
      Last_Values         : constant Value_List := Split_By_Delimiter (Ends_With_Field, Comma_Delimiter);
      Third               : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Field_Vectors.Element (Final.Fields, 3);
      Second              : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Field_Vectors.Element (Plain.Fields, 2);
   begin
      Assert
        (Natural (Aclida.CLI.Arity.Delimited_Field_Vectors.Length (Final.Fields)) = 3,
         "a final delimiter adds one field");
      Assert (Aclida.CLI.Arity.Delimited_Fields.Value_Of (Third) = "", "the field after a final delimiter is empty");
      Assert (Aclida.CLI.Arity.Delimited_Fields.Span_Of (Third).First = 5, "the empty field starts at code point 5");
      Assert (Aclida.CLI.Arity.Delimited_Fields.Value_Of (Second) = "b", "the field that ends the raw value is kept");
      Assert (Aclida.CLI.Arity.Field_Count_Up_To (Ends_With_Delimiter, ",", Positive'Last) = 3, "three fields counted");
      Assert (Aclida.CLI.Arity.Field_Count_Up_To (Ends_With_Field, ",", Positive'Last) = 2, "two fields counted");
      Assert (Value_Count (Values) = 3, "the value list has three values");
      Assert (Aclida.CLI.Arity.Get_Value (Values, 2) = E_Acute_Octets, "the second value keeps the octets C3 A9");
      Assert (Aclida.CLI.Arity.Get_Value (Values, 3) = "", "the value after a final delimiter is empty");
      Assert (Aclida.CLI.Arity.Get_Value (Last_Values, 2) = "b", "the last value is kept");
   end Test_High_Index_Bounds;

   procedure Test_Split_Delimited_Fits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: representability bound of the Split_Delimited precondition (a public predicate, A-U5e-14)
      pragma Unreferenced (T);
   begin
      Assert (Aclida.CLI.Arity.Split_Delimited_Fits (0), "an empty value fits");
      Assert (Aclida.CLI.Arity.Split_Delimited_Fits (Positive'Last - 1), "Positive'Last - 1 octets fit");
      Assert (not Aclida.CLI.Arity.Split_Delimited_Fits (Positive'Last), "Positive'Last octets do not fit");
   end Test_Split_Delimited_Fits;

   procedure Test_Append_Non_ASCII_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Arity.Append stores the UTF-8 octets as given; no LLR clause names this storage property
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Check  : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Cafe   : constant String := "caf" & Accent & " " & Check;
      Values : Value_List := Empty_Value_List;
   begin
      Append (Values, Cafe);
      Assert (Value_Count (Values) = 1, "one value is appended");
      Assert
        (Aclida.CLI.Arity.Get_Value (Values, 1) = Cafe,
         "the appended non-ASCII value must keep its UTF-8 octets");
   end Test_Append_Non_ASCII_Value;

   --  A host translation whose result holds non-ASCII text: "erreur : é" (C3 A9).
   function Accented_Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      return "erreur : " & Character'Val (16#C3#) & Character'Val (16#A9#);
   end Accented_Translate;

   procedure Test_Non_ASCII_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Arity_Result;
   begin
      Aclida.CLI.I18n.Deactivate;
      Aclida.CLI.I18n.Activate (Accented_Translate'Access, "fr");
      --  The host result is rendered verbatim (llr_16_i18n.3): the failed validation keeps its octets.
      Result := Validate_Arity (Arity'(Exactly (1)), 2);
      Aclida.CLI.I18n.Deactivate;
      Assert (not Is_Valid_Of (Result), "two values for Exactly (1) fail");
      Assert
        (Error_Message_Of (Result) = "erreur : " & Character'Val (16#C3#) & Character'Val (16#A9#),
         "the message keeps the octets C3 A9 of the host text");
   end Test_Non_ASCII_Error_Message;

   procedure Test_Field_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: A-U5e-13, the field equality is the predefined equality of the private record; no LLR states it
      pragma Unreferenced (T);
      use type Aclida.CLI.Arity.Delimited_Fields.Delimited_Field;
      Accented   : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Check      : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Field      : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Fields.Make_Field (Accented, (First => 1, Last => 4));
      Same       : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Fields.Make_Field (Accented, (First => 1, Last => 4));
      Moved      : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Fields.Make_Field (Accented, (First => 2, Last => 5));
      Other_Text : constant Delimited_Field :=
        Aclida.CLI.Arity.Delimited_Fields.Make_Field (Check, (First => 1, Last => 4));
   begin
      Assert (Field = Same, "the same text at the same span is equal");
      Assert (Field /= Moved, "the same text at another span is not equal");
      Assert (Field /= Other_Text, "another text at the same span is not equal");
   end Test_Field_Equality;

   type UTF_8_Spans_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : UTF_8_Spans_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out UTF_8_Spans_Test_Case);

   overriding
   function Name (T : UTF_8_Spans_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity UTF-8 Span Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out UTF_8_Spans_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Field_Spans'Access, AUnit.Format ("field spans count code points of non-ASCII text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Field_Equality'Access, AUnit.Format ("fields are equal by text and span")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_High_Index_Bounds'Access, AUnit.Format ("splits of a raw value that ends at Positive'Last")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Split_Delimited_Fits'Access, AUnit.Format ("the split precondition excludes Positive'Last octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Append_Non_ASCII_Value'Access, AUnit.Format ("Append keeps the octets of a non-ASCII value")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constructor_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Exactly_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new At_Least_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new At_Most_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Range_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Helper_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Delimiter_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Combined_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Option_Arity_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new UTF_8_Values_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new UTF_8_Spans_Test_Case));
      return Result;
   end Suite;

end Aclida_Arity_Tests;
