-------------------------------------------------------------------------------
--  Aclida_Strings_Tests - Unit Tests for Aclida.Strings
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.Standard_Strings;
with Aclida.Standard_String_Operations;

package body Aclida_Strings_Tests is

   package Strings renames Aclida.Standard_Strings;
   package Ops renames Aclida.Standard_String_Operations;

   use AUnit.Test_Cases.Registration;

   --  Helper to convert String to Unbounded_String
   function U (Source : String) return Ops.Unbounded_String
     renames Ops.To_Unbounded_String;

   ---------------------------------------------------------------------------
   --  Test Case: Query Operations
   ---------------------------------------------------------------------------
   type Query_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Query_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Query_Test_Case);

   procedure Test_Length (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Empty (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Element (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Query_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Query Operations");
   end Name;

   procedure Register_Tests (T : in Out Query_Test_Case) is
   begin
      Register_Routine (T, Test_Length'Access, "Test Length");
      Register_Routine (T, Test_Is_Empty'Access, "Test Is_Empty");
      Register_Routine (T, Test_Element'Access, "Test Element");
   end Register_Tests;

   procedure Test_Length (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Strings.Get_Length (U ("")) = 0,
              "Empty string should have length 0");
      Assert (Strings.Get_Length (U ("Hello")) = 5,
              "String 'Hello' should have length 5");
      Assert (Strings.Get_Length (U ("A")) = 1,
              "Single character string should have length 1");
      Assert (Strings.Get_Length (U ("Hello World")) = 11,
              "String with space should count all characters");
   end Test_Length;

   procedure Test_Is_Empty (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Strings.Is_Null_Or_Empty (U ("")),
              "Empty string should return True");
      Assert (not Strings.Is_Null_Or_Empty (U ("x")),
              "Non-empty string should return False");
      Assert (Strings.Is_Null_Or_Empty (Strings.Empty_String),
              "Empty_String constant should be empty");
   end Test_Is_Empty;

   procedure Test_Element (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Test_Str : constant Ops.Unbounded_String := U ("Hello");
   begin
      Assert (Strings.Get_Element (Test_Str, 1) = 'H',
              "First element of 'Hello' should be 'H'");
      Assert (Strings.Get_Element (Test_Str, 5) = 'o',
              "Last element of 'Hello' should be 'o'");
      Assert (Strings.Get_Element (U ("ABC"), 2) = 'B',
              "Middle element test");
   end Test_Element;

   ---------------------------------------------------------------------------
   --  Test Case: Concatenation Operations
   ---------------------------------------------------------------------------
   type Concat_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Concat_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Concat_Test_Case);

   procedure Test_Concat_Strings (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concat_Char (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ampersand (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Concat_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Concatenation Operations");
   end Name;

   procedure Register_Tests (T : in Out Concat_Test_Case) is
   begin
      Register_Routine (T, Test_Concat_Strings'Access, "Test Concat Strings");
      Register_Routine (T, Test_Concat_Char'Access, "Test Concat Character");
      Register_Routine (T, Test_Ampersand'Access, "Test Ampersand Operator");
   end Register_Tests;

   procedure Test_Concat_Strings (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Ops.Unbounded_String :=
        Strings.Concat (U ("Hello"), U (" World"));
   begin
      Assert (Ops.To_String (Result) = "Hello World",
              "Concatenating 'Hello' and ' World' should give 'Hello World'");
      Assert (Ops.To_String (Strings.Concat (U (""), U ("Test"))) = "Test",
              "Concatenating empty string should give original");
      Assert (Ops.To_String (Strings.Concat (U ("Test"), U (""))) = "Test",
              "Concatenating with empty string should give original");
   end Test_Concat_Strings;

   procedure Test_Concat_Char (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Ops.To_String (Strings.Append_Character (U ("Hello"), '!'))
              = "Hello!",
              "Appending '!' to 'Hello' should give 'Hello!'");
      Assert (Ops.To_String (Strings.Prepend_Character ('A', U ("BC")))
              = "ABC",
              "Prepending 'A' to 'BC' should give 'ABC'");
      Assert (Ops.To_String (Strings.Append_Character (U (""), 'X')) = "X",
              "Appending to empty string");
      Assert (Ops.To_String (Strings.Prepend_Character ('Y', U (""))) = "Y",
              "Prepending to empty string");
   end Test_Concat_Char;

   procedure Test_Ampersand (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Strings;
   begin
      Assert (Ops.To_String (U ("Hello") & U (" World")) = "Hello World",
              "& operator for strings");
      Assert (Ops.To_String (U ("Test") & '!') = "Test!",
              "& operator for string and char");
      Assert (Ops.To_String ('A' & U ("BC")) = "ABC",
              "& operator for char and string");
   end Test_Ampersand;

   ---------------------------------------------------------------------------
   --  Test Case: Comparison Operations
   ---------------------------------------------------------------------------
   type Compare_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Compare_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Compare_Test_Case);

   procedure Test_Equal (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Less_Than (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Other_Comparisons
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Compare_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Comparison Operations");
   end Name;

   procedure Register_Tests (T : in Out Compare_Test_Case) is
   begin
      Register_Routine (T, Test_Equal'Access, "Test Equal");
      Register_Routine (T, Test_Less_Than'Access, "Test Less Than");
      Register_Routine (T, Test_Other_Comparisons'Access,
                        "Test Other Comparisons");
   end Register_Tests;

   procedure Test_Equal (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Strings.Equal (U ("Hello"), U ("Hello")),
              "Same strings should be equal");
      Assert (not Strings.Equal (U ("Hello"), U ("World")),
              "Different strings should not be equal");
      Assert (Strings.Equal (U (""), U ("")),
              "Empty strings should be equal");
      Assert (not Strings.Equal (U ("hello"), U ("Hello")),
              "Case-sensitive comparison");
   end Test_Equal;

   procedure Test_Less_Than (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Strings.Less_Than (U ("Apple"), U ("Banana")),
              "'Apple' should be less than 'Banana'");
      Assert (not Strings.Less_Than (U ("Banana"), U ("Apple")),
              "'Banana' should not be less than 'Apple'");
      Assert (not Strings.Less_Than (U ("Same"), U ("Same")),
              "Same strings should not be less than");
      Assert (Strings.Less_Than (U (""), U ("A")),
              "Empty string should be less than any non-empty string");
   end Test_Less_Than;

   procedure Test_Other_Comparisons
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Less or equal
      Assert (Strings.Less_Or_Equal (U ("A"), U ("B")), "A <= B");
      Assert (Strings.Less_Or_Equal (U ("A"), U ("A")), "A <= A");
      Assert (not Strings.Less_Or_Equal (U ("B"), U ("A")), "not (B <= A)");

      --  Greater than
      Assert (Strings.Greater_Than (U ("B"), U ("A")), "B > A");
      Assert (not Strings.Greater_Than (U ("A"), U ("B")), "not (A > B)");
      Assert (not Strings.Greater_Than (U ("A"), U ("A")), "not (A > A)");

      --  Greater or equal
      Assert (Strings.Greater_Or_Equal (U ("B"), U ("A")), "B >= A");
      Assert (Strings.Greater_Or_Equal (U ("A"), U ("A")), "A >= A");
      Assert (not Strings.Greater_Or_Equal (U ("A"), U ("B")),
              "not (A >= B)");
   end Test_Other_Comparisons;

   ---------------------------------------------------------------------------
   --  Test Case: Index Operations
   ---------------------------------------------------------------------------
   type Index_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Index_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Index_Test_Case);

   procedure Test_First_Last_Index
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Index_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Index Operations");
   end Name;

   procedure Register_Tests (T : in Out Index_Test_Case) is
   begin
      Register_Routine (T, Test_First_Last_Index'Access,
                        "Test First/Last Index");
   end Register_Tests;

   procedure Test_First_Last_Index
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Test_Str : constant Ops.Unbounded_String := U ("Hello");
   begin
      Assert (Strings.First_Index (Test_Str) = 1,
              "First index should always be 1");
      Assert (Strings.Last_Index (Test_Str) = 5,
              "Last index of 'Hello' should be 5");
      Assert (Strings.Last_Index (U ("")) = 0,
              "Last index of empty string should be 0");
      Assert (Strings.Last_Index (U ("X")) = 1,
              "Last index of single char string should be 1");
   end Test_First_Last_Index;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Query_Test_Case);
      Result.Add_Test (new Concat_Test_Case);
      Result.Add_Test (new Compare_Test_Case);
      Result.Add_Test (new Index_Test_Case);
      return Result;
   end Suite;

end Aclida_Strings_Tests;
