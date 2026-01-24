-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments Test Suite - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Containers;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.String_Types;
with Aclida.Standard_String_Operations;
with SPARK.Containers.Formal.Unbounded_Vectors;

package body Aclida_Arguments_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.String_Types;
   package Ops renames Aclida.Standard_String_Operations;
   package Args renames Aclida.CLI.Arguments;

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Argument_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Argument_Test_Access is access all Argument_Test;

   overriding
   function Name (T : Argument_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Test);

   ---------------------------------------------------------------------------
   --  Test Procedures
   ---------------------------------------------------------------------------

   procedure Test_Group_Support (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Flag_Count (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Default_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Set_Flag_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Argument_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arguments Module Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Test) is
   begin
      Register_Routine (T, Test_Group_Support'Access, "Test Group Support");
      Register_Routine (T, Test_Get_Values'Access, "Test Get_Values");
      Register_Routine (T, Test_Get_Flag_Count'Access, "Test Get_Flag_Count");
      Register_Routine (T, Test_Get_Default_Value'Access, "Test Get_Default_Value");
      Register_Routine (T, Test_Set_Flag_Value'Access, "Test Set_Flag_Value");
      Register_Routine (T, Test_Is_Set'Access, "Test Is_Set");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   procedure Test_Group_Support (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Arg : constant Args.Argument_Access :=
        Args.New_Argument (Name     => Ops.To_Unbounded_String ("test"),
                           Group_ID => Ops.To_Unbounded_String ("mygroup"));
   begin
      Assert (Ops.To_String (Args.Get_Group_ID (Arg)) = "mygroup",
              "Group ID should be 'mygroup'");

      Args.Set_Group_ID (Arg.all, Ops.To_Unbounded_String ("newgroup"));
      Assert (Ops.To_String (Args.Get_Group_ID (Arg)) = "newgroup",
              "Group ID should be updated to 'newgroup'");
   end Test_Group_Support;

   procedure Test_Get_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Arg : Args.Argument_Access :=
        Args.New_Argument (Name     => Ops.To_Unbounded_String ("test"),
                           Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      --  Add multiple values
      Args.Add_Value_From_String (Arg.all, Ops.To_Unbounded_String ("value1"));
      Args.Add_Value_From_String (Arg.all, Ops.To_Unbounded_String ("value2"));
      Args.Add_Value_From_String (Arg.all, Ops.To_Unbounded_String ("value3"));

      declare
         Values : constant Args.String_Type_Vectors.Vector := Args.Get_Values (Arg);
      begin
         Assert (Args.String_Type_Vectors.Length (Values) = 3,
                 "Should have 3 values");
         Assert (Ops.To_String (Args.String_Type_Vectors.Element (Values, 1)) = "value1",
                 "First value should be 'value1'");
         Assert (Ops.To_String (Args.String_Type_Vectors.Element (Values, 2)) = "value2",
                 "Second value should be 'value2'");
         Assert (Ops.To_String (Args.String_Type_Vectors.Element (Values, 3)) = "value3",
                 "Third value should be 'value3'");
      end;
   end Test_Get_Values;

   procedure Test_Get_Flag_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Flag : Args.Flag_Access :=
        Args.New_Flag (Long_Name => Ops.To_Unbounded_String ("verbose"));
   begin
      Assert (Args.Get_Flag_Count (Flag) = 0,
              "Initial flag count should be 0");

      --  Simulate flag being set multiple times
      Args.Add_Value_From_String (Flag.all, Empty_String);
      Assert (Args.Get_Flag_Count (Flag) = 1,
              "Flag count should be 1 after first set");

      Args.Add_Value_From_String (Flag.all, Empty_String);
      Assert (Args.Get_Flag_Count (Flag) = 2,
              "Flag count should be 2 after second set");

      Args.Add_Value_From_String (Flag.all, Empty_String);
      Assert (Args.Get_Flag_Count (Flag) = 3,
              "Flag count should be 3 after third set");
   end Test_Get_Flag_Count;

   procedure Test_Get_Default_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Flag_False : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name     => Ops.To_Unbounded_String ("flag1"),
                       Default_Value => False);
      Flag_True : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name     => Ops.To_Unbounded_String ("flag2"),
                       Default_Value => True);
   begin
      Assert (not Args.Get_Default_Value (Flag_False),
              "Flag with default false should return false");
      Assert (Args.Get_Default_Value (Flag_True),
              "Flag with default true should return true");
   end Test_Get_Default_Value;

   procedure Test_Set_Flag_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Flag : Args.Flag_Access :=
        Args.New_Flag (Long_Name     => Ops.To_Unbounded_String ("test"),
                       Default_Value => False);
   begin
      Assert (not Args.Get_Flag (Flag),
              "Flag should initially be false (default)");

      Args.Set_Flag_Value (Flag.all, True);
      Assert (Args.Get_Flag (Flag),
              "Flag should be true after Set_Flag_Value(True)");
      Assert (Args.Get_Flag_Count (Flag) = 1,
              "Flag count should be 1 after setting to true");

      --  Setting to false should still mark it as set
      Args.Set_Flag_Value (Flag.all, False);
      Assert (Args.Is_Set (Flag),
              "Flag should be marked as set even when value is false");
      Assert (Args.Get_Flag_Count (Flag) = 1,
              "Flag count should remain 1 when setting to false");
   end Test_Set_Flag_Value;

   procedure Test_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Arg : Args.Argument_Access :=
        Args.New_Argument (Name => Ops.To_Unbounded_String ("test"));
      Flag : Args.Flag_Access :=
        Args.New_Flag (Long_Name => Ops.To_Unbounded_String ("verbose"));
   begin
      Assert (not Args.Is_Set (Arg),
              "Argument should not be set initially");
      Assert (not Args.Is_Set (Flag),
              "Flag should not be set initially");

      Args.Add_Value_From_String (Arg.all, Ops.To_Unbounded_String ("value"));
      Assert (Args.Is_Set (Arg),
              "Argument should be set after adding value");

      Args.Add_Value_From_String (Flag.all, Empty_String);
      Assert (Args.Is_Set (Flag),
              "Flag should be set after adding value");
   end Test_Is_Set;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
      T : constant Argument_Test_Access := new Argument_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Arguments_Tests;
