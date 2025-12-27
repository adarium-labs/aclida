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
with Aclida.String_Types;
with Ada.Containers;

package body Aclida_Strings_Tests is

   package Strings renames Aclida.Standard_Strings;
   package Ops renames Aclida.Standard_String_Operations;
   package Types renames Aclida.String_Types;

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
   procedure Register_Tests (T : in Out Query_Test_Case);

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
   procedure Test_Latin1_Concat (T : in Out AUnit.Test_Cases.Test_Case'Class);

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
      Register_Routine (T, Test_Latin1_Concat'Access, "Test Latin-1 Concat");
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

   procedure Test_Latin1_Concat (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Test String_Type & String (Latin-1)
      Assert (Ops.To_String (Ops.Concat_String_Latin_1 (U ("Hello"), " World"))
              = "Hello World",
              "Concat String_Type & Latin-1");
      --  Test String (Latin-1) & String_Type
      Assert (Ops.To_String (Ops.Concat_Latin_1_String ("Hello ", U ("World")))
              = "Hello World",
              "Concat Latin-1 & String_Type");
      --  Test via String_Types package
      Assert (Types.To_Latin_1 (Types."&" (U ("A"), "BC")) = "ABC",
              "Types & operator for String_Type and Latin-1");
      Assert (Types.To_Latin_1 (Types."&" ("AB", U ("C"))) = "ABC",
              "Types & operator for Latin-1 and String_Type");
   end Test_Latin1_Concat;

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
   procedure Test_Index_Search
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
      Register_Routine (T, Test_Index_Search'Access,
                        "Test Index Search");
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

   procedure Test_Index_Search
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Test Index with String_Type pattern
      Assert (Ops.Index (U ("Hello World"), U ("World")) = 7,
              "Index of 'World' in 'Hello World' should be 7");
      Assert (Ops.Index (U ("Hello World"), U ("Hello")) = 1,
              "Index of 'Hello' should be 1");
      Assert (Ops.Index (U ("Hello World"), U ("xyz")) = 0,
              "Index of non-existent pattern should be 0");
      Assert (Ops.Index (U (""), U ("test")) = 0,
              "Index in empty string should be 0");

      --  Test Index_Latin_1 with Latin-1 pattern
      Assert (Ops.Index_Latin_1 (U ("Hello World"), "World") = 7,
              "Index_Latin_1 of 'World' should be 7");
      Assert (Ops.Index_Latin_1 (U ("abcabc"), "bc") = 2,
              "Index_Latin_1 should find first occurrence");

      --  Test Contains via Strings package
      Assert (Strings.Contains (U ("Hello World"), U ("World")),
              "Contains should find 'World'");
      Assert (not Strings.Contains (U ("Hello"), U ("xyz")),
              "Contains should return False for non-existent");
   end Test_Index_Search;

   ---------------------------------------------------------------------------
   --  Test Case: Conversion Operations
   ---------------------------------------------------------------------------
   type Conversion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Conversion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Conversion_Test_Case);

   procedure Test_To_String_Type
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_To_Latin_1
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Conversion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Conversion Operations");
   end Name;

   procedure Register_Tests (T : in Out Conversion_Test_Case) is
   begin
      Register_Routine (T, Test_To_String_Type'Access, "Test To_String_Type");
      Register_Routine (T, Test_To_Latin_1'Access, "Test To_Latin_1");
   end Register_Tests;

   procedure Test_To_String_Type
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant Types.String_Type := Types.To_String_Type ("Hello");
   begin
      Assert (Types.Length (Result) = 5,
              "Converted string should have correct length");
      Assert (Types.To_Latin_1 (Result) = "Hello",
              "Roundtrip conversion should preserve content");
      Assert (Types.Length (Types.To_String_Type ("")) = 0,
              "Converting empty string");
   end Test_To_String_Type;

   procedure Test_To_Latin_1
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Types.To_Latin_1 (U ("Hello")) = "Hello",
              "To_Latin_1 should convert correctly");
      Assert (Types.To_Latin_1 (U ("")) = "",
              "To_Latin_1 of empty string");
      Assert (Types.To_Latin_1 (U ("A B C")) = "A B C",
              "To_Latin_1 should preserve spaces");
   end Test_To_Latin_1;

   ---------------------------------------------------------------------------
   --  Test Case: Extended Operations
   ---------------------------------------------------------------------------
   type Extended_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Extended_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Extended_Test_Case);

   procedure Test_Hash (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Slice (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Case_Conversion (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Starts_Ends_With (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trim (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_From_Character (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Extended_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Extended Operations");
   end Name;

   procedure Register_Tests (T : in Out Extended_Test_Case) is
   begin
      Register_Routine (T, Test_Hash'Access, "Test Hash");
      Register_Routine (T, Test_Slice'Access, "Test Slice");
      Register_Routine (T, Test_Case_Conversion'Access, "Test Case Conversion");
      Register_Routine (T, Test_Starts_Ends_With'Access,
                        "Test Starts_With/Ends_With");
      Register_Routine (T, Test_Trim'Access, "Test Trim");
      Register_Routine (T, Test_From_Character'Access, "Test From_Character");
   end Register_Tests;

   procedure Test_Hash (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Ada.Containers.Hash_Type;
      Hash1 : constant Ada.Containers.Hash_Type := Ops.Hash (U ("Hello"));
      Hash2 : constant Ada.Containers.Hash_Type := Ops.Hash (U ("Hello"));
      Hash3 : constant Ada.Containers.Hash_Type := Ops.Hash (U ("World"));
   begin
      Assert (Hash1 = Hash2, "Same strings should have same hash");
      Assert (Hash1 /= Hash3, "Different strings should have different hash");
      --  Test via Strings package wrapper
      Assert (Strings.Get_Hash (U ("Test")) /= 0,
              "Hash should return non-zero for non-empty string");
   end Test_Hash;

   procedure Test_Slice (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Ops.To_String (Ops.Slice (U ("Hello World"), 1, 5)) = "Hello",
              "Slice(1,5) of 'Hello World' should be 'Hello'");
      Assert (Ops.To_String (Ops.Slice (U ("Hello World"), 7, 11)) = "World",
              "Slice(7,11) should be 'World'");
      Assert (Ops.To_String (Ops.Slice (U ("ABC"), 2, 2)) = "B",
              "Single character slice");
      Assert (Ops.To_String (Ops.Slice (U ("ABC"), 1, 0)) = "",
              "Empty slice (High < Low)");
      --  Test via Strings package wrapper
      Assert (Ops.To_String (Strings.Get_Slice (U ("Testing"), 1, 4)) = "Test",
              "Get_Slice wrapper should work");
   end Test_Slice;

   procedure Test_Case_Conversion (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Ops.To_String (Ops.To_Lower (U ("HELLO"))) = "hello",
              "To_Lower should convert to lowercase");
      Assert (Ops.To_String (Ops.To_Upper (U ("hello"))) = "HELLO",
              "To_Upper should convert to uppercase");
      Assert (Ops.To_String (Ops.To_Lower (U ("HeLLo WoRLD"))) = "hello world",
              "To_Lower with mixed case");
      Assert (Ops.To_String (Ops.To_Upper (U ("HeLLo WoRLD"))) = "HELLO WORLD",
              "To_Upper with mixed case");
      Assert (Ops.To_String (Ops.To_Lower (U (""))) = "",
              "To_Lower of empty string");
      Assert (Ops.To_String (Ops.To_Upper (U (""))) = "",
              "To_Upper of empty string");
      --  Test via Strings package wrappers
      Assert (Ops.To_String (Strings.Lower_Case (U ("ABC"))) = "abc",
              "Lower_Case wrapper should work");
      Assert (Ops.To_String (Strings.Upper_Case (U ("abc"))) = "ABC",
              "Upper_Case wrapper should work");
   end Test_Case_Conversion;

   procedure Test_Starts_Ends_With
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Starts_With tests
      Assert (Ops.Starts_With (U ("Hello World"), U ("Hello")),
              "Should start with 'Hello'");
      Assert (not Ops.Starts_With (U ("Hello World"), U ("World")),
              "Should not start with 'World'");
      Assert (Ops.Starts_With (U ("Hello"), U ("")),
              "Any string starts with empty string");
      Assert (not Ops.Starts_With (U ("Hi"), U ("Hello")),
              "Short string should not start with longer prefix");

      --  Starts_With_Latin_1 tests
      Assert (Ops.Starts_With_Latin_1 (U ("Hello World"), "Hello"),
              "Starts_With_Latin_1 should work");
      Assert (not Ops.Starts_With_Latin_1 (U ("Hello World"), "World"),
              "Starts_With_Latin_1 negative case");

      --  Ends_With tests
      Assert (Ops.Ends_With (U ("Hello World"), U ("World")),
              "Should end with 'World'");
      Assert (not Ops.Ends_With (U ("Hello World"), U ("Hello")),
              "Should not end with 'Hello'");
      Assert (Ops.Ends_With (U ("Hello"), U ("")),
              "Any string ends with empty string");
      Assert (not Ops.Ends_With (U ("Hi"), U ("Hello")),
              "Short string should not end with longer suffix");

      --  Test via Strings package wrappers
      Assert (Strings.Has_Prefix (U ("Testing"), U ("Test")),
              "Has_Prefix wrapper should work");
      Assert (Strings.Has_Prefix_Latin_1 (U ("Testing"), "Test"),
              "Has_Prefix_Latin_1 wrapper should work");
      Assert (Strings.Has_Suffix (U ("Testing"), U ("ing")),
              "Has_Suffix wrapper should work");
   end Test_Starts_Ends_With;

   procedure Test_Trim (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Ops.To_String (Ops.Trim (U ("  hello  "))) = "hello",
              "Trim should remove leading and trailing spaces");
      Assert (Ops.To_String (Ops.Trim (U ("hello"))) = "hello",
              "Trim should not change string without whitespace");
      Assert (Ops.To_String (Ops.Trim (U ("   "))) = "",
              "Trim of only whitespace should be empty");
      Assert (Ops.To_String (Ops.Trim (U (""))) = "",
              "Trim of empty string should be empty");
      Assert (Ops.To_String (Ops.Trim (U ("  hello world  "))) = "hello world",
              "Trim should preserve internal spaces");
      --  Test via Strings package wrapper
      Assert (Ops.To_String (Strings.Trimmed (U ("  x  "))) = "x",
              "Trimmed wrapper should work");
   end Test_Trim;

   procedure Test_From_Character (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Ops.To_String (Ops.From_Character ('A')) = "A",
              "From_Character should create single-char string");
      Assert (Ops.To_String (Ops.From_Character (' ')) = " ",
              "From_Character with space");
      Assert (Ops.Length (Ops.From_Character ('X')) = 1,
              "From_Character result should have length 1");
      --  Test via Strings package wrapper
      Assert (Ops.To_String (Strings.Character_To_String ('Z')) = "Z",
              "Character_To_String wrapper should work");
   end Test_From_Character;

   ---------------------------------------------------------------------------
   --  Test Case: String_Types Package
   ---------------------------------------------------------------------------
   type String_Types_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : String_Types_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out String_Types_Test_Case);

   procedure Test_Types_Re_exports
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Character_Predicates
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : String_Types_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("String_Types Package");
   end Name;

   procedure Register_Tests (T : in Out String_Types_Test_Case) is
   begin
      Register_Routine (T, Test_Types_Re_exports'Access,
                        "Test Types Re-exports");
      Register_Routine (T, Test_Character_Predicates'Access,
                        "Test Character Predicates");
   end Register_Tests;

   procedure Test_Types_Re_exports
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant Types.String_Type := Types.To_String_Type ("Hello");
   begin
      --  Test that all re-exports work correctly
      Assert (Types.Length (S) = 5, "Types.Length should work");
      Assert (not Types.Is_Empty (S), "Types.Is_Empty should work");
      Assert (Types.Element (S, 1) = 'H', "Types.Element should work");
      Assert (Types.To_Latin_1 (S) = "Hello", "Types.To_Latin_1 should work");

      --  Test Index operations
      Assert (Types.Index (S, Types.To_String_Type ("ell")) = 2,
              "Types.Index(String_Type) should work");
      Assert (Types.Index (S, "ell") = 2,
              "Types.Index(Latin-1) should work");

      --  Test prefix/suffix
      Assert (Types.Starts_With (S, Types.To_String_Type ("He")),
              "Types.Starts_With(String_Type) should work");
      Assert (Types.Starts_With (S, "He"),
              "Types.Starts_With(Latin-1) should work");
      Assert (Types.Ends_With (S, Types.To_String_Type ("lo")),
              "Types.Ends_With should work");
   end Test_Types_Re_exports;

   procedure Test_Character_Predicates
     (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Types.Is_Equals_Sign ('='), "Is_Equals_Sign('=') should be True");
      Assert (not Types.Is_Equals_Sign ('x'),
              "Is_Equals_Sign('x') should be False");
      Assert (Types.Is_Dash ('-'), "Is_Dash('-') should be True");
      Assert (not Types.Is_Dash ('_'), "Is_Dash('_') should be False");

      --  Test via Strings package
      Assert (Strings.Is_Equals_Sign ('='),
              "Strings.Is_Equals_Sign should work");
      Assert (Strings.Is_Dash ('-'),
              "Strings.Is_Dash should work");
   end Test_Character_Predicates;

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
      Result.Add_Test (new Conversion_Test_Case);
      Result.Add_Test (new Extended_Test_Case);
      Result.Add_Test (new String_Types_Test_Case);
      return Result;
   end Suite;

end Aclida_Strings_Tests;
