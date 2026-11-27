-------------------------------------------------------------------------------
--  Aclida_Condition_Explain_Tests - Direct contract of Explain (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-DIAG-007)

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida_Condition_Explain_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;

   use type Args.Nullable_Argument_Access;
   use type Cond_If.Condition_Outcome;
   use type Cond_If.Involvement_Role;

   ---------------------------------------------------------------------------
   --  Counting extensions: each records the calls made on it
   ---------------------------------------------------------------------------

   Evaluate_Calls : Natural := 0;  --  Evaluate
   Outcome_Calls  : Natural := 0;  --  Evaluate_Outcome
   Collect_Calls  : Natural := 0;  --  Collect_Involved

   procedure Reset is
   begin
      Evaluate_Calls := 0;
      Outcome_Calls  := 0;
      Collect_Calls  := 0;
   end Reset;

   --  An extension that overrides only Evaluate.  When it holds, its
   --  witness is Witness with the value role.
   type Base_Counting is new Cond_If.Condition_Interface with record
      Verdict : Boolean := False;
      Witness : Args.Nullable_Argument_Access := null;
   end record;

   overriding
   function Evaluate
     (Self       : Base_Counting;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Base_Counting) return String_Type;

   overriding
   procedure Collect_Involved
     (Self       : Base_Counting;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function;
      Into       : in out Cond_If.Involvement_List);

   --  The same extension, plus an override of Evaluate_Outcome that returns
   --  Outcome.  Its inherited Evaluate must never be reached through Explain.
   type Counting_Outcome is new Base_Counting with record
      Outcome : Cond_If.Condition_Outcome := Cond_If.Condition_False;
   end record;

   overriding
   function Evaluate_Outcome
     (Self              : Counting_Outcome;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : Base_Counting;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Is_Present, Get_Value);
   begin
      Evaluate_Calls := Evaluate_Calls + 1;
      return Self.Verdict;
   end Evaluate;

   overriding
   function To_String (Self : Base_Counting) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("counting condition");
   end To_String;

   overriding
   procedure Collect_Involved
     (Self       : Base_Counting;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function;
      Into       : in out Cond_If.Involvement_List)
   is
      pragma Unreferenced (Is_Present, Get_Value);
   begin
      Collect_Calls := Collect_Calls + 1;
      Cond_If.Add (Into, Args.Argument_Access (Self.Witness), Cond_If.Role_Value);
   end Collect_Involved;

   overriding
   function Evaluate_Outcome
     (Self              : Counting_Outcome;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Is_Present, Get_Value, Conversion_Failed);
   begin
      Outcome_Calls := Outcome_Calls + 1;
      return Self.Outcome;
   end Evaluate_Outcome;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Never_Present (Argument_Ref : Args.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return False;
   end Never_Present;

   function Make_Flag (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => To_String_Type (Long), Description => To_String_Type ("flag")));

   function Make_Eval (Verdict : Boolean; Witness : Args.Flag_Access) return Cond_If.Condition_Interface_Ref is
   begin
      return new Base_Counting'(Verdict => Verdict, Witness => Args.Nullable_Argument_Access (Witness));
   end Make_Eval;

   function Make_Outcome
     (Outcome : Cond_If.Condition_Outcome;
      Witness : Args.Flag_Access) return Cond_If.Condition_Interface_Ref
   is
   begin
      return
        new Counting_Outcome'
          (Verdict => False, Witness => Args.Nullable_Argument_Access (Witness), Outcome => Outcome);
   end Make_Outcome;

   --  True when the Index-th involvement of List names Arg with Role.
   function Is_Entry
     (List  : Cond_If.Involvement_List;
      Index : Positive;
      Arg   : Args.Flag_Access;
      Role  : Cond_If.Involvement_Role) return Boolean
   is (Cond_If.Element (List, Index).Arg = Args.Nullable_Argument_Access (Arg)
       and then Cond_If.Element (List, Index).Role = Role);

   ---------------------------------------------------------------------------
   --  Default body of Explain: evaluates once, names witnesses when true
   ---------------------------------------------------------------------------

   procedure Test_Explain_Default_Evaluate_Only_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Eval (True, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_True, "a true extension explains a true outcome");
      Assert (Evaluate_Calls = 1, "evaluated once, got" & Evaluate_Calls'Image);
      Assert (Collect_Calls = 1, "Collect_Involved called once on true, got" & Collect_Calls'Image);
      Assert (Cond_If.Length (Into) = 1, "the extension witness is kept");
   end Test_Explain_Default_Evaluate_Only_True;

   procedure Test_Explain_Default_Evaluate_Only_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Eval (False, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_False, "a false extension explains a false outcome");
      Assert (Evaluate_Calls = 1, "evaluated once, got" & Evaluate_Calls'Image);
      Assert (Collect_Calls = 0, "Collect_Involved never called on false, got" & Collect_Calls'Image);
      Assert (Cond_If.Length (Into) = 0, "no witness for a false outcome");
   end Test_Explain_Default_Evaluate_Only_False;

   procedure Test_Explain_Default_Evaluate_Outcome_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Outcome (Cond_If.Condition_True, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_True, "the outcome of Evaluate_Outcome is returned");
      Assert (Outcome_Calls = 1, "dispatched once, got" & Outcome_Calls'Image);
      Assert (Evaluate_Calls = 0, "Evaluate not reached through Explain, got" & Evaluate_Calls'Image);
      Assert (Collect_Calls = 1, "Collect_Involved called once on true, got" & Collect_Calls'Image);
      Assert (Cond_If.Length (Into) = 1, "the extension witness is kept");
   end Test_Explain_Default_Evaluate_Outcome_True;

   procedure Test_Explain_Default_Evaluate_Outcome_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Outcome (Cond_If.Condition_False, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_False, "the false outcome is returned");
      Assert (Outcome_Calls = 1, "dispatched once, got" & Outcome_Calls'Image);
      Assert (Evaluate_Calls = 0, "Evaluate not reached through Explain, got" & Evaluate_Calls'Image);
      Assert (Collect_Calls = 0, "Collect_Involved never called on false, got" & Collect_Calls'Image);
      Assert (Cond_If.Length (Into) = 0, "no witness for a false outcome");
   end Test_Explain_Default_Evaluate_Outcome_False;

   procedure Test_Explain_Default_Evaluate_Outcome_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Outcome (Cond_If.Condition_Unknown, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_Unknown, "the unknown outcome is returned");
      Assert (Outcome_Calls = 1, "dispatched once, got" & Outcome_Calls'Image);
      Assert (Collect_Calls = 0, "Collect_Involved never called on unknown, got" & Collect_Calls'Image);
      Assert (Cond_If.Length (Into) = 0, "no witness for an unknown outcome");
   end Test_Explain_Default_Evaluate_Outcome_Unknown;

   procedure Test_Explain_Default_Appends_To_Existing_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      A       : constant Args.Flag_Access := Make_Flag ("--a");
      B       : constant Args.Flag_Access := Make_Flag ("--b");
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Cond    : constant Cond_If.Condition_Interface_Ref := Make_Eval (True, Witness);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Cond_If.Add (Into, Args.Argument_Access (A), Cond_If.Role_Present);
      Cond_If.Add (Into, Args.Argument_Access (B), Cond_If.Role_Missing);
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_True, "the outcome is True");
      Assert (Cond_If.Length (Into) = 3, "the existing entries are kept, got" & Cond_If.Length (Into)'Image);
      Assert (Is_Entry (Into, 1, A, Cond_If.Role_Present), "the first entry is unchanged");
      Assert (Is_Entry (Into, 2, B, Cond_If.Role_Missing), "the second entry is unchanged");
      Assert (Is_Entry (Into, 3, Witness, Cond_If.Role_Value), "the extension witness is appended last");
   end Test_Explain_Default_Appends_To_Existing_List;

   ---------------------------------------------------------------------------
   --  Library conditions (their own Explain, lot 1b E2)
   ---------------------------------------------------------------------------

   procedure Test_Explain_Library_Present_False_Names_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      X       : constant Args.Flag_Access := Make_Flag ("--x");
      Cond    : constant Cond_If.Condition_Interface_Ref := Conds.Present (Args.Argument_Access (X));
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_False, "an absent option makes Present false");
      Assert (Cond_If.Length (Into) = 1, "the absence is the one witness, got" & Cond_If.Length (Into)'Image);
      Assert
        (Cond_If.Length (Into) = 1 and then Is_Entry (Into, 1, X, Cond_If.Role_Absent),
         "the witness names the absent option with Role_Absent");
   end Test_Explain_Library_Present_False_Names_Absence;

   procedure Test_Explain_Library_Or_Short_Circuit_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Witness : constant Args.Flag_Access := Make_Flag ("--w");
      Left    : constant Cond_If.Condition_Interface_Ref := Make_Eval (True, Witness);
      Right   : constant Cond_If.Condition_Interface_Ref := Make_Eval (True, Witness);
      Cond    : constant Cond_If.Condition_Interface_Ref := Conds."or" (Left, Right);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Reset;
      Outcome := Cond_If.Explain (Cond.all, Never_Present'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_True, "Or of two true operands is true");
      Assert
        (Evaluate_Calls = 1,
         "the first operand is evaluated once and the second not (short-circuit), got" & Evaluate_Calls'Image);
   end Test_Explain_Library_Or_Short_Circuit_Once;

   ---------------------------------------------------------------------------
   --  Involvement list without capacity (D-m)
   ---------------------------------------------------------------------------

   procedure Test_Involvement_List_Add_Beyond_Sixteen_Keeps_All (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Flags : array (1 .. 40) of Args.Flag_Access;
      Into  : Cond_If.Involvement_List;
   begin
      for I in Flags'Range loop
         Flags (I) := Make_Flag ("--f" & Ada.Strings.Fixed.Trim (Natural'Image (I), Ada.Strings.Left));
         Cond_If.Add (Into, Args.Argument_Access (Flags (I)), Cond_If.Role_Present);
      end loop;
      Assert (Cond_If.Length (Into) = 40, "forty involvements are kept, got" & Cond_If.Length (Into)'Image);
      Assert
        (Is_Entry (Into, 1, Flags (1), Cond_If.Role_Present)
         and then Is_Entry (Into, 40, Flags (40), Cond_If.Role_Present),
         "the first and the last involvement are the ones appended");
   end Test_Involvement_List_Add_Beyond_Sixteen_Keeps_All;

   procedure Test_Involvement_List_Add_Deduplicates_Handle_And_Role (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      A    : constant Args.Flag_Access := Make_Flag ("--a");
      Into : Cond_If.Involvement_List;
   begin
      Cond_If.Add (Into, Args.Argument_Access (A), Cond_If.Role_Value);
      Cond_If.Add (Into, Args.Argument_Access (A), Cond_If.Role_Value);
      Cond_If.Add (Into, Args.Argument_Access (A), Cond_If.Role_Present);
      Assert (Cond_If.Length (Into) = 2, "the exact duplicate is dropped, got" & Cond_If.Length (Into)'Image);
      Assert
        (Is_Entry (Into, 1, A, Cond_If.Role_Value) and then Is_Entry (Into, 2, A, Cond_If.Role_Present),
         "the other role of the same argument is kept");
   end Test_Involvement_List_Add_Deduplicates_Handle_And_Role;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   type Explain_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Explain_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Explain_Test);

   overriding
   function Name (T : Explain_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Condition Explain: one-pass contract and involvement list (llr_9_val.37)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Explain_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Explain_Default_Evaluate_Only_True'Access, "Explain default, Evaluate only, true: one evaluation");
      Register_Routine
        (T, Test_Explain_Default_Evaluate_Only_False'Access, "Explain default, Evaluate only, false: no witness");
      Register_Routine
        (T, Test_Explain_Default_Evaluate_Outcome_True'Access, "Explain default, Evaluate_Outcome true: one dispatch");
      Register_Routine
        (T, Test_Explain_Default_Evaluate_Outcome_False'Access, "Explain default, Evaluate_Outcome false: no witness");
      Register_Routine
        (T,
         Test_Explain_Default_Evaluate_Outcome_Unknown'Access,
         "Explain default, Evaluate_Outcome unknown: no witness");
      Register_Routine
        (T, Test_Explain_Default_Appends_To_Existing_List'Access, "Explain appends after the existing entries");
      Register_Routine
        (T,
         Test_Explain_Library_Present_False_Names_Absence'Access,
         "Explain Present false names the absence (Role_Absent)");
      Register_Routine
        (T,
         Test_Explain_Library_Or_Short_Circuit_Once'Access,
         "Explain Or evaluates its operands once (short-circuit)");
      Register_Routine
        (T,
         Test_Involvement_List_Add_Beyond_Sixteen_Keeps_All'Access,
         "Involvement list keeps forty involvements (D-m)");
      Register_Routine
        (T,
         Test_Involvement_List_Add_Deduplicates_Handle_And_Role'Access,
         "Involvement list drops the exact duplicate only");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Explain_Test));
      return Result;
   end Suite;

end Aclida_Condition_Explain_Tests;
