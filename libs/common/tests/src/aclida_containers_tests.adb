-------------------------------------------------------------------------------
--  Aclida_Containers_Tests - Unit Tests for Aclida.Containers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.Containers.Integer_Vectors;
with Aclida.Containers.String_Vectors;
with Aclida.Standard_String_Operations;

package body Aclida_Containers_Tests is

   package Int_Vectors renames Aclida.Containers.Integer_Vectors;
   package Str_Vectors renames Aclida.Containers.String_Vectors;
   package Ops renames Aclida.Standard_String_Operations;

   use AUnit.Test_Cases.Registration;
   use type Int_Vectors.Capacity_Range;
   use type Str_Vectors.Capacity_Range;

   ---------------------------------------------------------------------------
   --  Test Case: Integer Vector Operations
   ---------------------------------------------------------------------------
   type Integer_Vector_Test_Case is new AUnit.Test_Cases.Test_Case with
     null record;

   overriding
   function Name (T : Integer_Vector_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Integer_Vector_Test_Case);

   procedure Test_Create (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Element (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Clear (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Integer_Vector_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Vector Operations");
   end Name;

   procedure Register_Tests (T : in Out Integer_Vector_Test_Case) is
   begin
      Register_Routine (T, Test_Create'Access, "Test Create");
      Register_Routine (T, Test_Append'Access, "Test Append");
      Register_Routine (T, Test_Element'Access, "Test Element");
      Register_Routine (T, Test_Clear'Access, "Test Clear");
   end Register_Tests;

   procedure Test_Create (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Int_Vectors.Vector (Capacity => 100);
   begin
      Assert (Int_Vectors.Is_Empty (V), "New vector should be empty");
      Assert (Int_Vectors.Length (V) = 0, "New vector should have length 0");
      Assert (Int_Vectors.Capacity (V) = 100, "Capacity should be 100");
   end Test_Create;

   procedure Test_Append (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Int_Vectors.Vector (Capacity => 100);
   begin
      Int_Vectors.Append (V, 42);
      Assert (not Int_Vectors.Is_Empty (V),
              "Vector should not be empty after append");
      Assert (Int_Vectors.Length (V) = 1,
              "Length should be 1 after one append");

      Int_Vectors.Append (V, 99);
      Assert (Int_Vectors.Length (V) = 2,
              "Length should be 2 after two appends");
   end Test_Append;

   procedure Test_Element (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Int_Vectors.Vector (Capacity => 100);
   begin
      Int_Vectors.Append (V, 10);
      Int_Vectors.Append (V, 20);
      Int_Vectors.Append (V, 30);

      Assert (Int_Vectors.Element (V, 1) = 10, "First element should be 10");
      Assert (Int_Vectors.Element (V, 2) = 20, "Second element should be 20");
      Assert (Int_Vectors.Element (V, 3) = 30, "Third element should be 30");
   end Test_Element;

   procedure Test_Clear (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Int_Vectors.Vector (Capacity => 100);
   begin
      Int_Vectors.Append (V, 1);
      Int_Vectors.Append (V, 2);
      Assert (Int_Vectors.Length (V) = 2, "Length should be 2 before clear");

      Int_Vectors.Clear (V);
      Assert (Int_Vectors.Is_Empty (V), "Vector should be empty after clear");
      Assert (Int_Vectors.Length (V) = 0, "Length should be 0 after clear");
   end Test_Clear;

   ---------------------------------------------------------------------------
   --  Test Case: String Vector Operations
   ---------------------------------------------------------------------------
   type String_Vector_Test_Case is new AUnit.Test_Cases.Test_Case with
     null record;

   overriding
   function Name (T : String_Vector_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out String_Vector_Test_Case);

   procedure Test_String_Create (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Append (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Clear (T : in Out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : String_Vector_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("String Vector Operations");
   end Name;

   procedure Register_Tests (T : in Out String_Vector_Test_Case) is
   begin
      Register_Routine (T, Test_String_Create'Access, "Test Create");
      Register_Routine (T, Test_String_Append'Access, "Test Append");
      Register_Routine (T, Test_Append_String'Access, "Test Append_String");
      Register_Routine (T, Test_Get_String'Access, "Test Get_String");
      Register_Routine (T, Test_String_Clear'Access, "Test Clear");
   end Register_Tests;

   procedure Test_String_Create (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Assert (Str_Vectors.Is_Empty (V), "New vector should be empty");
      Assert (Str_Vectors.Length (V) = 0, "New vector should have length 0");
      Assert (Str_Vectors.Capacity (V) = 100, "Capacity should be 100");
   end Test_String_Create;

   procedure Test_String_Append (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append (V, Ops.To_Unbounded_String ("hello"));
      Assert (not Str_Vectors.Is_Empty (V),
              "Vector should not be empty after append");
      Assert (Str_Vectors.Length (V) = 1,
              "Length should be 1 after one append");

      Str_Vectors.Append (V, Ops.To_Unbounded_String ("world"));
      Assert (Str_Vectors.Length (V) = 2,
              "Length should be 2 after two appends");
   end Test_String_Append;

   procedure Test_Append_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, "hello");
      Str_Vectors.Append_String (V, "world");

      Assert (Str_Vectors.Length (V) = 2, "Length should be 2");

      declare
         First : constant Ops.Unbounded_String := Str_Vectors.Element (V, 1);
      begin
         Assert (Ops.To_String (First) = "hello",
                 "First element should be 'hello'");
      end;
   end Test_Append_String;

   procedure Test_Get_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, "alpha");
      Str_Vectors.Append_String (V, "beta");
      Str_Vectors.Append_String (V, "gamma");

      Assert (Str_Vectors.Get_String (V, 1) = "alpha",
              "First should be 'alpha'");
      Assert (Str_Vectors.Get_String (V, 2) = "beta",
              "Second should be 'beta'");
      Assert (Str_Vectors.Get_String (V, 3) = "gamma",
              "Third should be 'gamma'");
   end Test_Get_String;

   procedure Test_String_Clear (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : Str_Vectors.Vector (Capacity => 100);
   begin
      Str_Vectors.Append_String (V, "test1");
      Str_Vectors.Append_String (V, "test2");
      Assert (Str_Vectors.Length (V) = 2, "Length should be 2 before clear");

      Str_Vectors.Clear (V);
      Assert (Str_Vectors.Is_Empty (V), "Vector should be empty after clear");
      Assert (Str_Vectors.Length (V) = 0, "Length should be 0 after clear");
   end Test_String_Clear;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Integer_Vector_Test_Case);
      Result.Add_Test (new String_Vector_Test_Case);
      return Result;
   end Suite;

end Aclida_Containers_Tests;
