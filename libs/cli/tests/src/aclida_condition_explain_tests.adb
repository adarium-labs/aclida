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
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Typed_Constraints;

package body Aclida_Condition_Explain_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;

   --  Typed options for the comparison and range conditions
   type Age_Range is range 0 .. 150;

   package Age_Args is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   function Age_Image (V : Age_Range) return String_Type
   is (To_String_Type (Ada.Strings.Fixed.Trim (V'Image, Ada.Strings.Left)));

   package Age_Rules is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => Age_Range,
        Image           => Age_Image,
        Has_Typed_Value => Age_Args.Has_Value,
        Get_Typed_Value => Age_Args.Get_Value);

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

   --  The options that the Is_Present callback reports as present (null: none)
   Present_Target : Args.Nullable_Argument_Access := null;

   function Target_Present (Argument_Ref : Args.Argument_Access) return Boolean
   is (Args.Nullable_Argument_Access (Argument_Ref) = Present_Target);

   --  The Conversion_Failed callback: every typed value fails to convert
   function Always_Failed (Argument_Ref : Args.Argument_Access) return Boolean is
      pragma Unreferenced (Argument_Ref);
   begin
      return True;
   end Always_Failed;

   function Age_Option return Args.Argument_Access
   is (Age_Args.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("age")));

   function Limit_Option return Args.Argument_Access
   is (Age_Args.Create_Option (Long_Name => To_String_Type ("limit"), Description => To_String_Type ("limit")));

   --  An option with a short name only: its primary name is empty
   function Short_Option return Args.Argument_Access
   is (Age_Args.Create_Option (Short_Name => 'z', Description => To_String_Type ("short")));

   function Text (Cond : Cond_If.Condition_Interface_Ref) return String_Type
   is (Cond.To_String);

   function Join (Left, Right : String_Type) return String_Type
   is (Left & To_String_Type (" and ") & Right);

   function Group (Inner : String_Type) return String_Type
   is (To_String_Type ("(") & Inner & To_String_Type (")"));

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
   --  Library conditions: branches of their Explain (llr_9_val.37)
   ---------------------------------------------------------------------------

   procedure Test_Explain_Library_Absent_Present_Names_Presence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      X       : constant Args.Flag_Access := Make_Flag ("--x");
      Cond    : constant Cond_If.Condition_Interface_Ref := Conds.Absent (Args.Argument_Access (X));
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Present_Target := Args.Nullable_Argument_Access (X);
      Outcome        := Cond_If.Explain (Cond.all, Target_Present'Access, Into => Into);
      Present_Target := null;
      Assert (Outcome = Cond_If.Condition_False, "a present option makes Absent false");
      Assert
        (Cond_If.Length (Into) = 1 and then Is_Entry (Into, 1, X, Cond_If.Role_Present),
         "the presence of the option is the one witness");
   end Test_Explain_Library_Absent_Present_Names_Presence;

   --  Or (unknown, false) is unknown: no operand names a witness
   procedure Test_Explain_Library_Or_Unknown_And_False_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Flag    : constant Args.Flag_Access := Make_Flag ("--f");
      Left    : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age_Option, 18);
      Right   : constant Cond_If.Condition_Interface_Ref := Conds.Present (Args.Argument_Access (Flag));
      Cond    : constant Cond_If.Condition_Interface_Ref := Conds."or" (Left, Right);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Present_Target := null;
      Outcome        :=
        Cond_If.Explain (Cond.all, Target_Present'Access, Conversion_Failed => Always_Failed'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_Unknown, "an unknown operand with a false one is unknown");
      Assert (Cond_If.Length (Into) = 0, "an unknown outcome names no witness");
   end Test_Explain_Library_Or_Unknown_And_False_Is_Unknown;

   --  Or (unknown, true) is true: the true right operand is the one witness
   procedure Test_Explain_Library_Or_Unknown_And_True_Keeps_Right (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Flag    : constant Args.Flag_Access := Make_Flag ("--f");
      Left    : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age_Option, 18);
      Right   : constant Cond_If.Condition_Interface_Ref := Conds.Present (Args.Argument_Access (Flag));
      Cond    : constant Cond_If.Condition_Interface_Ref := Conds."or" (Left, Right);
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Present_Target := Args.Nullable_Argument_Access (Flag);
      Outcome        :=
        Cond_If.Explain (Cond.all, Target_Present'Access, Conversion_Failed => Always_Failed'Access, Into => Into);
      Present_Target := null;
      Assert (Outcome = Cond_If.Condition_True, "an unknown operand with a true one is true");
      Assert
        (Cond_If.Length (Into) = 1 and then Is_Entry (Into, 1, Flag, Cond_If.Role_Present),
         "the true right operand is the one witness");
   end Test_Explain_Library_Or_Unknown_And_True_Keeps_Right;

   --  Not (unknown) is unknown and names no witness
   procedure Test_Explain_Library_Not_Unknown_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.37
      pragma Unreferenced (T);
      Cond    : constant Cond_If.Condition_Interface_Ref :=
        Conds.Make_Not_Condition (Age_Rules.Make_Less_Than_Condition (Age_Option, 18));
      Into    : Cond_If.Involvement_List;
      Outcome : Cond_If.Condition_Outcome;
   begin
      Present_Target := null;
      Outcome        :=
        Cond_If.Explain (Cond.all, Target_Present'Access, Conversion_Failed => Always_Failed'Access, Into => Into);
      Assert (Outcome = Cond_If.Condition_Unknown, "the negation of an unknown operand is unknown");
      Assert (Cond_If.Length (Into) = 0, "an unknown outcome names no witness");
   end Test_Explain_Library_Not_Unknown_Is_Unknown;

   ---------------------------------------------------------------------------
   --  Rule_Text: the text a diagnostic shows for a condition (llr_15_diagnostics.7)
   ---------------------------------------------------------------------------

   --  Not (present) reads as the absence of the option
   procedure Test_Rule_Text_Negated_Presence_Is_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age  : constant Args.Argument_Access := Age_Option;
      Cond : constant Cond_If.Condition_Interface_Ref := Conds.Make_Not_Condition (Conds.Present (Age));
   begin
      Assert (Conds.Rule_Text (Cond.all) = Text (Conds.Absent (Age)), "not present reads as absent");
   end Test_Rule_Text_Negated_Presence_Is_Absence;

   --  A double negation reads as its operand
   procedure Test_Rule_Text_Double_Negation_Reads_As_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age  : constant Args.Argument_Access := Age_Option;
      Cond : constant Cond_If.Condition_Interface_Ref :=
        Conds.Make_Not_Condition (Conds.Make_Not_Condition (Conds.Present (Age)));
   begin
      Assert (Conds.Rule_Text (Cond.all) = Text (Conds.Present (Age)), "not not present reads as present");
   end Test_Rule_Text_Double_Negation_Reads_As_Operand;

   --  Or joins its parts, and a nested And group is parenthesized
   procedure Test_Rule_Text_Or_Joins_Parts_And_Parenthesizes_Group (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age    : constant Args.Argument_Access := Age_Option;
      Limit  : constant Args.Argument_Access := Limit_Option;
      Less18 : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age, 18);
      Less20 : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age, 20);
      Pair   : constant Cond_If.Condition_Interface_Ref := Conds."or" (Conds.Present (Age), Conds.Present (Limit));
      Nested : constant Cond_If.Condition_Interface_Ref :=
        Conds."or" (Conds."and" (Less18, Less20), Conds.Absent (Limit));
   begin
      Assert
        (Conds.Rule_Text (Pair.all)
         = Text (Conds.Present (Age)) & To_String_Type (" or ") & Text (Conds.Present (Limit)),
         "two presences are joined by or");
      Assert
        (Conds.Rule_Text (Nested.all)
         = Group (Join (Text (Less18), Text (Less20))) & To_String_Type (" or ") & Text (Conds.Absent (Limit)),
         "a nested and group is parenthesized before or");
   end Test_Rule_Text_Or_Joins_Parts_And_Parenthesizes_Group;

   --  A presence test on the right of a value test on the left is implied by it
   procedure Test_Rule_Text_Presence_On_Right_Implied_By_Value_On_Left
     (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age  : constant Args.Argument_Access := Age_Option;
      Less : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age, 18);
      Cond : constant Cond_If.Condition_Interface_Ref := Conds."and" (Less, Conds.Present (Age));
   begin
      Assert (Conds.Rule_Text (Cond.all) = Text (Less), "the value alone is written when the presence is implied");
   end Test_Rule_Text_Presence_On_Right_Implied_By_Value_On_Left;

   --  Each atom of the implied-presence test decides on its own: a single
   --  change that breaks one atom keeps the presence test in the text
   procedure Test_Rule_Text_Implied_Decides_On_Each_Atom (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.7
      pragma Unreferenced (T);
      Age    : constant Args.Argument_Access := Age_Option;
      Limit  : constant Args.Argument_Access := Limit_Option;
      Short  : constant Args.Argument_Access := Short_Option;
      Less   : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age, 18);
      Less20 : constant Cond_If.Condition_Interface_Ref := Age_Rules.Make_Less_Than_Condition (Age, 20);
   begin
      --  Base: presence and value on the same option, the value is written
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Less).all) = Text (Less),
         "base: the value alone is written");
      --  Not present on the left: the presence stays
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Absent (Age), Less).all) = Join (Text (Conds.Absent (Age)), Text (Less)),
         "left not present: nothing is implied");
      --  Right operand a presence: not a value test
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Conds.Present (Age)).all)
         = Join (Text (Conds.Present (Age)), Text (Conds.Present (Age))),
         "right presence: nothing is implied");
      --  Right operand an absence
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Conds.Absent (Age)).all)
         = Join (Text (Conds.Present (Age)), Text (Conds.Absent (Age))),
         "right absence: nothing is implied");
      --  Right operand a negated value test
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Conds.Make_Not_Condition (Less)).all)
         = Join (Text (Conds.Present (Age)), Text (Conds.Make_Not_Condition (Less))),
         "right negation: nothing is implied");
      --  Right operand a group: parenthesized, nothing is implied
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Conds."and" (Less, Less20)).all)
         = Join (Text (Conds.Present (Age)), Group (Join (Text (Less), Text (Less20)))),
         "right group: nothing is implied");
      --  Right operand an or group: parenthesized too (an or is not an and)
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Conds."or" (Less, Less20)).all)
         = Join (Text (Conds.Present (Age)), Group (Text (Less) & To_String_Type (" or ") & Text (Less20))),
         "right or group: nothing is implied");
      --  Right operand on another option: the names differ
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Age), Age_Rules.Make_Less_Than_Condition (Limit, 18)).all)
         = Join (Text (Conds.Present (Age)), Text (Age_Rules.Make_Less_Than_Condition (Limit, 18))),
         "other option: nothing is implied");
      --  Option without a long name: the primary name is empty, nothing is implied
      Assert
        (Conds.Rule_Text (Conds."and" (Conds.Present (Short), Age_Rules.Make_Less_Than_Condition (Short, 18)).all)
         = Join (Text (Conds.Present (Short)), Text (Age_Rules.Make_Less_Than_Condition (Short, 18))),
         "empty primary name: nothing is implied");
   end Test_Rule_Text_Implied_Decides_On_Each_Atom;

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
      Register_Routine
        (T,
         Test_Explain_Library_Absent_Present_Names_Presence'Access,
         "Explain Absent true names the presence (Role_Present)");
      Register_Routine
        (T,
         Test_Explain_Library_Or_Unknown_And_False_Is_Unknown'Access,
         "Explain Or unknown and false is unknown, no witness");
      Register_Routine
        (T,
         Test_Explain_Library_Or_Unknown_And_True_Keeps_Right'Access,
         "Explain Or unknown and true is true, right witness kept");
      Register_Routine
        (T, Test_Explain_Library_Not_Unknown_Is_Unknown'Access, "Explain Not unknown is unknown, no witness");
      Register_Routine
        (T, Test_Rule_Text_Negated_Presence_Is_Absence'Access, "Rule_Text not present reads as absent");
      Register_Routine
        (T, Test_Rule_Text_Double_Negation_Reads_As_Operand'Access, "Rule_Text double negation reads as operand");
      Register_Routine
        (T,
         Test_Rule_Text_Or_Joins_Parts_And_Parenthesizes_Group'Access,
         "Rule_Text or joins parts and parenthesizes a group");
      Register_Routine
        (T,
         Test_Rule_Text_Presence_On_Right_Implied_By_Value_On_Left'Access,
         "Rule_Text presence on the right implied by the value on the left");
      Register_Routine
        (T,
         Test_Rule_Text_Implied_Decides_On_Each_Atom'Access,
         "Rule_Text implied presence decides on each atom");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Explain_Test));
      return Result;
   end Suite;

end Aclida_Condition_Explain_Tests;
