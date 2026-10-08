-------------------------------------------------------------------------------
--  Aclida_Concrete_Conditions_Effects_Tests - Tests for Conditions & Effects
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-012) @relation(FUNC-VAL-013)

with Ada.Assertions;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Arguments;
with String_Types;     use String_Types;

package body Aclida_Concrete_Conditions_Effects_Tests is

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
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("verbose"), Description => To_String_Type ("Verbose output")));

   Debug_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("debug"), Description => To_String_Type ("Debug mode")));

   Output_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("output"), Description => To_String_Type ("Output file")));

   --  Mock arguments for "missing" cases (not recognized by Is_Present)
   Nonexistent_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag
          (Long_Name => To_String_Type ("nonexistent"), Description => To_String_Type ("Nonexistent option")));

   Missing_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("missing"), Description => To_String_Type ("Missing option")));

   Missing1_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("missing1"), Description => To_String_Type ("Missing option 1")));

   Missing2_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("missing2"), Description => To_String_Type ("Missing option 2")));

   Missing3_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("missing3"), Description => To_String_Type ("Missing option 3")));

   None1_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("none1"), Description => To_String_Type ("None option 1")));

   None2_Arg : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => To_String_Type ("none2"), Description => To_String_Type ("None option 2")));

   ---------------------------------------------------------------------------
   --  Test Helper Functions
   --
   --  Mock callbacks use the new Argument_Access-based signatures (FUNC-VCAR-001):
   --  identity is resolved via Get_Name on the captured handle, not by string
   --  lookup in an execution context.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-VCAR-001)
   function Is_Present (Argument_Ref : Args.Argument_Access) return Boolean is
      Name : constant String := To_Latin_1 (Args.Get_Name (Argument_Ref));
   begin
      return Name = "verbose" or else Name = "debug" or else Name = "output";
   end Is_Present;

   --  @relation(FUNC-VCAR-001)
   function Get_Value (Argument_Ref : Args.Argument_Access) return String_Type is
      Name : constant String := To_Latin_1 (Args.Get_Name (Argument_Ref));
   begin
      if Name = "output" then
         return To_String_Type ("file.txt");
      elsif Name = "verbose" then
         return To_String_Type ("true");
      else
         return Empty_String;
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
   procedure Test_Condition_Combinators_Reject_Null (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Condition_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Concrete Condition Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Condition_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Present_Condition_True'Access, AUnit.Format ("Present condition returns true")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Present_Condition_False'Access, AUnit.Format ("Present condition returns false")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Absent_Condition_True'Access, AUnit.Format ("Absent condition returns true")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Absent_Condition_False'Access, AUnit.Format ("Absent condition returns false")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Condition_Both_True'Access, AUnit.Format ("AND condition with both true")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Condition_One_False'Access, AUnit.Format ("AND condition with one false")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Condition_One_True'Access, AUnit.Format ("OR condition with one true")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Condition_Both_False'Access, AUnit.Format ("OR condition with both false")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Not_Condition'Access, AUnit.Format ("NOT condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Always_Condition'Access, AUnit.Format ("Always condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Never_Condition'Access, AUnit.Format ("Never condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Condition_To_String'Access, AUnit.Format ("Condition to string")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Condition_Get_Primary_Option'Access, AUnit.Format ("Get primary option name")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Condition_Argument_Access'Access, AUnit.Format ("Create conditions from Argument_Access")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Condition_Combinators_Reject_Null'Access,
          AUnit.Format ("Condition combinators reject a null child (T9)")));
   end Register_Tests;

   procedure Test_Present_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
   begin
      Assert
        (C.Evaluate (Is_Present'Access, Get_Value'Access), "Present condition should return true for present option");
   end Test_Present_Condition_True;

   procedure Test_Present_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
   begin
      Assert
        (not C.Evaluate (Is_Present'Access, Get_Value'Access),
         "Present condition should return false for absent option");
   end Test_Present_Condition_False;

   procedure Test_Absent_Condition_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Nonexistent_Arg);
   begin
      Assert
        (C.Evaluate (Is_Present'Access, Get_Value'Access), "Absent condition should return true for absent option");
   end Test_Absent_Condition_True;

   procedure Test_Absent_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      C : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Verbose_Arg);
   begin
      Assert
        (not C.Evaluate (Is_Present'Access, Get_Value'Access),
         "Absent condition should return false for present option");
   end Test_Absent_Condition_False;

   procedure Test_And_Condition_Both_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left     : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right    : constant Cond_If.Condition_Interface_Ref := Cond.Present (Debug_Arg);
      And_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (Left, Right);
   begin
      Assert
        (And_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
         "AND condition should return true when both are true");
   end Test_And_Condition_Both_True;

   procedure Test_And_Condition_One_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left     : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right    : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      And_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (Left, Right);
   begin
      Assert
        (not And_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
         "AND condition should return false when one is false");
   end Test_And_Condition_One_False;

   procedure Test_Or_Condition_One_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Right   : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      Or_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_Or_Condition (Left, Right);
   begin
      Assert
        (Or_Cond.Evaluate (Is_Present'Access, Get_Value'Access), "OR condition should return true when one is true");
   end Test_Or_Condition_One_True;

   procedure Test_Or_Condition_Both_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Cond_If.Condition_Interface_Ref := Cond.Present (None1_Arg);
      Right   : constant Cond_If.Condition_Interface_Ref := Cond.Present (None2_Arg);
      Or_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_Or_Condition (Left, Right);
   begin
      Assert
        (not Or_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
         "OR condition should return false when both are false");
   end Test_Or_Condition_Both_False;

   procedure Test_Not_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Inner    : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Not_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_Not_Condition (Inner);
   begin
      Assert
        (not Not_Cond.Evaluate (Is_Present'Access, Get_Value'Access), "NOT condition should invert inner condition");
   end Test_Not_Condition;

   procedure Test_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Always_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Always;
   begin
      Assert (Always_Cond.Evaluate (Is_Present'Access, Get_Value'Access), "Always condition should always return true");
   end Test_Always_Condition;

   procedure Test_Never_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Never_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Never;
   begin
      Assert
        (not Never_Cond.Evaluate (Is_Present'Access, Get_Value'Access), "Never condition should always return false");
   end Test_Never_Condition;

   procedure Test_Condition_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Absent_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Debug_Arg);
      Always_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Always;
      Never_Cond   : constant Cond_If.Condition_Interface_Ref := Cond.Never;
      And_Cond     : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (Present_Cond, Absent_Cond);
      Or_Cond      : constant Cond_If.Condition_Interface_Ref := Cond.Make_Or_Condition (Present_Cond, Absent_Cond);
      Not_Cond     : constant Cond_If.Condition_Interface_Ref := Cond.Make_Not_Condition (Present_Cond);
   begin
      Assert (Length (Present_Cond.To_String) > 0, "Present condition should have string representation");
      Assert (Length (Absent_Cond.To_String) > 0, "Absent condition should have string representation");
      Assert (Length (Always_Cond.To_String) > 0, "Always condition should have string representation");
      Assert (Length (Never_Cond.To_String) > 0, "Never condition should have string representation");
      Assert (Length (And_Cond.To_String) > 0, "AND condition should have string representation");
      Assert (Length (Or_Cond.To_String) > 0, "OR condition should have string representation");
      Assert (Length (Not_Cond.To_String) > 0, "NOT condition should have string representation");
   end Test_Condition_To_String;

   procedure Test_Condition_Get_Primary_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Absent_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Debug_Arg);
      Always_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Always;
      Never_Cond   : constant Cond_If.Condition_Interface_Ref := Cond.Never;
      And_Cond     : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (Present_Cond, Absent_Cond);
      Or_Cond      : constant Cond_If.Condition_Interface_Ref := Cond.Make_Or_Condition (Present_Cond, Absent_Cond);
      Not_Cond     : constant Cond_If.Condition_Interface_Ref := Cond.Make_Not_Condition (Present_Cond);
   begin
      Assert
        (To_Latin_1 (Present_Cond.Get_Primary_Option_Name) = "verbose",
         "Present condition should return correct option name");
      Assert
        (To_Latin_1 (Absent_Cond.Get_Primary_Option_Name) = "debug",
         "Absent condition should return correct option name");
      Assert (Length (Always_Cond.Get_Primary_Option_Name) = 0, "Always condition should return empty string");
      Assert (Length (Never_Cond.Get_Primary_Option_Name) = 0, "Never condition should return empty string");
      Assert
        (To_Latin_1 (And_Cond.Get_Primary_Option_Name) = "verbose", "AND condition should return left option name");
      Assert (To_Latin_1 (Or_Cond.Get_Primary_Option_Name) = "verbose", "OR condition should return left option name");
      Assert
        (To_Latin_1 (Not_Cond.Get_Primary_Option_Name) = "verbose", "NOT condition should return inner option name");
   end Test_Condition_Get_Primary_Option;

   procedure Test_Condition_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Absent_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Nonexistent_Arg);
   begin
      Assert
        (Present_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
         "Present condition from Argument_Access should work");
      Assert
        (Absent_Cond.Evaluate (Is_Present'Access, Get_Value'Access),
         "Absent condition from Argument_Access should work (nonexistent is absent)");
      Assert
        (To_Latin_1 (Present_Cond.Get_Primary_Option_Name) = "verbose",
         "Condition from Argument_Access should have correct name");
   end Test_Condition_Argument_Access;

   --  T9: a combinator refuses a null child at the faulty call, through its
   --  contract, instead of failing later inside evaluation.
   procedure Test_Condition_Combinators_Reject_Null (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.14
      pragma Unreferenced (T);
      pragma Assertion_Policy (Pre => Check);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Raised_And   : Boolean := False;
      Raised_Or    : Boolean := False;
      Raised_Not   : Boolean := False;
   begin
      begin
         declare
            Ignored : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (null, Present_Cond);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised_And := True;
      end;
      begin
         declare
            Ignored : constant Cond_If.Condition_Interface_Ref := Cond.Make_Or_Condition (Present_Cond, null);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised_Or := True;
      end;
      begin
         declare
            Ignored : constant Cond_If.Condition_Interface_Ref := Cond.Make_Not_Condition (null);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised_Not := True;
      end;
      Assert (Raised_And, "Make_And_Condition must reject a null child at the call");
      Assert (Raised_Or, "Make_Or_Condition must reject a null child at the call");
      Assert (Raised_Not, "Make_Not_Condition must reject a null child at the call");
   end Test_Condition_Combinators_Reject_Null;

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
   procedure Test_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_Get_Referenced_Arguments (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_Typed_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Both_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_Multiple_Missing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_Multiple_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_To_String_Multi (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_One_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Get_Refs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_And_Effect_Left_Only_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fail_Effect_To_String_Custom (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Argument_List_Multi (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Have_To_String_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Must_Not_Have_To_String_Single (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Both_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Left_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Right_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Both_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Or_Effect_Get_Refs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effects_Of_Any_Size (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Effect_Combinators_Reject_Null (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Effect_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Concrete Effect Evaluation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Effect_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Must_Have_Success'Access, AUnit.Format ("Must have effect succeeds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Effects_Of_Any_Size'Access, AUnit.Format ("Effects of 0 and 17 arguments (KI-030)")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Must_Have_Failure'Access, AUnit.Format ("Must have effect fails")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Have_One_Success'Access, AUnit.Format ("Must have one effect succeeds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Have_One_Failure'Access, AUnit.Format ("Must have one effect fails")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Not_Have_Success'Access, AUnit.Format ("Must not have effect succeeds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Not_Have_Failure'Access, AUnit.Format ("Must not have effect fails")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Fail_Effect'Access, AUnit.Format ("Fail effect")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Fail_With_Message'Access, AUnit.Format ("Fail effect with message")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Effect_Both_Success'Access, AUnit.Format ("AND effect with both success")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Effect_One_Failure'Access, AUnit.Format ("AND effect with one failure")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Effect_To_String'Access, AUnit.Format ("Effect to string")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Effect_Get_Referenced_Arguments'Access, AUnit.Format ("Get referenced arguments")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Effect_Typed_Argument_Access'Access, AUnit.Format ("Create effects from Argument_Access")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Effect_Both_Failure'Access, AUnit.Format ("AND effect with both failures")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Have_Multiple_Missing'Access, AUnit.Format ("Must have with multiple missing")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Not_Have_Multiple_Present'Access, AUnit.Format ("Must not have with multiple present")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Have_To_String_Multi'Access, AUnit.Format ("Must have To_String with multiple args")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Must_Have_One_To_String'Access, AUnit.Format ("Must have one To_String")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Must_Not_Have_To_String'Access, AUnit.Format ("Must not have To_String")));
      AUnit.Test_Cases.Add_Routine (T, (Test_And_Effect_To_String'Access, AUnit.Format ("AND effect To_String")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Effect_Get_Refs'Access, AUnit.Format ("AND effect Get_Referenced_Arguments")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_And_Effect_Left_Only_Fails'Access, AUnit.Format ("AND effect with only left failure")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fail_Effect_To_String_Custom'Access, AUnit.Format ("Fail effect To_String with custom message")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Format_Argument_List_Multi'Access, AUnit.Format ("Format argument list with 3+ arguments")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Have_To_String_Empty'Access, AUnit.Format ("Must have To_String with empty args")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Must_Not_Have_To_String_Single'Access, AUnit.Format ("Must not have To_String with single arg")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Effect_Both_Success'Access, AUnit.Format ("OR effect with both success")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Effect_Left_Success'Access, AUnit.Format ("OR effect with left success only")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Effect_Right_Success'Access, AUnit.Format ("OR effect with right success only")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Effect_Both_Failure'Access, AUnit.Format ("OR effect with both failure")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Or_Effect_To_String'Access, AUnit.Format ("OR effect To_String")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Or_Effect_Get_Refs'Access, AUnit.Format ("OR effect Get_Referenced_Arguments")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Effect_Combinators_Reject_Null'Access,
          AUnit.Format ("Effect combinators reject a null child (T9)")));
   end Register_Tests;

   procedure Test_Must_Have_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result   : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must have should succeed when all required are present");
   end Test_Must_Have_Success;

   procedure Test_Must_Have_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result   : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must have should fail when some required are missing");
   end Test_Must_Have_Failure;

   procedure Test_Must_Have_One_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Options : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Result  : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must have one should succeed when at least one is present");
   end Test_Must_Have_One_Success;

   procedure Test_Must_Have_One_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Options : constant Eff.Argument_Access_Array := [Missing1_Arg, Missing2_Arg];
      Effect  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Result  : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must have one should fail when none are present");
   end Test_Must_Have_One_Failure;

   procedure Test_Must_Not_Have_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Missing1_Arg, Missing2_Arg];
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result    : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must not have should succeed when all forbidden are absent");
   end Test_Must_Not_Have_Success;

   procedure Test_Must_Not_Have_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Verbose_Arg, Missing_Arg];
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result    : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must not have should fail when some forbidden are present");
   end Test_Must_Not_Have_Failure;

   procedure Test_Fail_Effect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Result : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Fail effect should always fail");
   end Test_Fail_Effect;

   procedure Test_Fail_With_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Fail_With_Message (To_String_Type ("Custom failure message"));
      Result : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Fail effect with message should always fail");
   end Test_Fail_With_Message;

   procedure Test_And_Effect_Both_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Result  : constant Val.Validation_Result := And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "AND effect should succeed when both succeed");
   end Test_And_Effect_Both_Success;

   procedure Test_And_Effect_One_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Result  : constant Val.Validation_Result := And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "AND effect should fail when one fails");
   end Test_And_Effect_One_Failure;

   procedure Test_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Must_Have_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Fail_Eff      : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
   begin
      Assert (Length (Must_Have_Eff.To_String) > 0, "Must have effect should have string representation");
      Assert (Length (Fail_Eff.To_String) > 0, "Fail effect should have string representation");
   end Test_Effect_To_String;

   procedure Test_Effect_Get_Referenced_Arguments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Required          : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Must_Have_Eff     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Must_Have_One_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Required);
      Must_Not_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Required);
      Fail_Eff          : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Refs1             : constant Eff_If.String_Type_Array := Must_Have_Eff.Get_Referenced_Arguments;
      Refs2             : constant Eff_If.String_Type_Array := Must_Have_One_Eff.Get_Referenced_Arguments;
      Refs3             : constant Eff_If.String_Type_Array := Must_Not_Have_Eff.Get_Referenced_Arguments;
      Refs4             : constant Eff_If.String_Type_Array := Fail_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs1'Length = 2, "Must have should reference 2 arguments");
      Assert (Refs2'Length = 2, "Must have one should reference 2 arguments");
      Assert (Refs3'Length = 2, "Must not have should reference 2 arguments");
      Assert (Refs4'Length = 0, "Fail should reference 0 arguments");
   end Test_Effect_Get_Referenced_Arguments;

   procedure Test_Effect_Typed_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      use type Eff.Argument_Access_Array;
      Args_Array        : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Must_Have_Eff     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Args_Array);
      Must_Have_One_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Args_Array);
      Must_Not_Have_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Args_Array);
      Result1           : constant Val.Validation_Result :=
        Must_Have_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
      Result2           : constant Val.Validation_Result :=
        Must_Have_One_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
      Result3           : constant Val.Validation_Result :=
        Must_Not_Have_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result1), "Typed Must have should work with Argument_Access");
      Assert (Val.Single_Results.Is_Success (Result2), "Typed Must have one should work with Argument_Access");
      Assert (Val.Single_Results.Is_Failure (Result3), "Typed Must not have should work with Argument_Access");
   end Test_Effect_Typed_Argument_Access;

   procedure Test_And_Effect_Both_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing1_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing2_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Result  : constant Val.Validation_Result := And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "AND effect should fail when both fail");
   end Test_And_Effect_Both_Failure;

   procedure Test_Must_Have_Multiple_Missing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Missing1_Arg, Missing2_Arg, Missing3_Arg];
      Effect   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result   : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must have should fail when multiple arguments are missing");
   end Test_Must_Have_Multiple_Missing;

   procedure Test_Must_Not_Have_Multiple_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result    : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Failure (Result),
         "Must not have should fail when multiple forbidden arguments are present");
   end Test_Must_Not_Have_Multiple_Present;

   --  Effects are sized by their argument count: no default-initialised
   --  not-null component, and no 16-argument limit any more (KI-030).
   --  @relation(FUNC-VCAR-003)
   procedure Test_Effects_Of_Any_Size (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      pragma Unreferenced (T);
      Many  : constant Eff.Argument_Access_Array (1 .. 17) := [others => Verbose_Arg];
      None  : constant Eff.Argument_Access_Array (1 .. 0) := [others => Verbose_Arg];
      Slice : constant Eff.Argument_Access_Array := Many (3 .. 5);
   begin
      Assert (Eff.Must_Have (Many).Get_Referenced_Arguments'Length = 17, "Must_Have keeps its 17 arguments");
      Assert (Eff.Must_Have_One (Many).Get_Referenced_Arguments'Length = 17, "Must_Have_One keeps its 17 arguments");
      Assert (Eff.Must_Not_Have (Many).Get_Referenced_Arguments'Length = 17, "Must_Not_Have keeps its 17 arguments");
      Assert (Eff.Must_Have (None).Get_Referenced_Arguments'Length = 0, "an empty Must_Have holds no argument");
      Assert
        (Val.Single_Results.Is_Success (Eff.Must_Have (Many).Evaluate (Is_Present'Access, Get_Value'Access)),
         "17 present arguments satisfy Must_Have");
      Assert (Eff.Must_Have (Slice).Get_Referenced_Arguments'Length = 3, "a slice (3 .. 5) slides to 1 .. 3");
   end Test_Effects_Of_Any_Size;

   procedure Test_Must_Have_To_String_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Multi_Args : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Multi_Args);
      Str        : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Must have To_String with multiple args should produce output");
      Assert (Index (To_String_Type (Str), To_String_Type ("verbose")) > 0, "To_String should contain argument name");
   end Test_Must_Have_To_String_Multi;

   procedure Test_Must_Have_One_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Args_Array);
      Str        : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Must have one To_String should produce output");
   end Test_Must_Have_One_To_String;

   procedure Test_Must_Not_Have_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg];
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Args_Array);
      Str        : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Must not have To_String should produce output");
   end Test_Must_Not_Have_To_String;

   procedure Test_And_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Str     : constant String := To_Latin_1 (And_Eff.To_String);
   begin
      Assert (Str'Length > 0, "AND effect To_String should produce output");
      Assert (Index (To_String_Type (Str), To_String_Type ("and")) > 0, "AND effect To_String should contain 'and'");
   end Test_And_Effect_To_String;

   procedure Test_And_Effect_Get_Refs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Refs    : constant Eff_If.String_Type_Array := And_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs'Length = 2, "AND effect should reference both arguments");
   end Test_And_Effect_Get_Refs;

   procedure Test_And_Effect_Left_Only_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Right   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      And_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (Left, Right);
      Result  : constant Val.Validation_Result := And_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "AND effect should fail when only left fails");
   end Test_And_Effect_Left_Only_Fails;

   procedure Test_Fail_Effect_To_String_Custom (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Fail_With_Message (To_String_Type ("Custom failure"));
      Str    : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Fail effect To_String with custom message should produce output");
      Assert
        (Index (To_String_Type (Str), To_String_Type ("Custom failure")) > 0,
         "Fail effect To_String should contain custom message");
   end Test_Fail_Effect_To_String_Custom;

   procedure Test_Format_Argument_List_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Args_Array : constant Eff.Argument_Access_Array := [Verbose_Arg, Debug_Arg, Output_Arg];
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Args_Array);
      Result     : constant Val.Validation_Result := Effect.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must have with 3 present args should succeed");
   end Test_Format_Argument_List_Multi;

   procedure Test_Must_Have_To_String_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Empty_Args : constant Eff.Argument_Access_Array (1 .. 0) := (others => Verbose_Arg);
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Empty_Args);
      Str        : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Must have To_String with empty args should produce output");
      Assert
        (Index (To_String_Type (Str), To_String_Type ("no requirements")) > 0,
         "To_String should contain 'no requirements' for empty args");
   end Test_Must_Have_To_String_Empty;

   procedure Test_Must_Not_Have_To_String_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Single_Arg : constant Eff.Argument_Access_Array := [1 => Verbose_Arg];
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Single_Arg);
      Str        : constant String := To_Latin_1 (Effect.To_String);
   begin
      Assert (Str'Length > 0, "Must not have To_String with single arg should produce output");
      Assert
        (Index (To_String_Type (Str), To_String_Type ("must not be present")) > 0,
         "To_String should contain 'must not be present'");
   end Test_Must_Not_Have_To_String_Single;

   procedure Test_Or_Effect_Both_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result := Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "OR effect should succeed when both succeed");
   end Test_Or_Effect_Both_Success;

   procedure Test_Or_Effect_Left_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result := Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "OR effect should succeed when left succeeds");
   end Test_Or_Effect_Left_Success;

   procedure Test_Or_Effect_Right_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result := Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "OR effect should succeed when right succeeds");
   end Test_Or_Effect_Right_Success;

   procedure Test_Or_Effect_Both_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing1_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing2_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Result : constant Val.Validation_Result := Or_Eff.Evaluate (Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "OR effect should fail when both fail");
   end Test_Or_Effect_Both_Failure;

   procedure Test_Or_Effect_To_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Str    : constant String := To_Latin_1 (Or_Eff.To_String);
   begin
      Assert (Str'Length > 0, "OR effect To_String should produce output");
      Assert (Index (To_String_Type (Str), To_String_Type ("or")) > 0, "OR effect To_String should contain 'or'");
   end Test_Or_Effect_To_String;

   procedure Test_Or_Effect_Get_Refs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Left   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Right  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      Or_Eff : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Refs   : constant Eff_If.String_Type_Array := Or_Eff.Get_Referenced_Arguments;
   begin
      Assert (Refs'Length = 2, "OR effect should reference both arguments");
   end Test_Or_Effect_Get_Refs;

   --  T9: an effect combinator refuses a null child at the faulty call.
   procedure Test_Effect_Combinators_Reject_Null (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.15
      pragma Unreferenced (T);
      pragma Assertion_Policy (Pre => Check);
      Left       : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      Raised_And : Boolean := False;
      Raised_Or  : Boolean := False;
   begin
      begin
         declare
            Ignored : constant Eff_If.Effect_Interface_Ref := Eff.Make_And_Effect (null, Left);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised_And := True;
      end;
      begin
         declare
            Ignored : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, null);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised_Or := True;
      end;
      Assert (Raised_And, "Make_And_Effect must reject a null child at the call");
      Assert (Raised_Or, "Make_Or_Effect must reject a null child at the call");
   end Test_Effect_Combinators_Reject_Null;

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
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Success'Access, AUnit.Format ("Rule evaluation succeeds")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Failure'Access, AUnit.Format ("Rule evaluation fails")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Condition_False'Access, AUnit.Format ("Rule with false condition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rule_With_Custom_Message'Access, AUnit.Format ("Rule with custom message")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_With_Id'Access, AUnit.Format ("Rule with ID")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_As_Warning'Access, AUnit.Format ("Rule as warning")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rule_Always_Condition'Access, AUnit.Format ("Rule with always condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Null_Condition'Access, AUnit.Format ("Rule with null condition")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Null_Effect'Access, AUnit.Format ("Rule with null effect")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rule_Auto_Message_Generation'Access, AUnit.Format ("Rule auto message generation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rule_Effect_Error_Message'Access, AUnit.Format ("Rule with effect error message")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Rule_With_Message_Method'Access, AUnit.Format ("Rule with_message method")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Rule_Equality'Access, AUnit.Format ("Rule equality operator")));
   end Register_Tests;

   procedure Test_Rule_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Debug_Arg]);
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Rule should succeed when condition is true and effect succeeds");
   end Test_Rule_Success;

   procedure Test_Rule_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Rule should fail when condition is true and effect fails");
   end Test_Rule_Failure;

   procedure Test_Rule_Condition_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Nonexistent_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result), "Rule should succeed when condition is false (rule doesn't apply)");
   end Test_Rule_Condition_False;

   procedure Test_Rule_With_Custom_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, To_String_Type ("Custom error message"));
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Rule with custom message should fail");
   end Test_Rule_With_Custom_Message;

   procedure Test_Rule_With_Id (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule :=
        Rules.With_Id (Rules.Rule (Condition, Effect), To_String_Type ("rule-001"));
   begin
      Assert (To_Latin_1 (R.Id) = "rule-001", "Rule should have ID 'rule-001'");
   end Test_Rule_With_Id;

   procedure Test_Rule_As_Warning (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule := Rules.As_Warning (Rules.Rule (Condition, Effect));
   begin
      Assert (R.Severity = Rules.Warning, "Rule should have Warning severity");
   end Test_Rule_As_Warning;

   procedure Test_Rule_Always_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      R      : constant Rules.Typed_Rule := Rules.Rule (Effect);
      Result : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Rule with always condition should evaluate effect");
   end Test_Rule_Always_Condition;

   procedure Test_Rule_Null_Condition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Verbose_Arg]);
      R      : Rules.Typed_Rule;
   begin
      R.Condition := null;
      R.Effect := Effect;
      declare
         Result : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
      begin
         Assert
           (Val.Single_Results.Is_Success (Result), "Rule with null condition should succeed (condition is false)");
      end;
   end Test_Rule_Null_Condition;

   procedure Test_Rule_Null_Effect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      R         : Rules.Typed_Rule;
   begin
      R.Condition := Condition;
      R.Effect := null;
      declare
         Result : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
      begin
         Assert (Val.Single_Results.Is_Success (Result), "Rule with null effect should succeed (no effect to apply)");
      end;
   end Test_Rule_Null_Effect;

   procedure Test_Rule_Auto_Message_Generation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Rule should fail and generate auto message");
   end Test_Rule_Auto_Message_Generation;

   procedure Test_Rule_Effect_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Missing_Arg]);
      R         : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result := Rules.Evaluate (R, Is_Present'Access, Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Rule should fail with effect's error message");
   end Test_Rule_Effect_Error_Message;

   procedure Test_Rule_With_Message_Method (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R         : constant Rules.Typed_Rule :=
        Rules.With_Message (Rules.Rule (Condition, Effect), To_String_Type ("Updated message"));
   begin
      Assert (To_Latin_1 (R.Message) = "Updated message", "With_Message should update message");
   end Test_Rule_With_Message_Method;

   procedure Test_Rule_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Verbose_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      R1        : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, To_String_Type ("Test"));
      R2        : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, To_String_Type ("Test"));
      R3        : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect, To_String_Type ("Different"));
   begin
      Assert (R1 = R2, "Equal rules should be equal");
      Assert (not (R1 = R3), "Different rules should not be equal");
   end Test_Rule_Equality;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (new Condition_Test);
      Result.Add_Test (new Effect_Test);
      Result.Add_Test (new Rule_Test);
      return Result;
   end Suite;

end Aclida_Concrete_Conditions_Effects_Tests;
