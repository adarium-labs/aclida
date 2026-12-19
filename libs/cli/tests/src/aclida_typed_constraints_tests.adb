-------------------------------------------------------------------------------
--  Aclida_Typed_Constraints_Tests - Tests for Typed Constraint System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-010) @relation(FUNC-VAL-011)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Constraints;
with Aclida.UTF_8;
with Ada.Strings.Fixed;
with String_Types;     use String_Types;

package body Aclida_Typed_Constraints_Tests is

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

   --  A non-ASCII image for the generic Image formal (UTF-8 octets, "zéro").
   function Glyph_Image (Value : Age_Range) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value = 0 then
         return "z" & Character'Val (16#C3#) & Character'Val (16#A9#) & "ro";
      else
         return "other";
      end if;
   end Glyph_Image;

   package Glyph_Rules is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => Age_Range,
        Image           => Glyph_Image,
        Has_Typed_Value => Age_Args.Has_Value,
        Get_Typed_Value => Age_Args.Get_Value);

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
   procedure Test_Image_Formal_Carries_UTF_8_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   use type Cond_If.Condition_Outcome;

   --  Evaluation fixtures. The age option declares the default 25, so its typed value exists
   --  (Has_Typed_Value reads the declared default) and the Is_Present callback decides
   --  presence: no parsing is needed.
   function Age_Option return Age_Args.Argument_Access is
   begin
      return Age_Args.Create_Argument (Name => "age", Default => 25);
   end Age_Option;

   function Always_Present (Argument_Ref : Cond_If.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return True;
   end Always_Present;

   --  The Boolean evaluation of a condition against a present option.
   function Holds (Condition : Cond_If.Condition_Interface_Ref) return Boolean
   is (Condition.all.Evaluate (Is_Present => Always_Present'Access));

   --  The three-valued outcome of a condition against a present option.
   function Outcome_Of (Condition : Cond_If.Condition_Interface_Ref) return Cond_If.Condition_Outcome
   is (Condition.all.Evaluate_Outcome (Is_Present => Always_Present'Access));

   --  llr_9_val.12: every comparison operator, evaluated (Boolean) on a present option of value 25.
   procedure Test_Boolean_Comparisons_On_Present_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Option : constant Age_Args.Argument_Access := Age_Option;
   begin
      Assert (Holds (Age_Args.Constraints (Option).Less_Than (30)), "25 < 30 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Less_Than (25)), "25 < 25 shall not hold");
      Assert (Holds (Age_Args.Constraints (Option).Less_Or_Equal (25)), "25 <= 25 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Less_Or_Equal (24)), "25 <= 24 shall not hold");
      Assert (Holds (Age_Args.Constraints (Option).Greater_Than (20)), "25 > 20 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Greater_Than (25)), "25 > 25 shall not hold");
      Assert (Holds (Age_Args.Constraints (Option).Greater_Or_Equal (25)), "25 >= 25 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Greater_Or_Equal (26)), "25 >= 26 shall not hold");
      Assert (Holds (Age_Args.Constraints (Option).Equals (25)), "25 = 25 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Equals (24)), "25 = 24 shall not hold");
      Assert (Holds (Age_Args.Constraints (Option).Not_Equals (24)), "25 /= 24 shall hold");
      Assert (not Holds (Age_Args.Constraints (Option).Not_Equals (25)), "25 /= 25 shall not hold");
   end Test_Boolean_Comparisons_On_Present_Option;

   --  llr_9_val.12: the outcome of the less-or-equal, greater-or-equal and not-equal comparisons.
   procedure Test_Outcome_Le_Ge_Ne_On_Present_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Option : constant Age_Args.Argument_Access := Age_Option;
   begin
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Less_Or_Equal (25)) = Cond_If.Condition_True,
         "the outcome of 25 <= 25 shall be True");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Less_Or_Equal (24)) = Cond_If.Condition_False,
         "the outcome of 25 <= 24 shall be False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Greater_Or_Equal (24)) = Cond_If.Condition_True,
         "the outcome of 25 >= 24 shall be True");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Greater_Or_Equal (26)) = Cond_If.Condition_False,
         "the outcome of 25 >= 26 shall be False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Not_Equals (24)) = Cond_If.Condition_True,
         "the outcome of 25 /= 24 shall be True");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Not_Equals (25)) = Cond_If.Condition_False,
         "the outcome of 25 /= 25 shall be False");
   end Test_Outcome_Le_Ge_Ne_On_Present_Option;

   --  llr_9_val.12: an in-range condition is true inside its bounds and false
   --  below the minimum and above the maximum.
   procedure Test_Range_Evaluation_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Option : constant Age_Args.Argument_Access := Age_Option;
   begin
      Assert (Holds (Age_Args.Constraints (Option).In_Range (20, 30)), "25 in 20 .. 30 shall hold (Boolean)");
      Assert (not Holds (Age_Args.Constraints (Option).In_Range (26, 30)), "25 below 26 .. 30 shall not hold");
      Assert (not Holds (Age_Args.Constraints (Option).In_Range (10, 24)), "25 above 10 .. 24 shall not hold");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).In_Range (20, 30)) = Cond_If.Condition_True,
         "25 in 20 .. 30 shall have the outcome True");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).In_Range (10, 24)) = Cond_If.Condition_False,
         "25 above 10 .. 24 shall have the outcome False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).In_Range (26, 30)) = Cond_If.Condition_False,
         "25 below 26 .. 30 shall have the outcome False");
   end Test_Range_Evaluation_Bounds;

   --  Conversion-failed callbacks for llr_9_val.34.
   function Conversion_Failed_For_Any (Argument_Ref : Cond_If.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return True;
   end Conversion_Failed_For_Any;

   function Conversion_Failed_For_None (Argument_Ref : Cond_If.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return False;
   end Conversion_Failed_For_None;

   --  llr_9_val.34 (whole clause): a presence callback that answers present for an argument with no typed
   --  value (no declared default, so none is read) makes each typed condition evaluate as for an absent
   --  argument: the Boolean evaluation is False; the outcome is Condition_False when no conversion-failed
   --  callback is given or it reports no failure for the argument, and Condition_Unknown when it reports a
   --  failure. Asserted through the public condition interface, for every comparison operator and for a range.
   procedure Test_Present_Without_Typed_Value_Is_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.34
      pragma Unreferenced (T);
      Option : constant Age_Args.Argument_Access := Age_Args.Create_Argument (Name => "age");
   begin
      Assert
        (not Holds (Age_Args.Constraints (Option).Less_Than (30)), "present without typed value: 'age' < 30 is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Less_Than (30)) = Cond_If.Condition_False,
         "present without typed value: the outcome of 'age' < 30 is False");
      Assert
        (not Holds (Age_Args.Constraints (Option).Less_Or_Equal (30)), "present without typed value: '<=' is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Less_Or_Equal (30)) = Cond_If.Condition_False,
         "present without typed value: the outcome of '<=' is False");
      Assert (not Holds (Age_Args.Constraints (Option).Greater_Than (0)), "present without typed value: '>' is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Greater_Than (0)) = Cond_If.Condition_False,
         "present without typed value: the outcome of '>' is False");
      Assert
        (not Holds (Age_Args.Constraints (Option).Greater_Or_Equal (0)), "present without typed value: '>=' is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Greater_Or_Equal (0)) = Cond_If.Condition_False,
         "present without typed value: the outcome of '>=' is False");
      Assert (not Holds (Age_Args.Constraints (Option).Equals (0)), "present without typed value: '=' is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Equals (0)) = Cond_If.Condition_False,
         "present without typed value: the outcome of '=' is False");
      Assert (not Holds (Age_Args.Constraints (Option).Not_Equals (0)), "present without typed value: '/=' is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).Not_Equals (0)) = Cond_If.Condition_False,
         "present without typed value: the outcome of '/=' is False");
      Assert
        (not Holds (Age_Args.Constraints (Option).In_Range (0, 150)),
         "present without typed value: the range is False");
      Assert
        (Outcome_Of (Age_Args.Constraints (Option).In_Range (0, 150)) = Cond_If.Condition_False,
         "present without typed value: the outcome of the range is False");

      --  A conversion-failed callback that reports no failure leaves the outcome Condition_False; one that
      --  reports a failure gives Condition_Unknown, for a comparison and for a range.
      declare
         Comparison : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Option).Less_Than (30);
         Range_Cond : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Option).In_Range (0, 150);
      begin
         Assert
           (Comparison.all.Evaluate_Outcome
              (Is_Present => Always_Present'Access, Conversion_Failed => Conversion_Failed_For_None'Access)
            = Cond_If.Condition_False,
            "present without typed value, no conversion failure: the comparison outcome is False");
         Assert
           (Range_Cond.all.Evaluate_Outcome
              (Is_Present => Always_Present'Access, Conversion_Failed => Conversion_Failed_For_None'Access)
            = Cond_If.Condition_False,
            "present without typed value, no conversion failure: the range outcome is False");
         Assert
           (Comparison.all.Evaluate_Outcome
              (Is_Present => Always_Present'Access, Conversion_Failed => Conversion_Failed_For_Any'Access)
            = Cond_If.Condition_Unknown,
            "present without typed value, conversion failed: the comparison outcome is Unknown");
         Assert
           (Range_Cond.all.Evaluate_Outcome
              (Is_Present => Always_Present'Access, Conversion_Failed => Conversion_Failed_For_Any'Access)
            = Cond_If.Condition_Unknown,
            "present without typed value, conversion failed: the range outcome is Unknown");
      end;
   end Test_Present_Without_Typed_Value_Is_Absent;

   overriding
   function Name (T : Integer_Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Constraint Builder Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Integer_Constraint_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Less_Than'Access, AUnit.Format ("Create less than condition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Less_Or_Equal'Access, AUnit.Format ("Create less or equal condition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Greater_Than'Access, AUnit.Format ("Create greater than condition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Greater_Or_Equal'Access, AUnit.Format ("Create greater or equal condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Equals'Access, AUnit.Format ("Create equals condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Not_Equals'Access, AUnit.Format ("Create not equals condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_In_Range'Access, AUnit.Format ("Create in range condition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Condition_String_Representation'Access, AUnit.Format ("Condition string representation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Condition_Primary_Option_Name'Access, AUnit.Format ("Condition primary option name")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Image_Formal_Carries_UTF_8_Octets'Access,
          AUnit.Format ("Typed-constraint Image formal carries UTF-8 octets (non-ASCII)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Boolean_Comparisons_On_Present_Option'Access, AUnit.Format ("Boolean comparisons on a present option")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Outcome_Le_Ge_Ne_On_Present_Option'Access, AUnit.Format ("Outcome of le, ge and ne comparisons")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Evaluation_Bounds'Access, AUnit.Format ("Range evaluation at and beyond the bounds")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Present_Without_Typed_Value_Is_Absent'Access,
          AUnit.Format ("Present without typed value evaluates as absent")));
   end Register_Tests;

   procedure Test_Create_Less_Than (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition  : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Less_Than (18);
      Assert (Condition /= null, "Less than condition should be created");
   end Test_Create_Less_Than;

   procedure Test_Create_Less_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition  : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Less_Or_Equal (18);
      Assert (Condition /= null, "Less or equal condition should be created");
   end Test_Create_Less_Or_Equal;

   procedure Test_Create_Greater_Than (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition  : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Greater_Than (65);
      Assert (Condition /= null, "Greater than condition should be created");
   end Test_Create_Greater_Than;

   procedure Test_Create_Greater_Or_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition  : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Age_Args.Constraints (Age_Option).Greater_Or_Equal (21);
      Assert (Condition /= null, "Greater or equal condition should be created");
   end Test_Create_Greater_Or_Equal;

   procedure Test_Create_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Description => "Server port");
      Condition   : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).Equals (8080);
      Assert (Condition /= null, "Equals condition should be created");
   end Test_Create_Equals;

   procedure Test_Create_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Description => "Server port");
      Condition   : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).Not_Equals (80);
      Assert (Condition /= null, "Not equals condition should be created");
   end Test_Create_Not_Equals;

   procedure Test_Create_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Port_Option : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Description => "Server port");
      Condition   : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Port_Args.Constraints (Port_Option).In_Range (1024, 49_151);
      Assert (Condition /= null, "In range condition should be created");
   end Test_Create_In_Range;

   procedure Test_Condition_String_Representation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Cond_Lt    : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Age_Option).Less_Than (18);
      Cond_Ge    : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Age_Option).Greater_Or_Equal (65);
      Cond_Range : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Age_Option).In_Range (18, 65);
      Str_Lt     : constant String := To_Latin_1 (Cond_Lt.To_String);
      Str_Ge     : constant String := To_Latin_1 (Cond_Ge.To_String);
      Str_Range  : constant String := To_Latin_1 (Cond_Range.To_String);
   begin
      --  Verify string representations contain key information
      Assert (Str_Lt'Length > 0, "Less than condition should have string representation");
      Assert (Str_Ge'Length > 0, "Greater or equal condition should have string representation");
      Assert (Str_Range'Length > 0, "Range condition should have string representation");
   end Test_Condition_String_Representation;

   procedure Test_Condition_Primary_Option_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option  : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition   : constant Cond_If.Condition_Interface_Ref := Age_Args.Constraints (Age_Option).Less_Than (18);
      Option_Name : constant String := To_Latin_1 (Condition.Get_Primary_Option_Name);
   begin
      Assert (Option_Name = "age", String'("Primary option name should be 'age', got: ") & Option_Name);
   end Test_Condition_Primary_Option_Name;

   procedure Test_Image_Formal_Carries_UTF_8_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Condition  : constant Cond_If.Condition_Interface_Ref := Glyph_Rules.Make_Equals_Condition (Age_Option, 0);
      --  "= 'zéro'": the UTF-8 octets of the Image formal reach To_String unchanged.
      Expected   : constant String := "= 'z" & Character'Val (16#C3#) & Character'Val (16#A9#) & "ro'";
      Text       : constant Aclida.UTF_8.UTF_8_String := To_UTF_8 (Condition.To_String);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Text, Expected) > 0,
         "the Image formal's UTF-8 text must reach To_String byte for byte; got: " & Text);
   end Test_Image_Formal_Carries_UTF_8_Octets;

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
      AUnit.Test_Cases.Add_Routine (T, (Test_Type_Minimum_Value'Access, AUnit.Format ("Type minimum value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Type_Maximum_Value'Access, AUnit.Format ("Type maximum value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Zero_Boundary'Access, AUnit.Format ("Zero boundary")));
   end Register_Tests;

   procedure Test_Type_Minimum_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option  : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Cond_Ge_Min : Cond_If.Condition_Interface_Ref;
      Cond_Lt_Min : Cond_If.Condition_Interface_Ref;
   begin
      --  Test constraints at type boundaries
      Cond_Ge_Min := Age_Args.Constraints (Age_Option).Greater_Or_Equal (Age_Range'First);
      Cond_Lt_Min := Age_Args.Constraints (Age_Option).Less_Than (Age_Range'First);
      Assert (Cond_Ge_Min /= null and then Cond_Lt_Min /= null, "Minimum boundary constraints should be created");
   end Test_Type_Minimum_Value;

   procedure Test_Type_Maximum_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Age_Option  : constant Age_Args.Argument_Access :=
        Age_Args.Create_Option (Long_Name => "age", Description => "User age");
      Cond_Le_Max : Cond_If.Condition_Interface_Ref;
      Cond_Gt_Max : Cond_If.Condition_Interface_Ref;
   begin
      --  Test constraints at type boundaries
      Cond_Le_Max := Age_Args.Constraints (Age_Option).Less_Or_Equal (Age_Range'Last);
      Cond_Gt_Max := Age_Args.Constraints (Age_Option).Greater_Than (Age_Range'Last);
      Assert (Cond_Le_Max /= null and then Cond_Gt_Max /= null, "Maximum boundary constraints should be created");
   end Test_Type_Maximum_Value;

   procedure Test_Zero_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Port_Option  : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Description => "Server port");
      Cond_Gt_Zero : Cond_If.Condition_Interface_Ref;
      Cond_Eq_Zero : Cond_If.Condition_Interface_Ref;
   begin
      Cond_Gt_Zero := Port_Args.Constraints (Port_Option).Greater_Than (0);
      Cond_Eq_Zero := Port_Args.Constraints (Port_Option).Equals (0);
      Assert (Cond_Gt_Zero /= null and then Cond_Eq_Zero /= null, "Zero boundary constraints should be created");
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
      AUnit.Test_Cases.Add_Routine (T, (Test_Float_Comparisons'Access, AUnit.Format ("Float comparison constraints")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Float_Range'Access, AUnit.Format ("Float range constraints")));
   end Register_Tests;

   procedure Test_Float_Comparisons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Temp_Option : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => "temperature", Description => "Temperature");
      Cond_Lt     : Cond_If.Condition_Interface_Ref;
      Cond_Gt     : Cond_If.Condition_Interface_Ref;
   begin
      Cond_Lt := Temp_Args.Constraints (Temp_Option).Less_Than (0.0);
      Cond_Gt := Temp_Args.Constraints (Temp_Option).Greater_Than (100.0);
      Assert (Cond_Lt /= null and then Cond_Gt /= null, "Float comparison constraints should be created");
   end Test_Float_Comparisons;

   procedure Test_Float_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Temp_Option : constant Temp_Args.Argument_Access :=
        Temp_Args.Create_Option (Long_Name => "temperature", Description => "Temperature");
      Condition   : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Temp_Args.Constraints (Temp_Option).In_Range (-10.0, 40.0);
      Assert (Condition /= null, "Float range constraint should be created");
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
   procedure Test_Enum_Condition_Uses_Custom_Representation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Enum_Constraint_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Constraint Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Enum_Constraint_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Enum_Equals'Access, AUnit.Format ("Enum equals condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Enum_Not_Equals'Access, AUnit.Format ("Enum not equals condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Enum_All_Values'Access, AUnit.Format ("All enum values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Enum_Condition_Uses_Custom_Representation'Access,
          AUnit.Format ("Enum condition string uses custom representation")));
   end Register_Tests;

   procedure Test_Enum_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "level", Description => "Log level");
      Condition    : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Log_Args.Constraints (Level_Option).Equals (Error);
      Assert (Condition /= null, "Enum equals condition should be created");
   end Test_Enum_Equals;

   procedure Test_Enum_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "level", Description => "Log level");
      Condition    : Cond_If.Condition_Interface_Ref;
   begin
      Condition := Log_Args.Constraints (Level_Option).Not_Equals (Debug);
      Assert (Condition /= null, "Enum not equals condition should be created");
   end Test_Enum_Not_Equals;

   procedure Test_Enum_All_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "level", Description => "Log level");
   begin
      --  Test each enum value can be used in a constraint
      for Level in Log_Level loop
         declare
            Condition : constant Cond_If.Condition_Interface_Ref := Log_Args.Constraints (Level_Option).Equals (Level);
         begin
            Assert (Condition /= null, String'("Constraint for ") & Level'Image & String'(" should be created"));
         end;
      end loop;
   end Test_Enum_All_Values;

   procedure Test_Enum_Condition_Uses_Custom_Representation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.12
      pragma Unreferenced (T);
      Level_Option : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "level", Description => "Log level");
   begin
      Log_Args.Reset_Representation_Configuration;
      Log_Args.Set_Value_Representation (Fatal, "fatal-error");

      declare
         Condition   : constant Cond_If.Condition_Interface_Ref := Log_Args.Constraints (Level_Option).Equals (Fatal);
         Condition_S : constant String := To_Latin_1 (Condition.To_String);
      begin
         Assert (Condition_S = "'--level' = 'fatal-error'", "Condition string should use custom enum representation");
      end;

      Log_Args.Reset_Representation_Configuration;
   end Test_Enum_Condition_Uses_Custom_Representation;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Integer_Constraint_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Boundary_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Float_Constraint_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Enum_Constraint_Test));
      return Result;
   end Suite;

end Aclida_Typed_Constraints_Tests;
