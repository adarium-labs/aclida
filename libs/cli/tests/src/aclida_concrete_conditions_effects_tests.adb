-------------------------------------------------------------------------------
--  Aclida_Concrete_Conditions_Effects_Tests - Tests for Conditions & Effects
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Arguments;
with Aclida.String_Types; use Aclida.String_Types;
with Aclida.Standard_String_Operations;

package body Aclida_Concrete_Conditions_Effects_Tests is

   use AUnit.Test_Cases.Registration;
   package Ops renames Aclida.Standard_String_Operations;
   package Val renames Aclida.CLI.Validation;
   package Cond renames Aclida.CLI.Validation.Concrete_Conditions;
   package Eff renames Aclida.CLI.Validation.Concrete_Effects;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;

   use type Cond_If.Condition_Interface_Ref;
   use type Eff_If.Effect_Interface_Ref;
   use type Rules.Severity_Level;
   use type Rules.Typed_Rule;

   ---------------------------------------------------------------------------
   --  Test Helper: Mock Arguments
   ---------------------------------------------------------------------------

   package Args renames Aclida.CLI.Arguments;

   Verbose_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("verbose"),
        Description => Ops.To_Unbounded_String ("Verbose output")));

   Debug_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("debug"),
        Description => Ops.To_Unbounded_String ("Debug mode")));

   Output_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("output"),
        Description => Ops.To_Unbounded_String ("Output file")));

   --  Mock arguments for "missing" cases (not recognized by Is_Present)
   Nonexistent_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("nonexistent"),
        Description => Ops.To_Unbounded_String ("Nonexistent option")));

   Missing_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("missing"),
        Description => Ops.To_Unbounded_String ("Missing option")));

   Missing1_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("missing1"),
        Description => Ops.To_Unbounded_String ("Missing option 1")));

   Missing2_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("missing2"),
        Description => Ops.To_Unbounded_String ("Missing option 2")));

   Missing3_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("missing3"),
        Description => Ops.To_Unbounded_String ("Missing option 3")));

   None1_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("none1"),
        Description => Ops.To_Unbounded_String ("None option 1")));

   None2_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag
       (Long_Name => Ops.To_Unbounded_String ("none2"),
        Description => Ops.To_Unbounded_String ("None option 2")));

   ---------------------------------------------------------------------------
   --  Test Helper Functions
   ---------------------------------------------------------------------------

   function Is_Present (Option_Name : String) return Boolean is
   begin
      return Option_Name = "verbose" or else Option_Name = "debug"
         or else Option_Name = "output";
   end Is_Present;

   function Get_Value (Option_Name : String) return String is
   begin
      if Option_Name = "output" then
         return "file.txt";
      elsif Option_Name = "verbose" then
         return "true";
      else
         return "";
      end if;
   end Get_Value;

   ---------------------------------------------------------------------------
   --  Test Case: Concrete Conditions
   ---------------------------------------------------------------------------

   type Condition_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Condition_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Condition_Test);

   procedure Test_Present_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Present_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Condition_Both_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Condition_One_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Condition_One_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Condition_Both_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Not_Condition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Never_Condition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Get_Primary_Option (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Condition_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Concrete Condition Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Condition_Test) is
   begin
      Register_Routine (T, Test_Present_Condition_True'Access,
                        "Present condition returns true");
      Register_Routine (T, Test_Present_Condition_False'Access,
                        "Present condition returns false");
      Register_Routine (T, Test_Absent_Condition_True'Access,
                        "Absent condition returns true");
      Register_Routine (T, Test_Absent_Condition_False'Access,
                        "Absent condition returns false");
      Register_Routine (T, Test_And_Condition_Both_True'Access,
                        "AND condition with both true");
      Register_Routine (T, Test_And_Condition_One_False'Access,
                        "AND condition with one false");
      Register_Routine (T, Test_Or_Condition_One_True'Access,
                        "OR condition with one true");
      Register_Routine (T, Test_Or_Condition_Both_False'Access,
                        "OR condition with both false");
      Register_Routine (T, Test_Not_Condition'Access,
                        "NOT condition");
      Register_Routine (T, Test_Always_Condition'Access,
                        "Always condition");
      Register_Routine (T, Test_Never_Condition'Access,
                        "Never condition");
      Register_Routine (T, Test_Condition_To_String'Access,
                        "Condition to string");
      Register_Routine (T, Test_Condition_Get_Primary_Option'Access,
                        "Get primary option name");
      Register_Routine (T, Test_Condition_Argument_Access'Access,
                        "Create conditions from Argument_Access");
   end Register_Tests;

   procedure Test_Present_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
   begin
      Assert (C.Evaluate (Is_Present'Access, Get_Value'Access),
              "Present condition should return true for present option");
   end Test_Present_Condition_True;

   procedure Test_Present_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
   begin
      Assert (not C.Evaluate (Is_Present'Access, Get_Value'Access),
              "Present condition should return false for absent option");
   end Test_Present_Condition_False;

   procedure Test_Absent_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Nonexistent_Arg);
   begin
      Assert (C.Evaluate (Is_Present'Access, Get_Value'Access),
              "Absent condition should return true for absent option");
   end Test_Absent_Condition_True;

   procedure Test_Absent_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Verbose_Arg);
   begin
      Assert (not C.Evaluate (Is_Present'Access, Get_Value'Access),
              "Absent condition should return false for present option");
   end Test_Absent_Condition_False;

   procedure Test_And_Condition_Both_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right : constant Cond_If.Condition_Interface_Ref := Cond.Present (Debug_Arg);
      And_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_And_Condition (Left, Right);
   begin
      Assert (And_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "AND condition should return true when both are true");
   end Test_And_Condition_Both_True;

   procedure Test_And_Condition_One_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      And_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_And_Condition (Left, Right);
   begin
      Assert (not And_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "AND condition should return false when one is false");
   end Test_And_Condition_One_False;

   procedure Test_Or_Condition_One_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      Or_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Or_Condition (Left, Right);
   begin
      Assert (Or_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "OR condition should return true when one is true");
   end Test_Or_Condition_One_True;

   procedure Test_Or_Condition_Both_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Cond_If.Condition_Interface_Ref := Cond.Present (None1_Arg);
      Right : constant Cond_If.Condition_Interface_Ref := Cond.Present (None2_Arg);
      Or_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Or_Condition (Left, Right);
   begin
      Assert (not Or_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "OR condition should return false when both are false");
   end Test_Or_Condition_Both_False;

   procedure Test_Not_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Inner : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Not_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Not_Condition (Inner);
   begin
      Assert (not Not_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "NOT condition should invert inner condition");
   end Test_Not_Condition;

   procedure Test_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Always_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Always;
   begin
      Assert (Always_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "Always condition should always return true");
   end Test_Always_Condition;

   procedure Test_Never_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Never_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Never;
   begin
      Assert (not Never_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "Never condition should always return false");
   end Test_Never_Condition;

   procedure Test_Condition_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Absent_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Debug_Arg);
      Always_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Always;
      Never_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Never;
      And_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_And_Condition (Present_Cond, Absent_Cond);
      Or_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Or_Condition (Present_Cond, Absent_Cond);
      Not_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Not_Condition (Present_Cond);
   begin
      Assert (Ops.Length (Present_Cond.To_String) > 0,
              "Present condition should have string representation");
      Assert (Ops.Length (Absent_Cond.To_String) > 0,
              "Absent condition should have string representation");
      Assert (Ops.Length (Always_Cond.To_String) > 0,
              "Always condition should have string representation");
      Assert (Ops.Length (Never_Cond.To_String) > 0,
              "Never condition should have string representation");
      Assert (Ops.Length (And_Cond.To_String) > 0,
              "AND condition should have string representation");
      Assert (Ops.Length (Or_Cond.To_String) > 0,
              "OR condition should have string representation");
      Assert (Ops.Length (Not_Cond.To_String) > 0,
              "NOT condition should have string representation");
   end Test_Condition_To_String;

   procedure Test_Condition_Get_Primary_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Absent_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Debug_Arg);
      Always_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Always;
      Never_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Never;
      And_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_And_Condition (Present_Cond, Absent_Cond);
      Or_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Or_Condition (Present_Cond, Absent_Cond);
      Not_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_Not_Condition (Present_Cond);
   begin
      Assert (Ops.To_String (Present_Cond.Get_Primary_Option_Name) = "verbose",
              "Present condition should return correct option name");
      Assert (Ops.To_String (Absent_Cond.Get_Primary_Option_Name) = "debug",
              "Absent condition should return correct option name");
      Assert (Ops.Length (Always_Cond.Get_Primary_Option_Name) = 0,
              "Always condition should return empty string");
      Assert (Ops.Length (Never_Cond.Get_Primary_Option_Name) = 0,
              "Never condition should return empty string");
      Assert (Ops.To_String (And_Cond.Get_Primary_Option_Name) = "verbose",
              "AND condition should return left option name");
      Assert (Ops.To_String (Or_Cond.Get_Primary_Option_Name) = "verbose",
              "OR condition should return left option name");
      Assert (Ops.To_String (Not_Cond.Get_Primary_Option_Name) = "verbose",
              "NOT condition should return inner option name");
   end Test_Condition_Get_Primary_Option;

   procedure Test_Condition_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Present (Verbose_Arg);
      Absent_Cond : constant Cond_If.Condition_Interface_Ref :=
        Cond.Absent (Nonexistent_Arg);
   begin
      Assert (Present_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "Present condition from Argument_Access should work");
      Assert (Absent_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
              "Absent condition from Argument_Access should work (nonexistent is absent)");
      Assert (Ops.To_String (Present_Cond.Get_Primary_Option_Name) = "verbose",
              "Condition from Argument_Access should have correct name");
   end Test_Condition_Argument_Access;

   ---------------------------------------------------------------------------
   --  Test Case: Concrete Effects
   ---------------------------------------------------------------------------

   type Effect_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Effect_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Effect_Test);

   procedure Test_Must_Have_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_One_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_One_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fail_Effect (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fail_With_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Both_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_One_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_Get_Referenced_Arguments (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_Typed_Argument_Access (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Both_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_Multiple_Missing (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_Multiple_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_To_String_Multi (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_One_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Get_Refs (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Left_Only_Fails (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fail_Effect_To_String_Custom (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Argument_List_Multi (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_To_String_Empty (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_To_String_Single (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Both_Success (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Left_Success (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Right_Success (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Both_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Get_Refs (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Effect_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Concrete Effect Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Effect_Test) is
   begin
      Register_Routine (T, Test_Must_Have_Success'Access,
                        "Must have effect succeeds");
      Register_Routine (T, Test_Must_Have_Failure'Access,
                        "Must have effect fails");
      Register_Routine (T, Test_Must_Have_One_Success'Access,
                        "Must have one effect succeeds");
      Register_Routine (T, Test_Must_Have_One_Failure'Access,
                        "Must have one effect fails");
      Register_Routine (T, Test_Must_Not_Have_Success'Access,
                        "Must not have effect succeeds");
      Register_Routine (T, Test_Must_Not_Have_Failure'Access,
                        "Must not have effect fails");
      Register_Routine (T, Test_Fail_Effect'Access,
                        "Fail effect");
      Register_Routine (T, Test_Fail_With_Message'Access,
                        "Fail effect with message");
      Register_Routine (T, Test_And_Effect_Both_Success'Access,
                        "AND effect with both success");
      Register_Routine (T, Test_And_Effect_One_Failure'Access,
                        "AND effect with one failure");
      Register_Routine (T, Test_Effect_To_String'Access,
                        "Effect to string");
      Register_Routine (T, Test_Effect_Get_Referenced_Arguments'Access,
                        "Get referenced arguments");
      Register_Routine (T, Test_Effect_Typed_Argument_Access'Access,
                        "Create effects from Argument_Access");
      Register_Routine (T, Test_And_Effect_Both_Failure'Access,
                        "AND effect with both failures");
      Register_Routine (T, Test_Must_Have_Multiple_Missing'Access,
                        "Must have with multiple missing");
      Register_Routine (T, Test_Must_Not_Have_Multiple_Present'Access,
                        "Must not have with multiple present");
      Register_Routine (T, Test_Must_Have_To_String_Multi'Access,
                        "Must have To_String with multiple args");
      Register_Routine (T, Test_Must_Have_One_To_String'Access,
                        "Must have one To_String");
      Register_Routine (T, Test_Must_Not_Have_To_String'Access,
                        "Must not have To_String");
      Register_Routine (T, Test_And_Effect_To_String'Access,
                        "AND effect To_String");
      Register_Routine (T, Test_And_Effect_Get_Refs'Access,
                        "AND effect Get_Referenced_Arguments");
      Register_Routine (T, Test_And_Effect_Left_Only_Fails'Access,
                        "AND effect with only left failure");
      Register_Routine (T, Test_Fail_Effect_To_String_Custom'Access,
                        "Fail effect To_String with custom message");
      Register_Routine (T, Test_Format_Argument_List_Multi'Access,
                        "Format argument list with 3+ arguments");
      Register_Routine (T, Test_Must_Have_To_String_Empty'Access,
                        "Must have To_String with empty args");
      Register_Routine (T, Test_Must_Not_Have_To_String_Single'Access,
                        "Must not have To_String with single arg");
      Register_Routine (T, Test_Or_Effect_Both_Success'Access,
                        "OR effect with both success");
      Register_Routine (T, Test_Or_Effect_Left_Success'Access,
                        "OR effect with left success only");
      Register_Routine (T, Test_Or_Effect_Right_Success'Access,
                        "OR effect with right success only");
      Register_Routine (T, Test_Or_Effect_Both_Failure'Access,
                        "OR effect with both failure");
      Register_Routine (T, Test_Or_Effect_To_String'Access,
                        "OR effect To_String");
      Register_Routine (T, Test_Or_Effect_Get_Refs'Access,
                        "OR effect Get_Referenced_Arguments");
   end Register_Tests;

   procedure Test_Must_Have_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Must have should succeed when all required are present");
   end Test_Must_Have_Success;

   procedure Test_Must_Have_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Must have should fail when some required are missing");
   end Test_Must_Have_Failure;

   procedure Test_Must_Have_One_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Options : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Must have one should succeed when at least one is present");
   end Test_Must_Have_One_Success;

   procedure Test_Must_Have_One_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Options : constant Eff.Argument_Access_Array := [Missing1_Arg, Missing2_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Must have one should fail when none are present");
   end Test_Must_Have_One_Failure;

   procedure Test_Must_Not_Have_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Missing1_Arg, Missing2_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Must not have should succeed when all forbidden are absent");
   end Test_Must_Not_Have_Success;

   procedure Test_Must_Not_Have_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Must not have should fail when some forbidden are present");
   end Test_Must_Not_Have_Failure;

   procedure Test_Fail_Effect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Fail effect should always fail");
   end Test_Fail_Effect;

   procedure Test_Fail_With_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Fail_With_Message ("Custom failure message");
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Fail effect with message should always fail");
   end Test_Fail_With_Message;

   procedure Test_And_Effect_Both_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "AND effect should succeed when both succeed");
   end Test_And_Effect_Both_Success;

   procedure Test_And_Effect_One_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "AND effect should fail when one fails");
   end Test_And_Effect_One_Failure;

   procedure Test_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Must_Have_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Fail_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
   begin
      Assert (Ops.Length (Must_Have_Eff.To_String) > 0,
              "Must have effect should have string representation");
      Assert (Ops.Length (Fail_Eff.To_String) > 0,
              "Fail effect should have string representation");
   end Test_Effect_To_String;

   procedure Test_Effect_Get_Referenced_Arguments (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Must_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Must_Have_One_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Required);
      Must_Not_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Required);
      Fail_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Refs1 : constant Eff_If.String_Type_Array := Must_Have_Eff.Get_Referenced_Arguments;
      Refs2 : constant Eff_If.String_Type_Array := Must_Have_One_Eff.Get_Referenced_Arguments;
      Refs3 : constant Eff_If.String_Type_Array := Must_Not_Have_Eff.Get_Referenced_Arguments;
      Refs4 : constant Eff_If.String_Type_Array := Fail_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs1'Length = 2, "Must have should reference 2 arguments");
      Assert (Refs2'Length = 2, "Must have one should reference 2 arguments");
      Assert (Refs3'Length = 2, "Must not have should reference 2 arguments");
      Assert (Refs4'Length = 0, "Fail should reference 0 arguments");
   end Test_Effect_Get_Referenced_Arguments;

   procedure Test_Effect_Typed_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Eff.Argument_Access_Array;
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Must_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Args_Array);
      Must_Have_One_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Args_Array);
      Must_Not_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Args_Array);
      Result1 : constant Val.Validation_Result :=
        Must_Have_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
      Result2 : constant Val.Validation_Result :=
        Must_Have_One_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
      Result3 : constant Val.Validation_Result :=
        Must_Not_Have_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result1),
              "Typed Must have should work with Argument_Access");
      Assert (Val.Single_Results.Is_Success (Result2),
              "Typed Must have one should work with Argument_Access");
      Assert (Val.Single_Results.Is_Failure (Result3),
              "Typed Must not have should work with Argument_Access");
   end Test_Effect_Typed_Argument_Access;

   procedure Test_And_Effect_Both_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing1_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing2_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "AND effect should fail when both fail");
   end Test_And_Effect_Both_Failure;

   procedure Test_Must_Have_Multiple_Missing (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array :=
        [Missing1_Arg, Missing2_Arg, Missing3_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Must have should fail when multiple arguments are missing");
   end Test_Must_Have_Multiple_Missing;

   procedure Test_Must_Not_Have_Multiple_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array :=
        [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Must not have should fail when multiple forbidden arguments are present");
   end Test_Must_Not_Have_Multiple_Present;

   procedure Test_Must_Have_To_String_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Multi_Args : constant Eff.Argument_Access_Array :=
        [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Multi_Args);
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Must have To_String with multiple args should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("verbose")) > 0,
              "To_String should contain argument name");
   end Test_Must_Have_To_String_Multi;

   procedure Test_Must_Have_One_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Args_Array);
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Must have one To_String should produce output");
   end Test_Must_Have_One_To_String;

   procedure Test_Must_Not_Have_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Args_Array);
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Must not have To_String should produce output");
   end Test_Must_Not_Have_To_String;

   procedure Test_And_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Str : constant String := Ops.To_String (And_Eff.To_String);
   begin
      Assert (Str'Length > 0,
              "AND effect To_String should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("and")) > 0,
              "AND effect To_String should contain 'and'");
   end Test_And_Effect_To_String;

   procedure Test_And_Effect_Get_Refs (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Refs : constant Eff_If.String_Type_Array := And_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs'Length = 2,
              "AND effect should reference both arguments");
   end Test_And_Effect_Get_Refs;

   procedure Test_And_Effect_Left_Only_Fails (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_And_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "AND effect should fail when only left fails");
   end Test_And_Effect_Left_Only_Fails;

   procedure Test_Fail_Effect_To_String_Custom (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Fail_With_Message ("Custom failure");
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Fail effect To_String with custom message should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("Custom failure")) > 0,
              "Fail effect To_String should contain custom message");
   end Test_Fail_Effect_To_String_Custom;

   procedure Test_Format_Argument_List_Multi (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array :=
        [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Args_Array);
      Result : constant Val.Validation_Result :=
        Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Must have with 3 present args should succeed");
   end Test_Format_Argument_List_Multi;

   procedure Test_Must_Have_To_String_Empty (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Empty_Args : constant Eff.Argument_Access_Array (1 .. 0) :=
        (others => Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Empty_Args);
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Must have To_String with empty args should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("no requirements")) > 0,
              "To_String should contain 'no requirements' for empty args");
   end Test_Must_Have_To_String_Empty;

   procedure Test_Must_Not_Have_To_String_Single (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Single_Arg : constant Eff.Argument_Access_Array := [1 => Verbose_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Single_Arg);
      Str : constant String := Ops.To_String (Effect.To_String);
   begin
      Assert (Str'Length > 0,
              "Must not have To_String with single arg should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("must not be present")) > 0,
              "To_String should contain 'must not be present'");
   end Test_Must_Not_Have_To_String_Single;

   procedure Test_Or_Effect_Both_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "OR effect should succeed when both succeed");
   end Test_Or_Effect_Both_Success;

   procedure Test_Or_Effect_Left_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "OR effect should succeed when left succeeds");
   end Test_Or_Effect_Left_Success;

   procedure Test_Or_Effect_Right_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "OR effect should succeed when right succeeds");
   end Test_Or_Effect_Right_Success;

   procedure Test_Or_Effect_Both_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing1_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing2_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result :=
        Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "OR effect should fail when both fail");
   end Test_Or_Effect_Both_Failure;

   procedure Test_Or_Effect_To_String (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Str : constant String := Ops.To_String (Or_Eff.To_String);
   begin
      Assert (Str'Length > 0,
              "OR effect To_String should produce output");
      Assert (Ops.Index (Ops.To_Unbounded_String (Str),
              Ops.To_Unbounded_String ("or")) > 0,
              "OR effect To_String should contain 'or'");
   end Test_Or_Effect_To_String;

   procedure Test_Or_Effect_Get_Refs (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect (Left, Right);
      Refs : constant Eff_If.String_Type_Array := Or_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs'Length = 2,
              "OR effect should reference both arguments");
   end Test_Or_Effect_Get_Refs;

   ---------------------------------------------------------------------------
   --  Test Case: Typed Rules
   ---------------------------------------------------------------------------

   type Rule_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Rule_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Rule_Test);

   procedure Test_Rule_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_With_Custom_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_With_Id (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_As_Warning (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Null_Condition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Null_Effect (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Auto_Message_Generation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Effect_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_With_Message_Method (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rule_Equality (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Rule_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Typed Rule Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Rule_Test) is
   begin
      Register_Routine (T, Test_Rule_Success'Access,
                        "Rule evaluation succeeds");
      Register_Routine (T, Test_Rule_Failure'Access,
                        "Rule evaluation fails");
      Register_Routine (T, Test_Rule_Condition_False'Access,
                        "Rule with false condition");
      Register_Routine (T, Test_Rule_With_Custom_Message'Access,
                        "Rule with custom message");
      Register_Routine (T, Test_Rule_With_Id'Access,
                        "Rule with ID");
      Register_Routine (T, Test_Rule_As_Warning'Access,
                        "Rule as warning");
      Register_Routine (T, Test_Rule_Always_Condition'Access,
                        "Rule with always condition");
      Register_Routine (T, Test_Rule_Null_Condition'Access,
                        "Rule with null condition");
      Register_Routine (T, Test_Rule_Null_Effect'Access,
                        "Rule with null effect");
      Register_Routine (T, Test_Rule_Auto_Message_Generation'Access,
                        "Rule auto message generation");
      Register_Routine (T, Test_Rule_Effect_Error_Message'Access,
                        "Rule with effect error message");
      Register_Routine (T, Test_Rule_With_Message_Method'Access,
                        "Rule with_message method");
      Register_Routine (T, Test_Rule_Equality'Access,
                        "Rule equality operator");
   end Register_Tests;

   procedure Test_Rule_Success (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      R : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Rule should succeed when condition is true and effect succeeds");
   end Test_Rule_Success;

   procedure Test_Rule_Failure (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      R : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Rule should fail when condition is true and effect fails");
   end Test_Rule_Failure;

   procedure Test_Rule_Condition_False (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Rule should succeed when condition is false (rule doesn't apply)");
   end Test_Rule_Condition_False;

   procedure Test_Rule_With_Custom_Message (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule :=
        Rules.Rule (Condition, Effect, "Custom error message");
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Rule with custom message should fail");
   end Test_Rule_With_Custom_Message;

   procedure Test_Rule_With_Id (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule :=
        Rules.With_Id (Rules.Rule (Condition, Effect), "rule-001");
   begin
      Assert (Ops.To_String (R.Id) = "rule-001",
              "Rule should have ID 'rule-001'");
   end Test_Rule_With_Id;

   procedure Test_Rule_As_Warning (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule :=
        Rules.As_Warning (Rules.Rule (Condition, Effect));
   begin
      Assert (R.Severity = Rules.Warning,
              "Rule should have Warning severity");
   end Test_Rule_As_Warning;

   procedure Test_Rule_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      R : constant Rules.Typed_Rule := Rules.Rule (Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result),
              "Rule with always condition should evaluate effect");
   end Test_Rule_Always_Condition;

   procedure Test_Rule_Null_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      R : Rules.Typed_Rule;
   begin
      R.Condition := null;
      R.Effect := Effect;
      declare
         Result : constant Val.Validation_Result :=
           Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
      begin
         Assert (Val.Single_Results.Is_Success (Result),
                 "Rule with null condition should succeed (condition is false)");
      end;
   end Test_Rule_Null_Condition;

   procedure Test_Rule_Null_Effect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      R : Rules.Typed_Rule;
   begin
      R.Condition := Condition;
      R.Effect := null;
      declare
         Result : constant Val.Validation_Result :=
           Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
      begin
         Assert (Val.Single_Results.Is_Success (Result),
                 "Rule with null effect should succeed (no effect to apply)");
      end;
   end Test_Rule_Null_Effect;

   procedure Test_Rule_Auto_Message_Generation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Rule should fail and generate auto message");
   end Test_Rule_Auto_Message_Generation;

   procedure Test_Rule_Effect_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      R : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result : constant Val.Validation_Result :=
        Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result),
              "Rule should fail with effect's error message");
   end Test_Rule_Effect_Error_Message;

   procedure Test_Rule_With_Message_Method (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R : constant Rules.Typed_Rule :=
        Rules.With_Message (Rules.Rule (Condition, Effect), "Updated message");
   begin
      Assert (Ops.To_String (R.Message) = "Updated message",
              "With_Message should update message");
   end Test_Rule_With_Message_Method;

   procedure Test_Rule_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R1 : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, "Test");
      R2 : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, "Test");
      R3 : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, "Different");
   begin
      Assert (R1 = R2, "Equal rules should be equal");
      Assert (not (R1 = R3), "Different rules should not be equal");
   end Test_Rule_Equality;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (new Condition_Test);
      Result.Add_Test (new Effect_Test);
      Result.Add_Test (new Rule_Test);
      return Result;
   end Suite;

end Aclida_Concrete_Conditions_Effects_Tests;
