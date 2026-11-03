-------------------------------------------------------------------------------
--  Aclida_Env_Tests - AUnit Test Suite Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-ENV-001)
--    @relation(FUNC-ENV-002)
--    @relation(FUNC-ENV-005)
--    @relation(FUNC-ENV-008)
--    @relation(FUNC-ENV-013)
--    @relation(FUNC-CE-001)

with Ada.Assertions;
with AUnit.Assertions;
with AUnit.Test_Caller;
with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Strings;

with Aclida_Value_Support;

package body Aclida_Env_Tests is

   use AUnit.Assertions;

   ---------------------------------------------------------------------------
   --  Demo Types for Generic Package Instantiations
   ---------------------------------------------------------------------------

   type Demo_Int is range 0 .. 1_000;
   type Demo_Float is digits 6 range 0.0 .. 1_000.0;
   type Demo_Fixed is delta 0.01 range 0.00 .. 100.00;
   for Demo_Fixed'Small use 0.01;
   type Demo_Mod is mod 256;
   type Demo_Color is (Red, Green, Blue);

   ---------------------------------------------------------------------------
   --  Generic Package Instantiations
   ---------------------------------------------------------------------------

   package Int_Envs is new Aclida.CLI.Types.Constrained.Integers (T => Demo_Int);
   package Float_Envs is new Aclida.CLI.Types.Constrained.Floats (T => Demo_Float);
   package Fixed_Envs is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Demo_Fixed);
   package Mod_Envs is new Aclida.CLI.Types.Constrained.Modular (T => Demo_Mod);
   package Color_Envs is new Aclida.CLI.Types.Constrained.Enumerations (T => Demo_Color);
   package Str_Envs is new Aclida.CLI.Types.Constrained.Strings;

   package Args renames Aclida.CLI.Arguments;
   package CLI_Arity renames Aclida.CLI.Arity;
   package Root_Cmd renames Aclida.CLI.Commands.Root_Command;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;
   package Bool_Enums renames Aclida.CLI.Types.Constrained.Booleans.Bool_Enums;

   --  Validator used by the alias conversion-pipeline test: accepts only Red.
   function Accept_Red_Only (Value : Demo_Color) return Aclida.CLI.Types.Validation_Result;

   function Accept_Red_Only (Value : Demo_Color) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = Red then
         return Aclida.CLI.Types.Validation_Success;
      end if;

      return Aclida.CLI.Types.Validation_Failure (To_String_Type ("only Red is accepted"));
   end Accept_Red_Only;

   use type Args.Argument_Access;

   ---------------------------------------------------------------------------
   --  Helper: zero-padded env var name "VAR_NNN"
   ---------------------------------------------------------------------------

   function Env_Var_Name (Index : Positive) return String_Type is
      S   : constant String := Integer'Image (Index);
      Num : constant String := S (S'First + 1 .. S'Last);
      Pad : constant String := (if Index < 10 then "00" elsif Index < 100 then "0" else "");
   begin
      return To_String_Type (String'("VAR_") & Pad & Num);
   end Env_Var_Name;

   ---------------------------------------------------------------------------
   --  FUNC-ENV-001: Factory handle round-trip per constrained family
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-001)
   procedure Test_Integer_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Int_Envs.Create_Environment_Variable (Name => To_String_Type ("INT_VAR"));
   begin
      Assert (Handle /= null, "Integer Create_Environment_Variable must return a non-null handle");
   end Test_Integer_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Float_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Float_Envs.Create_Environment_Variable (Name => To_String_Type ("FLOAT_VAR"));
   begin
      Assert (Handle /= null, "Float Create_Environment_Variable must return a non-null handle");
   end Test_Float_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Fixed_Point_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Fixed_Envs.Create_Environment_Variable (Name => To_String_Type ("FIXED_VAR"));
   begin
      Assert (Handle /= null, "Fixed_Point Create_Environment_Variable must return a non-null handle");
   end Test_Fixed_Point_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Modular_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Mod_Envs.Create_Environment_Variable (Name => To_String_Type ("MOD_VAR"));
   begin
      Assert (Handle /= null, "Modular Create_Environment_Variable must return a non-null handle");
   end Test_Modular_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Enumeration_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Color_Envs.Create_Environment_Variable (Name => To_String_Type ("COLOR_VAR"));
   begin
      Assert (Handle /= null, "Enumeration Create_Environment_Variable must return a non-null handle");
   end Test_Enumeration_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_String_Env_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable (Name => To_String_Type ("STR_VAR"));
   begin
      Assert (Handle /= null, "String Create_Environment_Variable must return a non-null handle");
   end Test_String_Env_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Boolean_Value_Mode_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access := Bools.Create_Environment_Variable (Name => To_String_Type ("BOOL_VAR"));
   begin
      Assert (Handle /= null, "Boolean value-mode Create_Environment_Variable must return a non-null handle");
   end Test_Boolean_Value_Mode_Factory_Returns_Handle;

   --  @relation(FUNC-ENV-001)
   procedure Test_Boolean_Presence_Mode_Factory_Returns_Handle (T : in out Env_Test) is
      --@covers none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source
      --  clauses of llr_17_env.1 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Bools.Create_Presence_Environment_Variable (Name => To_String_Type ("FORCE_COLOR"), Presence_Means => True);
   begin
      Assert (Handle /= null, "Boolean presence-mode factory must return a non-null handle");
   end Test_Boolean_Presence_Mode_Factory_Returns_Handle;

   ---------------------------------------------------------------------------
   --  FUNC-ENV-002: Class membership, Get_Env_Name, Is_Env_Explicit
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-002)
   procedure Test_Integer_Env_Var_Class_Membership (T : in out Env_Test) is
      --@covers none: class membership establishes only one part of the dedicated-type clause; the CLI-name absence,
      --  Set_Env_Name/Env_Is_Explicit and distinct registration path of llr_17_env.2 are not asserted
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Int_Envs.Create_Environment_Variable (Name => To_String_Type ("CLASS_TEST_VAR"));
   begin
      Assert
        (Handle /= null and then Handle.all in Args.Environment_Variable'Class,
         "Integer env var handle must be in Environment_Variable'Class");
   end Test_Integer_Env_Var_Class_Membership;

   --  @relation(FUNC-ENV-002)
   procedure Test_String_Env_Var_Get_Env_Name (T : in out Env_Test) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Registered_Name : constant String_Type := To_String_Type ("MY_STRING_VAR");
      Handle          : constant Args.Argument_Access := Str_Envs.Create_Environment_Variable (Name => Registered_Name);
   begin
      Assert (Handle /= null, "Factory must return non-null handle");
      Assert
        (To_Latin_1 (Args.Get_Env_Name (Handle)) = "MY_STRING_VAR",
         "Get_Env_Name must return the name passed to Create_Environment_Variable");
   end Test_String_Env_Var_Get_Env_Name;

   --  @relation(FUNC-ENV-002)
   procedure Test_Env_Var_Factory_Sets_Env_Explicit (T : in out Env_Test) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Int_Envs.Create_Environment_Variable (Name => To_String_Type ("EXPLICIT_VAR"));
   begin
      Assert (Handle /= null, "Factory must return non-null handle");
      Assert
        (Args.Is_Env_Explicit (Handle),
         "Create_Environment_Variable must set Env_Is_Explicit = True on the returned handle");
   end Test_Env_Var_Factory_Sets_Env_Explicit;

   ---------------------------------------------------------------------------
   --  FUNC-ENV-005: Arity-driven registration and precondition
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-005)
   procedure Test_Required_Single_Arity_Registration (T : in out Env_Test) is
      --@covers none: factory arity storage only; Validate presence enforcement and the forbidden declared default of
      --  llr_17_env.7 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Int_Envs.Create_Environment_Variable
          (Name => To_String_Type ("REQUIRED_VAR"), Arity_In => Args.Required_Single_Arity);
   begin
      Assert (Handle /= null, "Required_Single_Arity registration must succeed and return non-null");
      Assert
        (CLI_Arity.Minimum_Required (Args.Get_Arity (Handle)) = 1,
         "Required_Single_Arity must yield minimum value count of 1");
   end Test_Required_Single_Arity_Registration;

   --  @relation(FUNC-ENV-005)
   procedure Test_Optional_Single_Arity_Registration (T : in out Env_Test) is
      --@covers none: factory arity storage only; Validate presence enforcement and the forbidden declared default of
      --  llr_17_env.7 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable
          (Name => To_String_Type ("OPTIONAL_VAR"), Arity_In => Args.Optional_Single_Arity);
   begin
      Assert (Handle /= null, "Optional_Single_Arity registration must succeed and return non-null");
      Assert
        (CLI_Arity.Minimum_Required (Args.Get_Arity (Handle)) = 0,
         "Optional_Single_Arity must yield minimum value count of 0");
   end Test_Optional_Single_Arity_Registration;

   --  @relation(FUNC-ENV-005)
   procedure Test_One_Or_More_Arity_Registration (T : in out Env_Test) is
      --@covers none: factory arity storage only; Validate presence enforcement and the forbidden declared default of
      --  llr_17_env.7 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable
          (Name => To_String_Type ("ONE_OR_MORE_VAR"), Arity_In => (Kind => CLI_Arity.One_Or_More));
   begin
      Assert (Handle /= null, "One_Or_More arity registration must succeed and return non-null");
      Assert
        (CLI_Arity.Minimum_Required (Args.Get_Arity (Handle)) >= 1, "One_Or_More arity must require at least 1 value");
   end Test_One_Or_More_Arity_Registration;

   --  @relation(FUNC-ENV-005)
   procedure Test_Zero_Or_More_Arity_Registration (T : in out Env_Test) is
      --@covers none: factory arity storage only; Validate presence enforcement and the forbidden declared default of
      --  llr_17_env.7 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable
          (Name => To_String_Type ("ZERO_OR_MORE_VAR"), Arity_In => (Kind => CLI_Arity.Zero_Or_More));
   begin
      Assert (Handle /= null, "Zero_Or_More arity registration must succeed and return non-null");
      Assert
        (CLI_Arity.Minimum_Required (Args.Get_Arity (Handle)) = 0, "Zero_Or_More arity must require 0 minimum values");
   end Test_Zero_Or_More_Arity_Registration;

   --  @relation(FUNC-ENV-005)
   procedure Test_In_Range_Arity_Registration (T : in out Env_Test) is
      --@covers none: factory arity storage only; Validate presence enforcement and the forbidden declared default of
      --  llr_17_env.7 are not exercised
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable
          (Name => To_String_Type ("RANGE_VAR"), Arity_In => CLI_Arity.In_Range (1, 3));
   begin
      Assert (Handle /= null, "In_Range (1, 3) arity registration must succeed and return non-null");
      Assert
        (CLI_Arity.Minimum_Required (Args.Get_Arity (Handle)) = 1,
         "In_Range (1, 3) arity must require minimum of 1 value");
   end Test_In_Range_Arity_Registration;

   --  @relation(FUNC-ENV-005)
   procedure Test_Mandatory_With_Default_Violates_Precondition (T : in out Env_Test) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      --  Pre on the Integer Create_Environment_Variable overload that accepts Default:
      --    Pre => Aclida.CLI.Arity.Minimum_Required (Arity_In) = 0
      --  Required_Single_Arity has Minimum_Required = 1, so the Pre is violated.
      Assertion_Raised : Boolean := False;
   begin
      begin
         declare
            Dummy : constant Args.Argument_Access :=
              Int_Envs.Create_Environment_Variable
                (Name     => To_String_Type ("BAD_MANDATORY_WITH_DEFAULT"),
                 Arity_In => Args.Required_Single_Arity,
                 Default  => 42);
            pragma Unreferenced (Dummy);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Assertion_Raised := True;
      end;
      Assert (Assertion_Raised, "Required_Single_Arity + Default must violate the precondition (FUNC-ENV-005)");
   end Test_Mandatory_With_Default_Violates_Precondition;

   ---------------------------------------------------------------------------
   --  FUNC-ENV-013: Root_Command registration, count, and order
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-013)
   procedure Test_Add_Environment_Variable_Accepted (T : in out Env_Test) is
      --@covers none: registration count/order accessors (Get_Env_Entity_Count/Get_Env_Entity) are not governed by a
      --  test-verified LLR; no binding phase runs
      pragma Unreferenced (T);
      Root   : constant Root_Cmd.Root_Command_Access :=
        Root_Cmd.New_Root_Command
          (Name => To_String_Type ("test-app"), Description => To_String_Type ("Test application"));
      Handle : constant Args.Argument_Access :=
        Str_Envs.Create_Environment_Variable (Name => To_String_Type ("MY_ENV_VAR"));
   begin
      Root_Cmd.Add_Environment_Variable (Root, Handle);
      Assert
        (Root_Cmd.Get_Env_Entity_Count (Root) = 1, "After one Add_Environment_Variable the entity count must be 1");
      Assert
        (Root_Cmd.Get_Env_Entity (Root, 1) = Handle,
         "Get_Env_Entity (Root, 1) must return the handle that was registered");
   end Test_Add_Environment_Variable_Accepted;

   --  @relation(FUNC-ENV-013)
   procedure Test_Over_64_Entities_Registered_Without_Raise (T : in out Env_Test) is
      --@covers none: registration count/order accessors (Get_Env_Entity_Count/Get_Env_Entity) are not governed by a
      --  test-verified LLR; no binding phase runs
      pragma Unreferenced (T);
      Batch_Count : constant Positive := 80;
      Root        : constant Root_Cmd.Root_Command_Access :=
        Root_Cmd.New_Root_Command
          (Name => To_String_Type ("batch-app"), Description => To_String_Type ("Batch capacity test application"));
   begin
      for I in 1 .. Batch_Count loop
         declare
            Handle : constant Args.Argument_Access := Str_Envs.Create_Environment_Variable (Name => Env_Var_Name (I));
         begin
            Root_Cmd.Add_Environment_Variable (Root, Handle);
         end;
      end loop;
      Assert
        (Root_Cmd.Get_Env_Entity_Count (Root) = Batch_Count,
         "Registering 80 entities must yield Get_Env_Entity_Count = 80 "
         & String'("(proves the > 64 SPARK Unbounded_Vectors path does not raise)"));
   end Test_Over_64_Entities_Registered_Without_Raise;

   --  @relation(FUNC-ENV-013)
   procedure Test_Entity_Registration_Order_Preserved (T : in out Env_Test) is
      --@covers none: registration count/order accessors (Get_Env_Entity_Count/Get_Env_Entity) are not governed by a
      --  test-verified LLR; no binding phase runs
      pragma Unreferenced (T);
      Sample_Count : constant Positive := 5;
      Root         : constant Root_Cmd.Root_Command_Access :=
        Root_Cmd.New_Root_Command
          (Name => To_String_Type ("order-app"), Description => To_String_Type ("Order preservation test application"));

      type Handle_Array is array (1 .. Sample_Count) of Args.Nullable_Argument_Access;
      Handles : Handle_Array;
   begin
      for I in 1 .. Sample_Count loop
         Handles (I) := Str_Envs.Create_Environment_Variable (Name => Env_Var_Name (I));
         Root_Cmd.Add_Environment_Variable (Root, Handles (I));
      end loop;
      for I in 1 .. Sample_Count loop
         Assert
           (Root_Cmd.Get_Env_Entity (Root, I) = Handles (I),
            "Get_Env_Entity (Root,"
            & I'Image
            & String'(") must return the")
            & I'Image
            & String'("-th registered handle (declaration order preserved)"));
      end loop;
   end Test_Entity_Registration_Order_Preserved;

   ---------------------------------------------------------------------------
   --  FUNC-CE-001: Enumeration alias registration
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Registration_Accepted (T : in out Env_Test) is
      --@covers llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Color_Envs.Create_Environment_Variable (Name => To_String_Type ("COLOR_ENV"));
   begin
      Color_Envs.Add_Alias_For (Handle, Red, To_String_Type ("rouge"));
      Color_Envs.Add_Alias_For (Handle, Green, To_String_Type ("vert"));
      Color_Envs.Add_Alias_For (Handle, Blue, To_String_Type ("bleu"));

      --  Registration is observable only through resolution: every alias
      --  registered for a value must convert back to that same value.
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("rouge"));
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("vert"));
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("bleu"));
      Assert (Color_Envs.Value_Count (Handle) = 3, "the three aliases must each bind a value");
      Assert (Color_Envs.Get_Value_At (Handle, 1) = Red, "'rouge' must resolve to Red");
      Assert (Color_Envs.Get_Value_At (Handle, 2) = Green, "'vert' must resolve to Green");
      Assert (Color_Envs.Get_Value_At (Handle, 3) = Blue, "'bleu' must resolve to Blue");
   end Test_Alias_Registration_Accepted;

   --  @relation(FUNC-CE-001)
   procedure Test_Case_Differing_Alias_Same_Value_Is_No_Op (T : in out Env_Test) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        Color_Envs.Create_Environment_Variable (Name => To_String_Type ("COLOR_ENV2"));
   begin
      Color_Envs.Add_Alias_For (Handle, Red, To_String_Type ("rouge"));
      --  Same alias text, different case, same target value must be a no-op.
      Color_Envs.Add_Alias_For (Handle, Red, To_String_Type ("ROUGE"));
      Color_Envs.Add_Alias_For (Handle, Red, To_String_Type ("Rouge"));

      --  Observable: the duplicate case-variants kept binding to the single
      --  value Red (no rebinding, no conflicting registration).
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("ROUGE"));
      Assert (Color_Envs.Get_Value (Handle) = Red, "'ROUGE' must resolve to Red after the case-differing no-op");
   end Test_Case_Differing_Alias_Same_Value_Is_No_Op;

   --  llr_11_constrained_enumerations.3: alias resolution is part of the
   --  Add_Value_From_String conversion step, so the validator runs on the
   --  resolved typed value, not on the raw alias string.
   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Conversion_Pipeline_Resolves_Typed_Value (T : in out Env_Test) is
      --@covers llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := Color_Envs.Create_Option (Long_Name => To_String_Type ("color"));
   begin
      Color_Envs.Add_Alias_For (Opt, Red, To_String_Type ("rouge"));
      Color_Envs.Add_Validator (Opt, Accept_Red_Only'Access);
      Aclida_Value_Support.Add_Accepted (Opt.all, To_String_Type ("rouge"));
      --  The validator accepts exactly Red; it can only pass if it received the
      --  resolved typed value (a raw alias or a mis-resolved value would fail).
      --  The dispatching Validate now returns a result instead of raising
      --  (W3-RC), so the migration asserts the success explicitly.
      declare
         Result : constant Aclida.CLI.Types.Validation_Result := Args.Validate (Opt);
      begin
         Assert
           (not Aclida.CLI.Types.Validation_Results.Is_Failure (Result),
            "the validator must receive the resolved typed value and accept it");
      end;
      Assert (Color_Envs.Get_Value (Opt) = Red, "the conversion pipeline must carry the resolved typed value");
   end Test_Alias_Conversion_Pipeline_Resolves_Typed_Value;

   --  llr_11_constrained_enumerations.4: alias storage is per-instantiation and
   --  shared across every entity category of that instantiation (positional
   --  argument, option, standalone typed env var, Boolean env var).
   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Shared_Across_Entity_Categories (T : in out Env_Test) is
      --@covers llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.4
      pragma Unreferenced (T);
      Arg      : constant Args.Argument_Access := Color_Envs.Create_Argument (Name => To_String_Type ("color"));
      Opt      : constant Args.Argument_Access := Color_Envs.Create_Option (Long_Name => To_String_Type ("color"));
      Env_Var  : constant Args.Argument_Access :=
        Color_Envs.Create_Environment_Variable (Name => To_String_Type ("COLOR_SHARED"));
      Bool_Var : constant Args.Argument_Access :=
        Bools.Create_Environment_Variable (Name => To_String_Type ("BOOL_SHARED"));
   begin
      --  Registered on one entity of the instantiation, the alias is shared by
      --  every entity category of that instantiation.
      Color_Envs.Add_Alias_For (Arg, Blue, To_String_Type ("bleu"));
      Aclida_Value_Support.Add_Accepted (Arg.all, To_String_Type ("bleu"));
      Assert (Color_Envs.Get_Value (Arg) = Blue, "the positional argument itself resolves the alias");
      Aclida_Value_Support.Add_Accepted (Opt.all, To_String_Type ("bleu"));
      Assert (Color_Envs.Get_Value (Opt) = Blue, "an option resolves the alias registered on the argument");
      Aclida_Value_Support.Add_Accepted (Env_Var.all, To_String_Type ("bleu"));
      Assert (Color_Envs.Get_Value (Env_Var) = Blue, "a standalone env var resolves the shared alias");

      --  Boolean environment variables are enumerations instantiations too.
      Bool_Enums.Add_Alias_For (Bool_Var, True, To_String_Type ("enabled"));
      Aclida_Value_Support.Add_Accepted (Bool_Var.all, To_String_Type ("enabled"));
      Assert (Bool_Enums.Get_Value (Bool_Var) = True, "a Boolean env var resolves its alias");
   end Test_Alias_Shared_Across_Entity_Categories;

   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Conflict_Different_Value_Violates_Pre (T : in out Env_Test) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      --  Per FUNC-CE-001 spec: "An alias that would bind to a DIFFERENT value
      --  than an existing registration violates the precondition."
      --  The body is expected to enforce this with pragma Assert or equivalent.
      Handle           : constant Args.Argument_Access :=
        Color_Envs.Create_Environment_Variable (Name => To_String_Type ("COLOR_ENV3"));
      Assertion_Raised : Boolean := False;
   begin
      Color_Envs.Add_Alias_For (Handle, Red, To_String_Type ("primary"));
      begin
         --  "primary" is already bound to Red; binding it to Green must violate the precondition.
         Color_Envs.Add_Alias_For (Handle, Green, To_String_Type ("primary"));
      exception
         when Ada.Assertions.Assertion_Error =>
            Assertion_Raised := True;
      end;
      Assert
        (Assertion_Raised,
         "Binding an existing alias to a different enum value must raise Assertion_Error (FUNC-CE-001)");
   end Test_Alias_Conflict_Different_Value_Violates_Pre;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Env_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  FUNC-ENV-001: factory round-trip per family
      S.Add_Test
        (Caller.Create ("Test_Integer_Env_Factory_Returns_Handle", Test_Integer_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create ("Test_Float_Env_Factory_Returns_Handle", Test_Float_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Fixed_Point_Env_Factory_Returns_Handle", Test_Fixed_Point_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create ("Test_Modular_Env_Factory_Returns_Handle", Test_Modular_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Enumeration_Env_Factory_Returns_Handle", Test_Enumeration_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create ("Test_String_Env_Factory_Returns_Handle", Test_String_Env_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Boolean_Value_Mode_Factory_Returns_Handle", Test_Boolean_Value_Mode_Factory_Returns_Handle'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Boolean_Presence_Mode_Factory_Returns_Handle",
            Test_Boolean_Presence_Mode_Factory_Returns_Handle'Access));

      --  FUNC-ENV-002: class membership, name, explicit flag
      S.Add_Test
        (Caller.Create ("Test_Integer_Env_Var_Class_Membership", Test_Integer_Env_Var_Class_Membership'Access));
      S.Add_Test (Caller.Create ("Test_String_Env_Var_Get_Env_Name", Test_String_Env_Var_Get_Env_Name'Access));
      S.Add_Test
        (Caller.Create ("Test_Env_Var_Factory_Sets_Env_Explicit", Test_Env_Var_Factory_Sets_Env_Explicit'Access));

      --  FUNC-ENV-005: arity variants and precondition
      S.Add_Test
        (Caller.Create ("Test_Required_Single_Arity_Registration", Test_Required_Single_Arity_Registration'Access));
      S.Add_Test
        (Caller.Create ("Test_Optional_Single_Arity_Registration", Test_Optional_Single_Arity_Registration'Access));
      S.Add_Test (Caller.Create ("Test_One_Or_More_Arity_Registration", Test_One_Or_More_Arity_Registration'Access));
      S.Add_Test (Caller.Create ("Test_Zero_Or_More_Arity_Registration", Test_Zero_Or_More_Arity_Registration'Access));
      S.Add_Test (Caller.Create ("Test_In_Range_Arity_Registration", Test_In_Range_Arity_Registration'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Mandatory_With_Default_Violates_Precondition",
            Test_Mandatory_With_Default_Violates_Precondition'Access));

      --  FUNC-ENV-013: root command registration, count, order
      S.Add_Test
        (Caller.Create ("Test_Add_Environment_Variable_Accepted", Test_Add_Environment_Variable_Accepted'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Over_64_Entities_Registered_Without_Raise", Test_Over_64_Entities_Registered_Without_Raise'Access));
      S.Add_Test
        (Caller.Create ("Test_Entity_Registration_Order_Preserved", Test_Entity_Registration_Order_Preserved'Access));

      --  FUNC-CE-001: alias registration
      S.Add_Test (Caller.Create ("Test_Alias_Registration_Accepted", Test_Alias_Registration_Accepted'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Case_Differing_Alias_Same_Value_Is_No_Op", Test_Case_Differing_Alias_Same_Value_Is_No_Op'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Alias_Conversion_Pipeline_Resolves_Typed_Value",
            Test_Alias_Conversion_Pipeline_Resolves_Typed_Value'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Alias_Shared_Across_Entity_Categories", Test_Alias_Shared_Across_Entity_Categories'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Alias_Conflict_Different_Value_Violates_Pre",
            Test_Alias_Conflict_Different_Value_Violates_Pre'Access));

      return S;
   end Suite;

end Aclida_Env_Tests;
