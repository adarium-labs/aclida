-------------------------------------------------------------------------------
--  Aclida_Arity_Tests - Tests for Value Arity and Delimiter Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-014) @relation(FUNC-PARSE-015)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arity; use Aclida.CLI.Arity;
with Aclida.CLI.Validation;

package body Aclida_Arity_Tests is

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
      pragma Unreferenced (T);
      A : constant Arity := Exactly (3);
   begin
      Assert (A.Kind = Exactly_N, "Kind should be Exactly_N");
      Assert (A.Exact_Count = 3, "Exact_Count should be 3");
   end Test_Exactly_Constructor;

   procedure Test_At_Least_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : constant Arity := At_Least (2);
   begin
      Assert (A.Kind = At_Least_N, "Kind should be At_Least_N");
      Assert (A.Min_Count = 2, "Min_Count should be 2");
   end Test_At_Least_Constructor;

   procedure Test_At_Most_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : constant Arity := At_Most (5);
   begin
      Assert (A.Kind = At_Most_N, "Kind should be At_Most_N");
      Assert (A.Max_Count = 5, "Max_Count should be 5");
   end Test_At_Most_Constructor;

   procedure Test_Range_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      A : constant Arity := In_Range (1, 4);
   begin
      Assert (A.Kind = Range_N_M, "Kind should be Range_N_M");
      Assert (A.Range_Min = 1, "Range_Min should be 1");
      Assert (A.Range_Max = 4, "Range_Max should be 4");
   end Test_Range_Constructor;

   procedure Test_Convenience_Constructors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Optional.Kind = Zero_Or_One, "Optional should be Zero_Or_One");
      Assert (Required.Kind = Exactly_N, "Required should be Exactly_N");
      Assert (Required.Exact_Count = 1, "Required exact count should be 1");
      Assert (Any_Count.Kind = Zero_Or_More, "Any_Count should be Zero_Or_More");
      Assert (One_Plus.Kind = One_Or_More, "One_Plus should be One_Or_More");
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
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 2);
   begin
      Assert (Result.Is_Valid, "Exactly(2) should accept 2 values");
   end Test_Exactly_Match;

   procedure Test_Exactly_Too_Few (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (not Result.Is_Valid, "Exactly(2) should reject 1 value");
      Assert (Index (Result.Error_Message, String'("exactly 2")) > 0, "Error should mention 'exactly 2'");
      Assert (Index (Result.Error_Message, String'("got 1")) > 0, "Error should mention 'got 1'");
   end Test_Exactly_Too_Few;

   procedure Test_Exactly_Too_Many (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (not Result.Is_Valid, "Exactly(2) should reject 3 values");
      Assert (Index (Result.Error_Message, String'("got 3")) > 0, "Error should mention 'got 3'");
   end Test_Exactly_Too_Many;

   procedure Test_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := Exactly (1);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Result.Is_Valid, "Exactly(1) should reject 0 values");
      Assert
        (Index (Result.Error_Message, String'("exactly 1 value")) > 0,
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
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 2);
   begin
      Assert (Result.Is_Valid, "At_Least(2) should accept 2 values");
   end Test_At_Least_Minimum;

   procedure Test_At_Least_Above_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (Result.Is_Valid, "At_Least(2) should accept 5 values");
   end Test_At_Least_Above_Min;

   procedure Test_At_Least_Below_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (2);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (not Result.Is_Valid, "At_Least(2) should reject 1 value");
      Assert (Index (Result.Error_Message, String'("at least 2")) > 0, "Error should mention 'at least 2'");
   end Test_At_Least_Below_Min;

   procedure Test_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Least (1);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Result.Is_Valid, "At_Least(1) should reject 0 values");
      Assert (Index (Result.Error_Message, String'("at least 1 value")) > 0, "Error should mention 'at least 1 value'");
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
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (Result.Is_Valid, "At_Most(3) should accept 3 values");
   end Test_At_Most_Maximum;

   procedure Test_At_Most_Below_Max (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (Result.Is_Valid, "At_Most(3) should accept 1 value");
   end Test_At_Most_Below_Max;

   procedure Test_At_Most_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (0);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (Result.Is_Valid, "At_Most(0) should accept 0 values");
   end Test_At_Most_Zero;

   procedure Test_At_Most_Exceeded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := At_Most (3);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (not Result.Is_Valid, "At_Most(3) should reject 5 values");
      Assert (Index (Result.Error_Message, String'("at most 3")) > 0, "Error should mention 'at most 3'");
      Assert (Index (Result.Error_Message, String'("got 5")) > 0, "Error should mention 'got 5'");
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
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 3);
   begin
      Assert (Result.Is_Valid, "Range(1,5) should accept 3 values");
   end Test_Range_Within;

   procedure Test_Range_At_Min (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 1);
   begin
      Assert (Result.Is_Valid, "Range(1,5) should accept 1 value");
   end Test_Range_At_Min;

   procedure Test_Range_At_Max (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 5);
   begin
      Assert (Result.Is_Valid, "Range(1,5) should accept 5 values");
   end Test_Range_At_Max;

   procedure Test_Range_Below (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (2, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 0);
   begin
      Assert (not Result.Is_Valid, "Range(2,5) should reject 0 values");
      Assert (Index (Result.Error_Message, String'("2 to 5")) > 0, "Error should mention '2 to 5'");
   end Test_Range_Below;

   procedure Test_Range_Above (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Spec   : constant Arity := In_Range (1, 5);
      Result : constant Arity_Result := Validate_Arity (Spec, 7);
   begin
      Assert (not Result.Is_Valid, "Range(1,5) should reject 7 values");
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

   procedure Test_Minimum_Required (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Minimum_Required (Exactly (3)) = 3, "Exactly(3) min = 3");
      Assert (Minimum_Required (At_Least (2)) = 2, "At_Least(2) min = 2");
      Assert (Minimum_Required (At_Most (5)) = 0, "At_Most(5) min = 0");
      Assert (Minimum_Required (In_Range (1, 4)) = 1, "Range(1,4) min = 1");
      Assert (Minimum_Required (Optional) = 0, "Optional min = 0");
      Assert (Minimum_Required (Any_Count) = 0, "Any_Count min = 0");
      Assert (Minimum_Required (One_Plus) = 1, "One_Plus min = 1");
   end Test_Minimum_Required;

   procedure Test_Maximum_Allowed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Maximum_Allowed (Exactly (3)) = 3, "Exactly(3) max = 3");
      Assert (Maximum_Allowed (At_Least (2)) = Natural'Last, "At_Least unbounded");
      Assert (Maximum_Allowed (At_Most (5)) = 5, "At_Most(5) max = 5");
      Assert (Maximum_Allowed (In_Range (1, 4)) = 4, "Range(1,4) max = 4");
      Assert (Maximum_Allowed (Optional) = 1, "Optional max = 1");
      Assert (Maximum_Allowed (Any_Count) = Natural'Last, "Any_Count unbounded");
      Assert (Maximum_Allowed (One_Plus) = Natural'Last, "One_Plus unbounded");
   end Test_Maximum_Allowed;

   procedure Test_Describe_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (As_UTF_8 (Describe_Arity (Exactly (1))) = "exactly 1", "Exactly(1) description");
      Assert (As_UTF_8 (Describe_Arity (Exactly (3))) = "exactly 3", "Exactly(3) description");
      Assert (As_UTF_8 (Describe_Arity (At_Least (2))) = "at least 2", "At_Least(2) description");
      Assert (As_UTF_8 (Describe_Arity (At_Most (5))) = "at most 5", "At_Most(5) description");
      Assert (As_UTF_8 (Describe_Arity (In_Range (1, 4))) = "1 to 4", "Range description");
      Assert (As_UTF_8 (Describe_Arity (Optional)) = "0 or 1", "Optional description");
      Assert (As_UTF_8 (Describe_Arity (Any_Count)) = "any number", "Any_Count description");
      Assert (As_UTF_8 (Describe_Arity (One_Plus)) = "1 or more", "One_Plus description");
   end Test_Describe_Arity;

   procedure Test_Satisfies_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Satisfies_Arity (Exactly (2), 2), "Exactly(2) satisfied by 2");
      Assert (not Satisfies_Arity (Exactly (2), 3), "Exactly(2) not by 3");
      Assert (Satisfies_Arity (Any_Count, 100), "Any_Count satisfied by 100");
      Assert (Satisfies_Arity (One_Plus, 1), "One_Plus satisfied by 1");
      Assert (not Satisfies_Arity (One_Plus, 0), "One_Plus not by 0");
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
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Input'Access, AUnit.Format ("Handle empty input")));
   end Register_Tests;

   procedure Test_Comma_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a.txt,b.txt,c.txt"), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 values");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "a.txt", "First = a.txt");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "b.txt", "Second = b.txt");
      Assert (To_Latin_1 (Get_Value (Result, 3)) = "c.txt", "Third = c.txt");
   end Test_Comma_Delimiter;

   procedure Test_Colon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List :=
        Split_By_Delimiter (To_String_Type ("/usr/bin:/bin:/usr/local/bin"), Colon_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 paths");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "/usr/bin", "First path");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "/bin", "Second path");
   end Test_Colon_Delimiter;

   procedure Test_Semicolon_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("red;green;blue"), Semi_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 colors");
   end Test_Semicolon_Delimiter;

   procedure Test_Pipe_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("opt1|opt2"), Pipe_Delimiter);
   begin
      Assert (Value_Count (Result) = 2, "Should have 2 options");
   end Test_Pipe_Delimiter;

   procedure Test_Custom_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Custom : constant Delimiter_Spec := Custom_Delimiter ('#');
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a#b#c#d"), Custom);
   begin
      Assert (Value_Count (Result) = 4, "Should have 4 values");
      Assert (To_Latin_1 (Get_Value (Result, 4)) = "d", "Fourth = d");
   end Test_Custom_Delimiter;

   procedure Test_No_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("single,value"), No_Split);
   begin
      Assert (Value_Count (Result) = 1, "Should have 1 value (no splitting)");
      Assert (To_Latin_1 (Get_Value (Result, 1)) = "single,value", "Keep original");
   end Test_No_Delimiter;

   procedure Test_Empty_Segments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (To_String_Type ("a,,b"), Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 3, "Should have 3 values including empty");
      Assert (To_Latin_1 (Get_Value (Result, 2)) = "", "Middle is empty");
   end Test_Empty_Segments;

   procedure Test_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Value_List := Split_By_Delimiter (Empty_String, Comma_Delimiter);
   begin
      Assert (Value_Count (Result) = 0, "Empty input produces empty list");
      Assert (Is_Empty (Result), "Is_Empty should be True");
   end Test_Empty_Input;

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
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result :=
        Parse_And_Validate
          (Input      => To_String_Type ("file1.txt,file2.txt,file3.txt"),
           Delim      => Comma_Delimiter,
           Arity_Spec => In_Range (1, 5),
           Values     => Values);
      Assert (Result.Is_Valid, "Should validate successfully");
      Assert (Value_Count (Values) = 3, "Should have 3 files");
   end Test_Parse_And_Validate_Success;

   procedure Test_Parse_And_Validate_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result :=
        Parse_And_Validate
          (Input      => To_String_Type ("a,b,c,d,e,f"),
           Delim      => Comma_Delimiter,
           Arity_Spec => At_Most (3),
           Values     => Values);
      Assert (not Result.Is_Valid, "Should fail validation");
      Assert (Index (Result.Error_Message, To_String_Type ("at most 3")) > 0, "Error should mention limit");
   end Test_Parse_And_Validate_Failure;

   procedure Test_Value_List_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Values : Value_List := Empty_Value_List;
      Result : Arity_Result;
   begin
      Append (Values, To_String_Type ("item1"));
      Append (Values, To_String_Type ("item2"));
      Result := Validate_Value_List (Values, Exactly (2));
      Assert (Result.Is_Valid, "List with 2 items should match Exactly(2)");

      Result := Validate_Value_List (Values, Exactly (3));
      Assert (not Result.Is_Valid, "List with 2 items should fail Exactly(3)");
   end Test_Value_List_Validation;

   procedure Test_Integration_With_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida.CLI.Validation;
      Arity_Res : constant Arity_Result := Validate_Arity (At_Least (3), 1);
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
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Constructor_Test_Case);
      Result.Add_Test (new Exactly_Test_Case);
      Result.Add_Test (new At_Least_Test_Case);
      Result.Add_Test (new At_Most_Test_Case);
      Result.Add_Test (new Range_Test_Case);
      Result.Add_Test (new Helper_Test_Case);
      Result.Add_Test (new Delimiter_Test_Case);
      Result.Add_Test (new Combined_Test_Case);
      return Result;
   end Suite;

end Aclida_Arity_Tests;
