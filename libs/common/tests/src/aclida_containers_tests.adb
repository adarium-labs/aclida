-------------------------------------------------------------------------------
--  Aclida_Containers_Tests - Unit Tests for Aclida.Containers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;

package body Aclida_Containers_Tests is

   package Str_Vectors renames Aclida.Containers.String_Vectors;

   use AUnit.Test_Cases.Registration;
   use type Str_Vectors.Capacity_Range;
   use type Str_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Test Case: String Vector Operations
   ---------------------------------------------------------------------------
   type String_Vector_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : String_Vector_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out String_Vector_Test_Case);

   procedure Test_String_Create (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Append (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Clear (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Vector_And_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Replace_Element (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Vector_Equality (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : String_Vector_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("String Vector Operations");
   end Name;

   procedure Register_Tests (T : in out String_Vector_Test_Case) is
   begin
      Register_Routine (T, Test_String_Create'Access, "Test Create");
      Register_Routine (T, Test_String_Append'Access, "Test Append");
      Register_Routine (T, Test_Append_String'Access, "Test Append_String");
      Register_Routine (T, Test_Get_String'Access, "Test Get_String");
      Register_Routine (T, Test_String_Clear'Access, "Test Clear");
      Register_Routine (T, Test_Non_ASCII_Round_Trip'Access, "Test non-ASCII round trip");
      Register_Routine (T, Test_Empty_Vector_And_Bounds'Access, "Test Empty_Vector and index bounds");
      Register_Routine (T, Test_Replace_Element'Access, "Test Replace_Element");
      Register_Routine (T, Test_Vector_Equality'Access, "Test vector equality");
   end Register_Tests;

   procedure Test_Empty_Vector_And_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts an empty vector and its index bounds; no promoted LLR states these
      pragma Unreferenced (T);
      Empty : constant Str_Vectors.Vector := Str_Vectors.Empty_Vector (5);
      V     : Str_Vectors.Vector (Capacity => 5);
   begin
      Assert (Str_Vectors.Capacity (Empty) = 5, "Empty_Vector keeps the capacity");
      Assert (Str_Vectors.Length (Empty) = 0, "Empty_Vector has no text");
      Assert (Str_Vectors.Last_Index (Empty) = Str_Vectors.No_Index, "Last_Index of an empty vector is No_Index");

      Str_Vectors.Append (V, "a");
      Str_Vectors.Append (V, "b");
      Assert (Str_Vectors.First_Index (V) = 1, "First_Index is 1");
      Assert (Str_Vectors.Last_Index (V) = 2, "Last_Index is the length");
   end Test_Empty_Vector_And_Bounds;

   procedure Test_Replace_Element (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Replace_Element stores the new text and keeps the rest; no promoted LLR states it
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 3);
   begin
      Str_Vectors.Append (V, "one");
      Str_Vectors.Append (V, "two");
      Str_Vectors.Append (V, "three");
      Str_Vectors.Replace_Element (V, 2, "2");
      Assert (Str_Vectors.Element (V, 2) = "2", "the replaced text is stored");
      Assert (Str_Vectors.Element (V, 1) = "one", "the first text is untouched");
      Assert (Str_Vectors.Element (V, 3) = "three", "the last text is untouched");
      Assert (Str_Vectors.Length (V) = 3, "replacing keeps the length");
   end Test_Replace_Element;

   --  Equality compares the stored octets of every text, so two vectors with
   --  the same texts are equal and one differing text makes them unequal.
   procedure Test_Vector_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts equal stored texts compare equal; no promoted LLR states container equality
      pragma Unreferenced (T);
      Left  : Str_Vectors.Vector (Capacity => 2);
      Right : Str_Vectors.Vector (Capacity => 2);
      Other : Str_Vectors.Vector (Capacity => 2);
   begin
      Str_Vectors.Append (Left, "é");
      Str_Vectors.Append (Right, "é");
      Str_Vectors.Append (Other, "e");
      Assert (Left = Right, "vectors with the same stored octets are equal");
      Assert (not (Left = Other), "a differing text makes the vectors unequal");
   end Test_Vector_Equality;

   --  "é" is two octets and "→" three: the stored octets come back unchanged,
   --  and the length is the octet count, not the code-point count.
   procedure Test_Non_ASCII_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts non-ASCII texts keep their octets and octet length; no promoted LLR states it
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 4);
   begin
      Str_Vectors.Append (V, "é→");
      Str_Vectors.Append (V, "");
      Assert (Str_Vectors.Element (V, 1) = "é→", "stored octets come back unchanged");
      Assert (Str_Vectors.Element (V, 1)'Length = 5, "length is the octet count (2 + 3)");
      Assert (Str_Vectors.Element (V, 2)'Length = 0, "empty text stays empty");
      Assert (Str_Vectors.Get_String (V, 1) = "é→", "Get_String returns the same octets");
   end Test_Non_ASCII_Round_Trip;

   procedure Test_String_Create (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a new vector is empty with length 0 and capacity 100; no promoted LLR states creation
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Assert (Str_Vectors.Is_Empty (V), "New vector should be empty");
      Assert (Str_Vectors.Length (V) = 0, "New vector should have length 0");
      Assert (Str_Vectors.Capacity (V) = 100, "Capacity should be 100");
   end Test_String_Create;

   procedure Test_String_Append (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts two appends give length 1 then 2; no order check; no promoted LLR states it
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append (V, ("hello"));
      Assert (not Str_Vectors.Is_Empty (V), "Vector should not be empty after append");
      Assert (Str_Vectors.Length (V) = 1, "Length should be 1 after one append");

      Str_Vectors.Append (V, ("world"));
      Assert (Str_Vectors.Length (V) = 2, "Length should be 2 after two appends");
   end Test_String_Append;

   procedure Test_Append_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Append_String on String_Vectors stores the text; no LLR states the container API
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, ("hello"));
      Str_Vectors.Append_String (V, ("world"));

      Assert (Str_Vectors.Length (V) = 2, "Length should be 2");

      declare
         First : constant Aclida.UTF_8.UTF_8_String := Str_Vectors.Element (V, 1);
      begin
         Assert (First = "hello", "First element should be 'hello'");
      end;
   end Test_Append_String;

   procedure Test_Get_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Get_String returns the stored text; no LLR states the container accessor
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, ("alpha"));
      Str_Vectors.Append_String (V, ("beta"));
      Str_Vectors.Append_String (V, ("gamma"));

      Assert (Str_Vectors.Get_String (V, 1) = ("alpha"), "First should be 'alpha'");
      Assert (Str_Vectors.Get_String (V, 2) = ("beta"), "Second should be 'beta'");
      Assert (Str_Vectors.Get_String (V, 3) = ("gamma"), "Third should be 'gamma'");
   end Test_Get_String;

   procedure Test_String_Clear (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Clear empties String_Vectors; no LLR states the container clearing
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, ("test1"));
      Str_Vectors.Append_String (V, ("test2"));
      Assert (Str_Vectors.Length (V) = 2, "Length should be 2 before clear");

      Str_Vectors.Clear (V);
      Assert (Str_Vectors.Is_Empty (V), "Vector should be empty after clear");
      Assert (Str_Vectors.Length (V) = 0, "Length should be 0 after clear");
   end Test_String_Clear;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new String_Vector_Test_Case));
      return Result;
   end Suite;

end Aclida_Containers_Tests;
