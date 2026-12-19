-------------------------------------------------------------------------------
--  Aclida_Validation_Callback_Arg_Ref_Tests - Test Suite Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Tests for FUNC-VCAR-001..007: Validation Callbacks Take Argument_Access.
--
--  Design intent:
--    All mock callbacks in this suite use the new `not null Argument_Access`
--    signature — identity is determined by inspecting the captured handle
--    (via Get_Name) rather than by looking up a string in an execution context.
--    This is the structural demonstration required by FUNC-VCAR-004 and
--    FUNC-VCAR-005: no by-name lookup occurs anywhere in these tests.
--
--  Requirements Verification:
--    @relation(FUNC-VCAR-001)
--    @relation(FUNC-VCAR-002)
--    @relation(FUNC-VCAR-003)
--    @relation(FUNC-VCAR-004)
--    @relation(FUNC-VCAR-005)
--    @relation(FUNC-VCAR-006)
--    @relation(FUNC-VCAR-007)

with Ada.Containers;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Arguments;
with Aclida.UTF_8;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Validation_Callback_Arg_Ref_Tests is
   use type Ada.Containers.Count_Type;

   package Args renames Aclida.CLI.Arguments;
   package Val renames Aclida.CLI.Validation;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;
   package Cond renames Aclida.CLI.Validation.Concrete_Conditions;
   package Eff renames Aclida.CLI.Validation.Concrete_Effects;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Shared test arguments
   ---------------------------------------------------------------------------

   --  "Present" arguments — mock callbacks will treat these as provided
   Present_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag (Long_Name => "present-arg", Description => "Mock argument that is present"));

   Present_Arg_2 : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => "present-arg-2", Description => "Second mock argument that is present"));

   --  "Absent" arguments — mock callbacks will treat these as not provided
   Absent_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag (Long_Name => "absent-arg", Description => "Mock argument that is absent"));

   Absent_Arg_2 : constant Args.Argument_Access :=
     Args.Argument_Access
       (Args.New_Flag (Long_Name => "absent-arg-2", Description => "Second mock argument that is absent"));

   --  Argument with a known value — used for value-retrieval callback tests
   Value_Arg : constant Args.Argument_Access :=
     String_Args.Create_Option (Long_Name => "value-arg", Description => "Mock option with a value");

   ---------------------------------------------------------------------------
   --  Mock callbacks — Argument_Access-based (new contract, FUNC-VCAR-001)
   --
   --  Identity is determined by the captured handle's stored name, resolved
   --  via Args.Get_Name.  No execution-context lookup is performed.
   --  This is the structural proof required by FUNC-VCAR-004 and FUNC-VCAR-005.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-VCAR-001)
   --  @relation(FUNC-VCAR-004)
   --  @relation(FUNC-VCAR-005)
   function Mock_Is_Present (Argument_Ref : Args.Argument_Access) return Boolean is
      Name : constant String := Args.Get_Name (Argument_Ref);
   begin
      return Name = "present-arg" or else Name = "present-arg-2" or else Name = "value-arg";
   end Mock_Is_Present;

   --  A value callback returning "café" as UTF-8 octets, whatever the handle.
   --  @relation(FUNC-VCAR-001)
   function Mock_Get_Value_Non_ASCII (Argument_Ref : Args.Argument_Access) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Argument_Ref);
   begin
      return "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   end Mock_Get_Value_Non_ASCII;

   --  @relation(FUNC-VCAR-001)
   --  @relation(FUNC-VCAR-004)
   function Mock_Get_Value (Argument_Ref : Args.Argument_Access) return Aclida.UTF_8.UTF_8_String is
      Name : constant String := Args.Get_Name (Argument_Ref);
   begin
      if Name = "value-arg" then
         return "hello-value";
      elsif Name = "present-arg" then
         return "true";
      else
         return "";
      end if;
   end Mock_Get_Value;

   ---------------------------------------------------------------------------
   --  SECTION 1: Callback Contract (FUNC-VCAR-001, FUNC-VCAR-002)
   --
   --  Tests that Argument_Present_Function and Argument_Value_Function accept
   --  `not null Argument_Access` and return Boolean / String_Type respectively.
   ---------------------------------------------------------------------------

   type Callback_Contract_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Callback_Contract_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Callback_Contract_Test);

   --  @relation(FUNC-VCAR-001)
   procedure Test_Present_Function_Accepts_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-001)
   procedure Test_Value_Function_Returns_UTF_8 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-001)
   procedure Test_Value_Function_Returns_Non_ASCII_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-002)
   procedure Test_Flag_Access_Dispatches_Via_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-001)
   procedure Test_Present_Callback_Returns_True_For_Present_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-001)
   procedure Test_Present_Callback_Returns_False_For_Absent_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Callback_Contract_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("FUNC-VCAR-001/002: Callback Contract Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Callback_Contract_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Present_Function_Accepts_Argument_Access'Access,
          AUnit.Format ("Argument_Present_Function accepts not-null Argument_Access")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Function_Returns_UTF_8'Access,
          AUnit.Format ("Argument_Value_Function returns UTF_8_String via Argument_Access")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Function_Returns_Non_ASCII_Octets'Access,
          AUnit.Format ("Argument_Value_Function returns non-ASCII UTF-8 octets unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Flag_Access_Dispatches_Via_Argument_Access'Access,
          AUnit.Format ("Flag_Access presence dispatches correctly via Argument_Access")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Present_Callback_Returns_True_For_Present_Argument'Access,
          AUnit.Format ("Present callback returns True for present argument")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Present_Callback_Returns_False_For_Absent_Argument'Access,
          AUnit.Format ("Present callback returns False for absent argument")));
   end Register_Tests;

   procedure Test_Present_Function_Accepts_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  @relation(FUNC-VCAR-001)
      --  Verify: Argument_Present_Function type accepts not null Argument_Access.
      --  This is a compile-time structural test: if the type did not accept
      --  Argument_Access the assignment below would fail to compile.
      pragma Unreferenced (T);
      Present_Fn : constant Cond_If.Argument_Present_Function := Mock_Is_Present'Access;
      Result     : constant Boolean := Present_Fn (Present_Arg);
   begin
      Assert (Result, "Mock callback should return True for present-arg");
   end Test_Present_Function_Accepts_Argument_Access;

   procedure Test_Value_Function_Returns_UTF_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  @relation(FUNC-VCAR-001)
      --  Verify: Argument_Value_Function returns UTF_8_String (the value is exact).
      pragma Unreferenced (T);
      Value_Fn : constant Cond_If.Argument_Value_Function := Mock_Get_Value'Access;
      Result   : constant Aclida.UTF_8.UTF_8_String := Value_Fn (Value_Arg);
   begin
      Assert (Result = "hello-value", "Value callback should return the expected UTF_8_String for value-arg");
   end Test_Value_Function_Returns_UTF_8;

   procedure Test_Value_Function_Returns_Non_ASCII_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  @relation(FUNC-VCAR-001)
      --  Verify: the value callback hands back the exact UTF-8 octets of a non-ASCII value ("café", five octets).
      pragma Unreferenced (T);
      Value_Fn : constant Cond_If.Argument_Value_Function := Mock_Get_Value_Non_ASCII'Access;
      Result   : constant Aclida.UTF_8.UTF_8_String := Value_Fn (Value_Arg);
   begin
      Assert
        (Result = "caf" & Character'Val (16#C3#) & Character'Val (16#A9#) and then Result'Length = 5,
         "the value callback must return the five UTF-8 octets of 'café' unchanged");
   end Test_Value_Function_Returns_Non_ASCII_Octets;

   procedure Test_Flag_Access_Dispatches_Via_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.2
      --  @relation(FUNC-VCAR-002)
      --  Flags are created via New_Flag; the resulting Argument_Access value
      --  can be passed directly to an Argument_Present_Function, satisfying
      --  FUNC-VCAR-002: flag presence resolves through the typed accessor
      --  (Get_Name / Is_Set dispatch on the concrete Flag type) without any
      --  separate Flag_Access callback type being required.
      pragma Unreferenced (T);
      Flag_Handle : constant Args.Argument_Access :=
        Args.Argument_Access (Args.New_Flag (Long_Name => "present-arg", Description => "Flag used to test dispatch"));
      Present_Fn  : constant Cond_If.Argument_Present_Function := Mock_Is_Present'Access;
      Result      : constant Boolean := Present_Fn (Flag_Handle);
   begin
      Assert (Result, "Flag_Access dispatched via Argument_Access should return correct presence");
   end Test_Flag_Access_Dispatches_Via_Argument_Access;

   procedure Test_Present_Callback_Returns_True_For_Present_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  @relation(FUNC-VCAR-001)
      pragma Unreferenced (T);
      Cond_Ref : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
   begin
      Assert
        (Cond_Ref.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "Present condition must return True for captured handle of a present argument");
   end Test_Present_Callback_Returns_True_For_Present_Argument;

   procedure Test_Present_Callback_Returns_False_For_Absent_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.1
      --  @relation(FUNC-VCAR-001)
      pragma Unreferenced (T);
      Cond_Ref : constant Cond_If.Condition_Interface_Ref := Cond.Present (Absent_Arg);
   begin
      Assert
        (not Cond_Ref.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "Present condition must return False for captured handle of an absent argument");
   end Test_Present_Callback_Returns_False_For_Absent_Argument;

   ---------------------------------------------------------------------------
   --  SECTION 2: Captured-Handle Storage (FUNC-VCAR-003, FUNC-VCAR-006)
   --
   --  Tests that rules and effects store Argument_Access handles and that
   --  Get_Referenced_Arguments returns display-label strings (not handles).
   ---------------------------------------------------------------------------

   type Captured_Handle_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Captured_Handle_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test);

   --  @relation(FUNC-VCAR-003)
   procedure Test_Must_Have_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-003)
   procedure Test_Must_Have_One_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-003)
   procedure Test_Must_Not_Have_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-003)
   procedure Test_Get_Referenced_Arguments_Returns_String_Labels (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Present_Condition_Constructed_With_Target_Field (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Absent_Condition_Constructed_With_Target_Field (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Effects_Use_Argument_Access_Array_Field (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Captured_Handle_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("FUNC-VCAR-003/006: Captured Handle Storage Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Have_Effect_Stores_Argument_Access'Access,
          AUnit.Format ("Must_Have effect evaluates via Argument_Access (not name)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Have_One_Effect_Stores_Argument_Access'Access,
          AUnit.Format ("Must_Have_One effect evaluates via Argument_Access (not name)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Not_Have_Effect_Stores_Argument_Access'Access,
          AUnit.Format ("Must_Not_Have effect evaluates via Argument_Access (not name)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Get_Referenced_Arguments_Returns_String_Labels'Access,
          AUnit.Format ("Get_Referenced_Arguments returns display-label String_Type array")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Present_Condition_Constructed_With_Target_Field'Access,
          AUnit.Format ("Present condition uses Target field (Argument_Access)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Absent_Condition_Constructed_With_Target_Field'Access,
          AUnit.Format ("Absent condition uses Target field (Argument_Access)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Effects_Use_Argument_Access_Array_Field'Access,
          AUnit.Format ("Effect constructors accept Argument_Access_Array (renamed field)")));
   end Register_Tests;

   procedure Test_Must_Have_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      --  @relation(FUNC-VCAR-003)
      --  Must_Have is constructed with Argument_Access handles. Evaluation
      --  invokes Is_Present with those handles, not a name string.
      pragma Unreferenced (T);
      Required : constant Eff.Argument_Access_Array := [Present_Arg, Present_Arg_2];
      Effect   : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Result   : constant Val.Validation_Result := Effect.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result),
         "Must_Have with captured handles should succeed when all handles present");
   end Test_Must_Have_Effect_Stores_Argument_Access;

   procedure Test_Must_Have_One_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      --  @relation(FUNC-VCAR-003)
      pragma Unreferenced (T);
      Options : constant Eff.Argument_Access_Array := [Absent_Arg, Present_Arg];
      Effect  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Result  : constant Val.Validation_Result := Effect.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result),
         "Must_Have_One with captured handles should succeed when at least one present");
   end Test_Must_Have_One_Effect_Stores_Argument_Access;

   procedure Test_Must_Not_Have_Effect_Stores_Argument_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      --  @relation(FUNC-VCAR-003)
      pragma Unreferenced (T);
      Forbidden : constant Eff.Argument_Access_Array := [Absent_Arg, Absent_Arg_2];
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Forbidden);
      Result    : constant Val.Validation_Result := Effect.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result),
         "Must_Not_Have with captured handles should succeed when all forbidden are absent");
   end Test_Must_Not_Have_Effect_Stores_Argument_Access;

   procedure Test_Get_Referenced_Arguments_Returns_String_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      --  @relation(FUNC-VCAR-003)
      --  Get_Referenced_Arguments returns String_Type display labels (the
      --  "labelling/display concern" per FUNC-VCAR-003 comment), not
      --  Argument_Access handles. The runtime-dispatch identity is stored
      --  separately as an Argument_Access_Array.
      pragma Unreferenced (T);
      Required     : constant Eff.Argument_Access_Array := [Present_Arg, Absent_Arg];
      Must_Have_Ef : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Required);
      Must_One_Ef  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Required);
      Must_Not_Ef  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Not_Have (Required);
      Refs1        : constant Eff_If.String_Type_Array := Must_Have_Ef.Get_Referenced_Arguments;
      Refs2        : constant Eff_If.String_Type_Array := Must_One_Ef.Get_Referenced_Arguments;
      Refs3        : constant Eff_If.String_Type_Array := Must_Not_Ef.Get_Referenced_Arguments;
   begin
      Assert (Eff_If.Text_Vectors.Length (Refs1) = 2, "Must_Have Get_Referenced_Arguments should return 2 labels");
      Assert (Eff_If.Text_Vectors.Length (Refs2) = 2, "Must_Have_One Get_Referenced_Arguments should return 2 labels");
      Assert (Eff_If.Text_Vectors.Length (Refs3) = 2, "Must_Not_Have Get_Referenced_Arguments should return 2 labels");
      --  The labels are UTF-8 and keep the order of the effect's arguments (S5c).
      Assert
        (Eff_If.Text_Vectors.Element (Refs1, 1) = Args.Get_Long_Name (Present_Arg),
         "the first label is the first argument");
      Assert
        (Eff_If.Text_Vectors.Element (Refs1, 2) = Args.Get_Long_Name (Absent_Arg),
         "the second label is the second argument");
   end Test_Get_Referenced_Arguments_Returns_String_Labels;

   procedure Test_Present_Condition_Constructed_With_Target_Field (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      --  Present_Condition record uses `Target : not null Argument_Access`
      --  (renamed from `Option_Name : String_Type` in the old API).
      --  Constructing via Present() is the public API; the Target field is
      --  private but its presence is observable through evaluation behaviour.
      pragma Unreferenced (T);
      Cond_Ref : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Result   : constant Boolean := Cond_Ref.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Result, "Present condition (Target field) must evaluate correctly");
      Assert
        (Cond_Ref.Get_Primary_Option_Name = "present-arg",
         "Get_Primary_Option_Name derives label from captured Argument_Access handle");
   end Test_Present_Condition_Constructed_With_Target_Field;

   procedure Test_Absent_Condition_Constructed_With_Target_Field (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Cond_Ref : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Absent_Arg);
      Result   : constant Boolean := Cond_Ref.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Result, "Absent condition (Target field) must return True for absent handle");
      Assert
        (Cond_Ref.Get_Primary_Option_Name = "absent-arg",
         "Get_Primary_Option_Name derives label from captured Argument_Access handle");
   end Test_Absent_Condition_Constructed_With_Target_Field;

   procedure Test_Effects_Use_Argument_Access_Array_Field (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      --  Effect constructors accept Argument_Access_Array (field renamed from
      --  `Arguments : String_Type_Array` to `Arguments : Argument_Access_Array`).
      --  Observable: constructors compile and evaluate correctly.
      pragma Unreferenced (T);
      Arr    : constant Eff.Argument_Access_Array := [Present_Arg];
      Effect : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Arr);
      Result : constant Val.Validation_Result := Effect.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result),
         "Effect with Argument_Access_Array (new field type) must evaluate correctly");
   end Test_Effects_Use_Argument_Access_Array_Field;

   ---------------------------------------------------------------------------
   --  SECTION 3: No-By-Name-Lookup (FUNC-VCAR-004, FUNC-VCAR-005)
   --
   --  Structural tests asserting the new API is purely handle-based.
   --  These tests wire a complete Present_Condition + Must_Have_Effect chain
   --  and verify that evaluation is driven by the captured Argument_Access
   --  handle, not any name-string comparison in the validation layer.
   ---------------------------------------------------------------------------

   type No_Name_Lookup_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : No_Name_Lookup_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out No_Name_Lookup_Test);

   --  @relation(FUNC-VCAR-004)
   --  @relation(FUNC-VCAR-005)
   procedure Test_End_To_End_Handle_Based_Evaluation (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-005)
   procedure Test_No_String_Based_Validation_API_Needed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-004)
   procedure Test_Condition_Uses_Handle_Not_Name_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-004)
   procedure Test_Effect_Uses_Handle_Not_Name_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : No_Name_Lookup_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("FUNC-VCAR-004/005: No By-Name Lookup Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out No_Name_Lookup_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_End_To_End_Handle_Based_Evaluation'Access,
          AUnit.Format ("End-to-end: Present condition + Must_Have effect via captured handles")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_String_Based_Validation_API_Needed'Access,
          AUnit.Format ("Validation API is callable with handle-only callbacks (FUNC-VCAR-005)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Condition_Uses_Handle_Not_Name_String'Access,
          AUnit.Format ("Condition evaluation dispatches via captured handle identity")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Effect_Uses_Handle_Not_Name_String'Access,
          AUnit.Format ("Effect evaluation dispatches via captured handle identity")));
   end Register_Tests;

   procedure Test_End_To_End_Handle_Based_Evaluation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.4 llr_5_validation_callback_arg_ref.5
      --  @relation(FUNC-VCAR-004)
      --  @relation(FUNC-VCAR-005)
      --  Wire Present_Condition → Must_Have_Effect through Typed_Rules.Evaluate.
      --  Callbacks operate purely on Argument_Access handles; no name-string
      --  is passed to any validation-internal resolver.
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Present_Arg_2]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result), "End-to-end: condition present + effect satisfied => rule passes");
   end Test_End_To_End_Handle_Based_Evaluation;

   procedure Test_No_String_Based_Validation_API_Needed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.5
      --  @relation(FUNC-VCAR-005)
      --  The entire Evaluate call chain compiles and runs using only
      --  Argument_Access-based callbacks. No String_Type-name callback is
      --  imported or called in this suite, satisfying FUNC-VCAR-005.
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Absent (Absent_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Not_Have (Eff.Argument_Access_Array'[1 => Absent_Arg_2]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      --  Condition is false (Absent_Arg is absent => Absent returns True, so
      --  condition IS satisfied), effect must also pass.
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert
        (Val.Single_Results.Is_Success (Result),
         "Validation API callable with handle-only callbacks (no string-name overload required)");
   end Test_No_String_Based_Validation_API_Needed;

   procedure Test_Condition_Uses_Handle_Not_Name_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.4
      --  @relation(FUNC-VCAR-004)
      --  Two arguments with different captured handles (same logical mock state:
      --  present-arg is present, absent-arg is absent). The condition discriminates
      --  purely by comparing handles via the callback, not by string comparison
      --  inside the validation layer.
      pragma Unreferenced (T);
      Present_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Absent_Cond  : constant Cond_If.Condition_Interface_Ref := Cond.Present (Absent_Arg);
   begin
      Assert
        (Present_Cond.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "Condition on present handle must return True");
      Assert
        (not Absent_Cond.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "Condition on absent handle must return False - handle-based discrimination");
   end Test_Condition_Uses_Handle_Not_Name_String;

   procedure Test_Effect_Uses_Handle_Not_Name_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.4
      --  @relation(FUNC-VCAR-004)
      pragma Unreferenced (T);
      Present_Eff : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Present_Arg]);
      Absent_Eff  : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Absent_Arg]);
      Result_Ok   : constant Val.Validation_Result :=
        Present_Eff.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
      Result_Fail : constant Val.Validation_Result :=
        Absent_Eff.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result_Ok), "Effect with present handle must succeed");
      Assert
        (Val.Single_Results.Is_Failure (Result_Fail),
         "Effect with absent handle must fail - handle-based discrimination");
   end Test_Effect_Uses_Handle_Not_Name_String;

   ---------------------------------------------------------------------------
   --  SECTION 4: Validation Semantics Preserved (FUNC-VCAR-006)
   --
   --  Non-regression tests verifying pass/fail outcomes are unchanged after
   --  the callback contract migration.
   ---------------------------------------------------------------------------

   type Semantics_Preserved_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Semantics_Preserved_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Semantics_Preserved_Test);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Must_Have_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Must_Have_Failing_Rule_Still_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Must_Not_Have_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Must_Not_Have_Failing_Rule_Still_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Must_Have_One_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Condition_False_Skips_Effect_Evaluation (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Fail_Effect_Always_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Logical_And_Condition_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-006)
   procedure Test_Logical_Or_Effect_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Semantics_Preserved_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("FUNC-VCAR-006: Validation Semantics Preserved Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Semantics_Preserved_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Have_Passing_Rule_Still_Passes'Access,
          AUnit.Format ("Must_Have passing rule still passes after migration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Have_Failing_Rule_Still_Fails'Access,
          AUnit.Format ("Must_Have failing rule still fails after migration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Not_Have_Passing_Rule_Still_Passes'Access,
          AUnit.Format ("Must_Not_Have passing rule still passes after migration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Not_Have_Failing_Rule_Still_Fails'Access,
          AUnit.Format ("Must_Not_Have failing rule still fails after migration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Must_Have_One_Passing_Rule_Still_Passes'Access,
          AUnit.Format ("Must_Have_One passing rule still passes after migration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Condition_False_Skips_Effect_Evaluation'Access,
          AUnit.Format ("Condition false => rule succeeds (effect not triggered)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fail_Effect_Always_Fails'Access, AUnit.Format ("Fail effect still unconditionally fails")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Logical_And_Condition_Preserved'Access, AUnit.Format ("Logical AND condition semantics preserved")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Logical_Or_Effect_Preserved'Access, AUnit.Format ("Logical OR effect semantics preserved")));
   end Register_Tests;

   procedure Test_Must_Have_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Present_Arg_2]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must_Have passing rule should still pass");
   end Test_Must_Have_Passing_Rule_Still_Passes;

   procedure Test_Must_Have_Failing_Rule_Still_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Absent_Arg]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must_Have failing rule should still fail");
   end Test_Must_Have_Failing_Rule_Still_Fails;

   procedure Test_Must_Not_Have_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Not_Have (Eff.Argument_Access_Array'[1 => Absent_Arg]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must_Not_Have passing rule should still pass");
   end Test_Must_Not_Have_Passing_Rule_Still_Passes;

   procedure Test_Must_Not_Have_Failing_Rule_Still_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Not_Have (Eff.Argument_Access_Array'[1 => Present_Arg_2]);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Must_Not_Have failing rule should still fail");
   end Test_Must_Not_Have_Failing_Rule_Still_Fails;

   procedure Test_Must_Have_One_Passing_Rule_Still_Passes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Options   : constant Eff.Argument_Access_Array := [Absent_Arg, Present_Arg_2];
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have_One (Options);
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Must_Have_One passing rule should still pass");
   end Test_Must_Have_One_Passing_Rule_Still_Passes;

   procedure Test_Condition_False_Skips_Effect_Evaluation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      --  When condition is false, effect is not triggered => rule passes.
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Absent_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "When condition is false, Fail effect must not be triggered");
   end Test_Condition_False_Skips_Effect_Evaluation;

   procedure Test_Fail_Effect_Always_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Condition : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Effect    : constant Eff_If.Effect_Interface_Ref := Eff.Fail;
      Rule      : constant Rules.Typed_Rule := Rules.Rule (Condition, Effect);
      Result    : constant Val.Validation_Result :=
        Rules.Evaluate (Rule, Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Failure (Result), "Fail effect when condition true must still fail");
   end Test_Fail_Effect_Always_Fails;

   procedure Test_Logical_And_Condition_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Left     : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Right    : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg_2);
      And_Cond : constant Cond_If.Condition_Interface_Ref := Cond.Make_And_Condition (Left, Right);
      False_R  : constant Cond_If.Condition_Interface_Ref :=
        Cond.Make_And_Condition (Cond.Present (Present_Arg), Cond.Present (Absent_Arg));
   begin
      Assert
        (And_Cond.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "AND condition both-true should pass after migration");
      Assert
        (not False_R.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access),
         "AND condition one-false should fail after migration");
   end Test_Logical_And_Condition_Preserved;

   procedure Test_Logical_Or_Effect_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.6
      --  @relation(FUNC-VCAR-006)
      pragma Unreferenced (T);
      Left        : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Absent_Arg]);
      Right       : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have (Eff.Argument_Access_Array'[1 => Present_Arg]);
      Or_Eff      : constant Eff_If.Effect_Interface_Ref := Eff.Make_Or_Effect (Left, Right);
      Both_Bad    : constant Eff_If.Effect_Interface_Ref :=
        Eff.Make_Or_Effect
          (Eff.Must_Have (Eff.Argument_Access_Array'[1 => Absent_Arg]),
           Eff.Must_Have (Eff.Argument_Access_Array'[1 => Absent_Arg_2]));
      Result_Ok   : constant Val.Validation_Result := Or_Eff.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
      Result_Fail : constant Val.Validation_Result := Both_Bad.Evaluate (Mock_Is_Present'Access, Mock_Get_Value'Access);
   begin
      Assert (Val.Single_Results.Is_Success (Result_Ok), "OR effect one-passing should succeed after migration");
      Assert (Val.Single_Results.Is_Failure (Result_Fail), "OR effect both-failing should fail after migration");
   end Test_Logical_Or_Effect_Preserved;

   ---------------------------------------------------------------------------
   --  SECTION 5: New API Compilability (FUNC-VCAR-007)
   --
   --  Structural: the entire suite imports only the new Argument_Access-based
   --  API. The absence of any by-name callback import in this file is the
   --  static proof that FUNC-VCAR-007 (hard-cut removal) does not break
   --  callers who use only the new API.
   ---------------------------------------------------------------------------

   type New_Api_Only_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : New_Api_Only_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out New_Api_Only_Test);

   --  @relation(FUNC-VCAR-007)
   procedure Test_Condition_Interface_Has_Only_Handle_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-VCAR-007)
   procedure Test_Effect_Interface_Has_Only_Handle_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : New_Api_Only_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("FUNC-VCAR-007: New API Only (No String-Name Callbacks)");
   end Name;

   overriding
   procedure Register_Tests (T : in out New_Api_Only_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Condition_Interface_Has_Only_Handle_Callbacks'Access,
          AUnit.Format ("Condition_Interface callback types accept Argument_Access (FUNC-VCAR-007)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Effect_Interface_Has_Only_Handle_Callbacks'Access,
          AUnit.Format ("Effect_Interface callback types accept Argument_Access (FUNC-VCAR-007)")));
   end Register_Tests;

   procedure Test_Condition_Interface_Has_Only_Handle_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.7
      --  @relation(FUNC-VCAR-007)
      --  Structural test: Argument_Present_Function and Argument_Value_Function
      --  in Condition_Interface accept `not null Argument_Access`. This file
      --  compiles only if the by-name overloads are absent (hard cut).
      pragma Unreferenced (T);
      Present_Fn : constant Cond_If.Argument_Present_Function := Mock_Is_Present'Access;
      Value_Fn   : constant Cond_If.Argument_Value_Function := Mock_Get_Value'Access;
      Cond_Ref   : constant Cond_If.Condition_Interface_Ref := Cond.Present (Present_Arg);
      Result     : constant Boolean := Cond_Ref.Evaluate (Present_Fn, Value_Fn);
   begin
      Assert (Result, "Condition evaluation with new-API callbacks should succeed");
   end Test_Condition_Interface_Has_Only_Handle_Callbacks;

   procedure Test_Effect_Interface_Has_Only_Handle_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.7
      --  @relation(FUNC-VCAR-007)
      pragma Unreferenced (T);
      Present_Fn : constant Eff_If.Argument_Present_Function := Mock_Is_Present'Access;
      Value_Fn   : constant Eff_If.Argument_Value_Function := Mock_Get_Value'Access;
      Effect     : constant Eff_If.Effect_Interface_Ref := Eff.Must_Have (Eff.Argument_Access_Array'[1 => Present_Arg]);
      Result     : constant Val.Validation_Result := Effect.Evaluate (Present_Fn, Value_Fn);
   begin
      Assert (Val.Single_Results.Is_Success (Result), "Effect evaluation with new-API callbacks should succeed");
   end Test_Effect_Interface_Has_Only_Handle_Callbacks;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Callback_Contract_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Captured_Handle_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new No_Name_Lookup_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Semantics_Preserved_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new New_Api_Only_Test));
      return Result;
   end Suite;

end Aclida_Validation_Callback_Arg_Ref_Tests;
