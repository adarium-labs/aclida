-------------------------------------------------------------------------------
--  Aclida_Typed_Constraints_Tests - Tests for Typed Constraint System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Test_Suites;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.String_Types; use Aclida.String_Types;
with Aclida.Standard_String_Operations;

package body Aclida_Typed_Constraints_Tests is

   use AUnit.Test_Cases.Registration;
   package Ops renames Aclida.Standard_String_Operations;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   use type Cond_If.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Test Types
   ---------------------------------------------------------------------------

   type Age_Range is range 0 .. 150;
   type Port_Number is range 0 .. 65_535;
   type Temperature is new Float range -273.15 .. 1_000.0;

   package Age_Args is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Temp_Args is new Aclida.CLI.Types.Constrained.Floats (T => Temperature);

   type Log_Level is (Debug, Info, Warning, Error, Fatal);
   package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);

   ---------------------------------------------------------------------------
   --  Test Case: Integer Constraint Builder API
   ---------------------------------------------------------------------------

   type Integer_Constraint_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Integer_Constraint_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Integer_Constraint_Test);

   procedure Test_Create_Less_Than (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Less_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Greater_Than (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Greater_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_String_Representation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Primary_Option_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Integer_Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Constraint Builder Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Integer_Constraint_Test) is
   begin
      Register_Routine (T, Test_Create_Less_Than'Access,
                        "Create less than condition");
      Register_Routine (T, Test_Create_Less_Or_Equal'Access,
                        "Create less or equal condition");
      Register_Routine (T, Test_Create_Greater_Than'Access,
                        "Create greater than condition");
      Register_Routine (T, Test_Create_Greater_Or_Equal'Access,
                        "Create greater or equal condition");
      Register_Routine (T, Test_Create_Equals'Access,
                        "Create equals condition");
      Register_Routine (T, Test_Create_Not_Equals'Access,
                        "Create not equals condition");
      Register_Routine (T, Test_Create_In_Range'Access,
                        "Create in range condition");
      Register_Routine (T, Test_Condition_String_Representation'Access,
                        "Condition string representation");
      Register_Routine (T, Test_Condition_Primary_Option_Name'Access,
                        "Condition primary option name");
   end Register_Tests;

   procedure Test_Create_Less_Than (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Less_Than (18);
      Assert (Condition /= null,
              "Less than condition should be created");
   end Test_Create_Less_Than;

   procedure Test_Create_Less_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Less_Or_Equal (18);
      Assert (Condition /= null,
              "Less or equal condition should be created");
   end Test_Create_Less_Or_Equal;

   procedure Test_Create_Greater_Than (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Greater_Than (65);
      Assert (Condition /= null,
              "Greater than condition should be created");
   end Test_Create_Greater_Than;

   procedure Test_Create_Greater_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Greater_Or_Equal (21);
      Assert (Condition /= null,
              "Greater or equal condition should be created");
   end Test_Create_Greater_Or_Equal;

   procedure Test_Create_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access := Port_Args.Create_Option
        (Long_Name   => To_String_Type ("port"),
         Description => To_String_Type ("Server port"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).Equals (8080);
      Assert (Condition /= null,
              "Equals condition should be created");
   end Test_Create_Equals;

   procedure Test_Create_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access := Port_Args.Create_Option
        (Long_Name   => To_String_Type ("port"),
         Description => To_String_Type ("Server port"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).Not_Equals (80);
      Assert (Condition /= null,
              "Not equals condition should be created");
   end Test_Create_Not_Equals;

   procedure Test_Create_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access := Port_Args.Create_Option
        (Long_Name   => To_String_Type ("port"),
         Description => To_String_Type ("Server port"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).In_Range (1024, 49_151);
      Assert (Condition /= null,
              "In range condition should be created");
   end Test_Create_In_Range;

   procedure Test_Condition_String_Representation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Cond_Lt : constant Cond_If.Condition_Interface_Ref :=
        Age_Args.Constraints (Age_Option).Less_Than (18);
      Cond_Ge : constant Cond_If.Condition_Interface_Ref :=
        Age_Args.Constraints (Age_Option).Greater_Or_Equal (65);
      Cond_Range : constant Cond_If.Condition_Interface_Ref :=
        Age_Args.Constraints (Age_Option).In_Range (18, 65);
      Str_Lt : constant String := Ops.To_String (Cond_Lt.To_String);
      Str_Ge : constant String := Ops.To_String (Cond_Ge.To_String);
      Str_Range : constant String := Ops.To_String (Cond_Range.To_String);
   begin
      --  Verify string representations contain key information
      Assert (Str_Lt'Length > 0,
              "Less than condition should have string representation");
      Assert (Str_Ge'Length > 0,
              "Greater or equal condition should have string representation");
      Assert (Str_Range'Length > 0,
              "Range condition should have string representation");
   end Test_Condition_String_Representation;

   procedure Test_Condition_Primary_Option_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Condition : constant Cond_If.Condition_Interface_Ref :=
        Age_Args.Constraints (Age_Option).Less_Than (18);
      Option_Name : constant String := Ops.To_String (Condition.Get_Primary_Option_Name);
   begin
      Assert (Option_Name = "age",
              "Primary option name should be 'age', got: " & Option_Name);
   end Test_Condition_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Test Case: Boundary Value Tests
   ---------------------------------------------------------------------------

   type Boundary_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Boundary_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Boundary_Test);

   procedure Test_Type_Minimum_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Maximum_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Boundary_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Boundary Value Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Boundary_Test) is
   begin
      Register_Routine (T, Test_Type_Minimum_Value'Access,
                        "Type minimum value");
      Register_Routine (T, Test_Type_Maximum_Value'Access,
                        "Type maximum value");
      Register_Routine (T, Test_Zero_Boundary'Access,
                        "Zero boundary");
   end Register_Tests;

   procedure Test_Type_Minimum_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Cond_Ge_Min : Cond_If.Condition_Interface_Ref;
      Cond_Lt_Min : Cond_If.Condition_Interface_Ref;
   begin
      --  Test constraints at type boundaries
      Cond_Ge_Min := Age_Args.Constraints (Age_Option).Greater_Or_Equal (Age_Range'First);
      Cond_Lt_Min := Age_Args.Constraints (Age_Option).Less_Than (Age_Range'First);
      Assert (Cond_Ge_Min /= null and then Cond_Lt_Min /= null,
              "Minimum boundary constraints should be created");
   end Test_Type_Minimum_Value;

   procedure Test_Type_Maximum_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access := Age_Args.Create_Option
        (Long_Name   => To_String_Type ("age"),
         Description => To_String_Type ("User age"));
      Cond_Le_Max : Cond_If.Condition_Interface_Ref;
      Cond_Gt_Max : Cond_If.Condition_Interface_Ref;
   begin
      --  Test constraints at type boundaries
      Cond_Le_Max := Age_Args.Constraints (Age_Option).Less_Or_Equal (Age_Range'Last);
      Cond_Gt_Max := Age_Args.Constraints (Age_Option).Greater_Than (Age_Range'Last);
      Assert (Cond_Le_Max /= null and then Cond_Gt_Max /= null,
              "Maximum boundary constraints should be created");
   end Test_Type_Maximum_Value;

   procedure Test_Zero_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access := Port_Args.Create_Option
        (Long_Name   => To_String_Type ("port"),
         Description => To_String_Type ("Server port"));
      Cond_Gt_Zero : Cond_If.Condition_Interface_Ref;
      Cond_Eq_Zero : Cond_If.Condition_Interface_Ref;
   begin
      Cond_Gt_Zero := Port_Args.Constraints (Port_Option).Greater_Than (0);
      Cond_Eq_Zero := Port_Args.Constraints (Port_Option).Equals (0);
      Assert (Cond_Gt_Zero /= null and then Cond_Eq_Zero /= null,
              "Zero boundary constraints should be created");
   end Test_Zero_Boundary;

   ---------------------------------------------------------------------------
   --  Test Case: Float Constraint Tests
   ---------------------------------------------------------------------------

   type Float_Constraint_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Float_Constraint_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Float_Constraint_Test);

   procedure Test_Float_Comparisons (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Range (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Float_Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Float Constraint Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Float_Constraint_Test) is
   begin
      Register_Routine (T, Test_Float_Comparisons'Access,
                        "Float comparison constraints");
      Register_Routine (T, Test_Float_Range'Access,
                        "Float range constraints");
   end Register_Tests;

   procedure Test_Float_Comparisons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Option : constant Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name   => To_String_Type ("temperature"),
         Description => To_String_Type ("Temperature"));
      Cond_Lt : Cond_If.Condition_Interface_Ref;
      Cond_Gt : Cond_If.Condition_Interface_Ref;
   begin
      Cond_Lt := Temp_Args.Constraints (Temp_Option).Less_Than (0.0);
      Cond_Gt := Temp_Args.Constraints (Temp_Option).Greater_Than (100.0);
      Assert (Cond_Lt /= null and then Cond_Gt /= null,
              "Float comparison constraints should be created");
   end Test_Float_Comparisons;

   procedure Test_Float_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Temp_Option : constant Temp_Args.Argument_Access := Temp_Args.Create_Option
        (Long_Name   => To_String_Type ("temperature"),
         Description => To_String_Type ("Temperature"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Temp_Args.Constraints (Temp_Option).In_Range (-10.0, 40.0);
      Assert (Condition /= null,
              "Float range constraint should be created");
   end Test_Float_Range;

   ---------------------------------------------------------------------------
   --  Test Case: Enumeration Constraint Tests
   ---------------------------------------------------------------------------

   type Enum_Constraint_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Enum_Constraint_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Enum_Constraint_Test);

   procedure Test_Enum_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enum_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enum_All_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Enum_Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Constraint Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Enum_Constraint_Test) is
   begin
      Register_Routine (T, Test_Enum_Equals'Access,
                        "Enum equals condition");
      Register_Routine (T, Test_Enum_Not_Equals'Access,
                        "Enum not equals condition");
      Register_Routine (T, Test_Enum_All_Values'Access,
                        "All enum values");
   end Register_Tests;

   procedure Test_Enum_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access := Log_Args.Create_Option
        (Long_Name   => To_String_Type ("level"),
         Description => To_String_Type ("Log level"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Log_Args.Constraints (Level_Option).Equals (Error);
      Assert (Condition /= null,
              "Enum equals condition should be created");
   end Test_Enum_Equals;

   procedure Test_Enum_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access := Log_Args.Create_Option
        (Long_Name   => To_String_Type ("level"),
         Description => To_String_Type ("Log level"));
      Condition : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Log_Args.Constraints (Level_Option).Not_Equals (Debug);
      Assert (Condition /= null,
              "Enum not equals condition should be created");
   end Test_Enum_Not_Equals;

   procedure Test_Enum_All_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access := Log_Args.Create_Option
        (Long_Name   => To_String_Type ("level"),
         Description => To_String_Type ("Log level"));
   begin
      --  Test each enum value can be used in a constraint
      for Level in Log_Level loop
         declare
            Condition : constant Cond_If.Condition_Interface_Ref :=
              Log_Args.Constraints (Level_Option).Equals (Level);
         begin
            Assert (Condition /= null,
                    "Constraint for " & Level'Image & " should be created");
         end;
      end loop;
   end Test_Enum_All_Values;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (new Integer_Constraint_Test);
      Result.Add_Test (new Boundary_Test);
      Result.Add_Test (new Float_Constraint_Test);
      Result.Add_Test (new Enum_Constraint_Test);
      return Result;
   end Suite;

end Aclida_Typed_Constraints_Tests;
