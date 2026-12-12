-------------------------------------------------------------------------------
--  Aclida_Typed_Env_Vars_Tests - Unit Tests for Typed Environment Variables (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-ENV-001) @relation(FUNC-ENV-002) @relation(FUNC-ENV-003)
--    @relation(FUNC-ENV-004) @relation(FUNC-ENV-005) @relation(FUNC-ENV-006)
--    @relation(FUNC-ENV-007) @relation(FUNC-ENV-009) @relation(FUNC-ENV-010)
--    @relation(FUNC-ENV-011) @relation(FUNC-ENV-012) @relation(FUNC-ENV-013)

with Aclida.UTF_8;
with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Errors;
with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Validation.Typed_Relationships;

with Aclida_Value_Support;

package body Aclida_Typed_Env_Vars_Tests is

   package Args renames Aclida.CLI.Arguments;
   package RC renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;
   package Errs renames Aclida.CLI.Errors;
   package VS renames Aclida.CLI.Value_Source;
   package Booleans renames Aclida.CLI.Types.Constrained.Booleans;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Str_Args renames Aclida_Occurrence_Test_Support.String_Args;

   function "+" (S : String) return String_Type renames To_String_Type;

   use type VS.Value_Source;
   use type Args.Argument_Access;
   use type RC.Exit_Code;

   ---------------------------------------------------------------------------
   --  Generic instantiations (package-body level)
   ---------------------------------------------------------------------------

   type Test_Port is range 1 .. 65_535;
   package Port_Ints is new Aclida.CLI.Types.Constrained.Integers (T => Test_Port);

   type Test_Level is (Trace, Debug, Info, Warn, Err, Fatal);
   package Level_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);

   type Test_Float is digits 6 range -1.0e10 .. 1.0e10;
   package Float_Env is new Aclida.CLI.Types.Constrained.Floats (T => Test_Float);

   type Test_Fixed is delta 0.01 range 0.0 .. 1_000.0;
   for Test_Fixed'Small use 0.01;
   package Fixed_Env is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Test_Fixed);

   type Test_Byte is mod 256;
   package Mod_Env is new Aclida.CLI.Types.Constrained.Modular (T => Test_Byte);

   package Bool_Enums renames Aclida.CLI.Types.Constrained.Booleans.Bool_Enums;

   ---------------------------------------------------------------------------
   --  Test Case 1: Type_Hierarchy_Test (FUNC-ENV-001, FUNC-ENV-002)
   ---------------------------------------------------------------------------

   type Type_Hierarchy_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Type_Hierarchy_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Type_Hierarchy_Test);

   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Int_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Enum_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Float_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Fixed_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Modular_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Bool_Value_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-001) @relation(FUNC-ENV-002)
   procedure Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002)
   procedure Test_Env_Var_Is_Also_Abstract_Argument_Class (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Type_Hierarchy_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Type Hierarchy Tests (FUNC-ENV-001, FUNC-ENV-002)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Type_Hierarchy_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Int_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Integer env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Enum_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Enumeration env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Float_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Float env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fixed_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Fixed-point env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Modular_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Modular env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Value_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Boolean value-mode env var is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class'Access,
          AUnit.Format ("Boolean presence-mode env var is in Environment_Variable'Class")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Var_Is_Also_Abstract_Argument_Class'Access,
          AUnit.Format ("Env var entity is compatible with Argument_Access"))); --  @relation(FUNC-ENV-002)
   end Register_Tests;

   procedure Test_Int_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "SERVER_PORT");
   begin
      Assert (Entity /= null, "Integer factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Integer_Environment_Variable must be in Environment_Variable'Class");
   end Test_Int_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Enum_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Level_Enums.Create_Environment_Variable (Name => "LOG_LEVEL");
   begin
      Assert (Entity /= null, "Enumeration factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Enumeration_Environment_Variable must be in Environment_Variable'Class");
   end Test_Enum_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Float_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Float_Env.Create_Environment_Variable (Name => "SCALE_FACTOR");
   begin
      Assert (Entity /= null, "Float factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Float_Environment_Variable must be in Environment_Variable'Class");
   end Test_Float_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Fixed_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Fixed_Env.Create_Environment_Variable (Name => "TAX_RATE");
   begin
      Assert (Entity /= null, "Fixed-point factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Fixed_Point_Environment_Variable must be in Environment_Variable'Class");
   end Test_Fixed_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Modular_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Mod_Env.Create_Environment_Variable (Name => "BUFFER_SIZE");
   begin
      Assert (Entity /= null, "Modular factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Modular_Environment_Variable must be in Environment_Variable'Class");
   end Test_Modular_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Bool_Value_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => "DEBUG_MODE");
   begin
      Assert (Entity /= null, "Boolean value-mode factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Boolean value-mode entity must be in Environment_Variable'Class");
   end Test_Bool_Value_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => "FORCE_COLOR", Presence_Means => True);
   begin
      Assert (Entity /= null, "Boolean presence-mode factory must return non-null handle");
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Boolean presence-mode entity must be in Environment_Variable'Class");
   end Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class;

   procedure Test_Env_Var_Is_Also_Abstract_Argument_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "MY_PORT");
   begin
      Assert (Entity /= null, "Factory must return non-null Argument_Access");
      Assert
        (Entity.all in Args.Abstract_Argument'Class, "Environment_Variable must also be in Abstract_Argument'Class");
   end Test_Env_Var_Is_Also_Abstract_Argument_Class;

   ---------------------------------------------------------------------------
   --  Test Case 2: Factory_Metadata_Test (FUNC-ENV-002)
   ---------------------------------------------------------------------------

   type Factory_Metadata_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Factory_Metadata_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Factory_Metadata_Test);

   --  @relation(FUNC-ENV-002)
   procedure Test_Factory_Stores_Name_In_Entity (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002)
   procedure Test_Factory_Stores_Description_In_Entity (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002)
   procedure Test_Factory_Sets_Env_Is_Explicit_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002)
   procedure Test_Factory_Hidden_Default_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002)
   procedure Test_Factory_Hidden_True_When_Requested (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-011)
   procedure Test_Factory_Sensitive_Default_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-011)
   procedure Test_Factory_Sensitive_True_When_Requested (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-012)
   procedure Test_Factory_Group_ID_Stored (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Factory_Metadata_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Factory Metadata Tests (FUNC-ENV-002)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Factory_Metadata_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Stores_Name_In_Entity'Access,
          AUnit.Format ("Factory: Name parameter stored and retrievable"))); --  @relation(FUNC-ENV-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Stores_Description_In_Entity'Access,
          AUnit.Format ("Factory: Description parameter stored and retrievable"))); --  @relation(FUNC-ENV-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Sets_Env_Is_Explicit_True'Access,
          AUnit.Format ("Factory: Env_Is_Explicit is True on created entity"))); --  @relation(FUNC-ENV-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Hidden_Default_Is_False'Access,
          AUnit.Format ("Factory: Hidden defaults to False"))); --  @relation(FUNC-ENV-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Hidden_True_When_Requested'Access,
          AUnit.Format ("Factory: Hidden => True is stored"))); --  @relation(FUNC-ENV-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Sensitive_Default_Is_False'Access,
          AUnit.Format ("Factory: Sensitive defaults to False"))); --  @relation(FUNC-ENV-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Sensitive_True_When_Requested'Access,
          AUnit.Format ("Factory: Sensitive => True is stored"))); --  @relation(FUNC-ENV-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factory_Group_ID_Stored'Access,
          AUnit.Format ("Factory: Group_ID is stored"))); --  @relation(FUNC-ENV-012)
   end Register_Tests;

   procedure Test_Factory_Stores_Name_In_Entity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "SERVER_PORT");
   begin
      Assert
        (To_Latin_1 (Args.Get_Name (Entity)) = "SERVER_PORT",
         "Entity name must equal the Name param passed to factory");
   end Test_Factory_Stores_Name_In_Entity;

   procedure Test_Factory_Stores_Description_In_Entity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: factory description storage is not governed by a test-verified LLR (llr_17_env.24 covers help
      --  rendering only)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "PORT", Description => "TCP port number");
   begin
      Assert
        (To_Latin_1 (Args.Get_Description (Entity)) = "TCP port number",
         "Entity description must equal the Description param passed to factory");
   end Test_Factory_Stores_Description_In_Entity;

   procedure Test_Factory_Sets_Env_Is_Explicit_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "EXPLICIT_PORT");
   begin
      Assert (Args.Is_Env_Explicit (Entity), "Factory must set Env_Is_Explicit => True on created entity");
   end Test_Factory_Sets_Env_Is_Explicit_True;

   procedure Test_Factory_Hidden_Default_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help
      --  omission only)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "HIDDEN_TEST");
   begin
      Assert (not Args.Is_Hidden (Entity), "Hidden must default to False when not specified in factory call");
   end Test_Factory_Hidden_Default_Is_False;

   procedure Test_Factory_Hidden_True_When_Requested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help
      --  omission only)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "SECRET_PORT", Hidden => True);
   begin
      Assert (Args.Is_Hidden (Entity), "Hidden must be True when Hidden => True is passed to factory");
   end Test_Factory_Hidden_True_When_Requested;

   procedure Test_Factory_Sensitive_Default_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sensitive-flag storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "NORMAL_PORT");
   begin
      Assert (not Args.Is_Sensitive (Entity), "Sensitive must default to False when not specified in factory call");
   end Test_Factory_Sensitive_Default_Is_False;

   procedure Test_Factory_Sensitive_True_When_Requested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sensitive-flag storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "SECRET_KEY_PORT", Sensitive => True);
   begin
      Assert (Args.Is_Sensitive (Entity), "Sensitive must be True when Sensitive => True is passed to factory");
   end Test_Factory_Sensitive_True_When_Requested;

   procedure Test_Factory_Group_ID_Stored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "PORT_IN_GROUP", Group_ID => "connection-group");
   begin
      Assert
        (To_Latin_1 (Args.Get_Group_ID (Entity)) = "connection-group",
         "Group_ID must equal the Group_ID param passed to factory");
   end Test_Factory_Group_ID_Stored;

   ---------------------------------------------------------------------------
   --  Test Case 3: Value_Binding_Test (FUNC-ENV-003, FUNC-ENV-004, FUNC-ENV-006)
   ---------------------------------------------------------------------------

   type Value_Binding_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_Binding_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Value_Binding_Test);

   --  @relation(FUNC-ENV-003)
   procedure Test_Entity_Not_Set_Before_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-003)
   procedure Test_Add_Value_From_String_Makes_Is_Set_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-003) @relation(FUNC-ENV-006)
   procedure Test_Typed_Value_Available_After_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-004)
   procedure Test_Default_Value_Available_Without_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-006)
   procedure Test_Value_Source_Initially_Unset (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-006)
   procedure Test_Value_Source_Reflects_Set_Source (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Value_Binding_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Value Binding Tests (FUNC-ENV-003, FUNC-ENV-004, FUNC-ENV-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Value_Binding_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Entity_Not_Set_Before_Binding'Access,
          AUnit.Format ("Value: Is_Set returns False before any binding"))); --  @relation(FUNC-ENV-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Value_From_String_Makes_Is_Set_True'Access,
          AUnit.Format ("Value: Add_Value_From_String causes Is_Set = True"))); --  @relation(FUNC-ENV-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Typed_Value_Available_After_Binding'Access,
          AUnit.Format ("Value: typed integer value matches bound string"))); --  @relation(FUNC-ENV-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Value_Available_Without_Binding'Access,
          AUnit.Format ("Value: Has_Value returns True when default is configured"))); --  @relation(FUNC-ENV-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Source_Initially_Unset'Access,
          AUnit.Format ("Value: Get_Value_Source returns Unset before binding"))); --  @relation(FUNC-ENV-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Source_Reflects_Set_Source'Access,
          AUnit.Format ("Value: Get_Value_Source reflects Set_Value_Source call"))); --  @relation(FUNC-ENV-006)
   end Register_Tests;

   procedure Test_Entity_Not_Set_Before_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: initial state of a fresh entity; the parser binding phase (llr_17_env.26) is not run
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "UNBOUND_PORT");
   begin
      Assert (not Args.Is_Set (Entity), "Is_Set must be False on a freshly created entity before any binding");
   end Test_Entity_Not_Set_Before_Binding;

   procedure Test_Add_Value_From_String_Makes_Is_Set_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: direct Add_Value_From_String on the entity; the parser binding phase (llr_17_env.26) is not run
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "BOUND_PORT");
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"8080");
      Assert (Args.Is_Set (Entity), "Is_Set must be True after Add_Value_From_String with a valid integer string");
   end Test_Add_Value_From_String_Makes_Is_Set_True;

   procedure Test_Typed_Value_Available_After_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: direct Add_Value_From_String on the entity; the parser binding phase (llr_17_env.26) is not run
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "TYPED_PORT");
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"9090");
      Assert (Port_Ints.Has_Value (Entity), "Has_Value must be True after Add_Value_From_String");
      Assert (Port_Ints.Get_Value (Entity) = 9_090, "Get_Value must return 9090 after binding string '9090'");
   end Test_Typed_Value_Available_After_Binding;

   procedure Test_Default_Value_Available_Without_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.8
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => "DEFAULTED_PORT", Arity_In => Args.Optional_Single_Arity, Default => 8_080);
   begin
      Assert
        (Port_Ints.Has_Value (Entity), "Has_Value must be True when a Default is configured, even without binding");
      Assert (Port_Ints.Get_Value (Entity) = 8_080, "Get_Value must return the configured default 8080 when unbound");
   end Test_Default_Value_Available_Without_Binding;

   procedure Test_Value_Source_Initially_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: initial value source of a fresh entity; the parser binding phase (llr_17_env.26) is not run
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "SOURCE_PORT");
   begin
      Assert
        (Args.Get_Value_Source (Entity) = VS.Unset, "Get_Value_Source must return Unset on a freshly created entity");
   end Test_Value_Source_Initially_Unset;

   procedure Test_Value_Source_Reflects_Set_Source (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set_Value_Source / Get_Value_Source round-trip; the parser binding phase (llr_17_env.26) is not
      --  run
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "ENV_SOURCE_PORT");
   begin
      Args.Set_Value_Source (Entity.all, VS.Environment);
      Assert
        (Args.Get_Value_Source (Entity) = VS.Environment,
         "Get_Value_Source must return Environment after Set_Value_Source (Environment)");
   end Test_Value_Source_Reflects_Set_Source;

   ---------------------------------------------------------------------------
   --  Test Case 4: Arity_Semantics_Test (FUNC-ENV-005)
   ---------------------------------------------------------------------------

   type Arity_Semantics_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Arity_Semantics_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Arity_Semantics_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_Required_Arity_Minimum_Is_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-005)
   procedure Test_Optional_Arity_Minimum_Is_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-005)
   procedure Test_One_Or_More_Arity_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-005)
   procedure Test_Zero_Or_More_Arity_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-005)
   procedure Test_Get_Arity_Returns_Configured_Arity (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Arity_Semantics_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arity Semantics Tests (FUNC-ENV-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Arity_Semantics_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Required_Arity_Minimum_Is_One'Access,
          AUnit.Format ("Arity: Required_Single_Arity has Minimum_Required = 1"))); --  @relation(FUNC-ENV-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Optional_Arity_Minimum_Is_Zero'Access,
          AUnit.Format ("Arity: Optional_Single_Arity has Minimum_Required = 0"))); --  @relation(FUNC-ENV-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_One_Or_More_Arity_Accepted'Access,
          AUnit.Format ("Arity: One_Or_More arity accepted by factory"))); --  @relation(FUNC-ENV-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Zero_Or_More_Arity_Accepted'Access,
          AUnit.Format ("Arity: Zero_Or_More arity accepted by factory"))); --  @relation(FUNC-ENV-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Get_Arity_Returns_Configured_Arity'Access,
          AUnit.Format ("Arity: Get_Arity returns the Arity_In value configured at creation")));
   end Register_Tests;

   procedure Test_Required_Arity_Minimum_Is_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "REQ_PORT", Arity_In => Args.Required_Single_Arity);
   begin
      Assert
        (Aclida.CLI.Arity.Minimum_Required (Args.Get_Arity (Entity)) = 1,
         "Required_Single_Arity must yield Minimum_Required = 1");
   end Test_Required_Arity_Minimum_Is_One;

   procedure Test_Optional_Arity_Minimum_Is_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "OPT_PORT", Arity_In => Args.Optional_Single_Arity);
   begin
      Assert
        (Aclida.CLI.Arity.Minimum_Required (Args.Get_Arity (Entity)) = 0,
         "Optional_Single_Arity must yield Minimum_Required = 0");
   end Test_Optional_Arity_Minimum_Is_Zero;

   procedure Test_One_Or_More_Arity_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => "MULTI_PORT", Arity_In => (Kind => Aclida.CLI.Arity.One_Or_More));
   begin
      Assert (Entity /= null, "Factory must accept One_Or_More arity without raising");
      Assert
        (Aclida.CLI.Arity.Minimum_Required (Args.Get_Arity (Entity)) = 1,
         "One_Or_More arity must have Minimum_Required = 1");
   end Test_One_Or_More_Arity_Accepted;

   procedure Test_Zero_Or_More_Arity_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => "ZERO_PLUS_PORT", Arity_In => (Kind => Aclida.CLI.Arity.Zero_Or_More));
   begin
      Assert (Entity /= null, "Factory must accept Zero_Or_More arity without raising");
      Assert
        (Aclida.CLI.Arity.Minimum_Required (Args.Get_Arity (Entity)) = 0,
         "Zero_Or_More arity must have Minimum_Required = 0");
   end Test_Zero_Or_More_Arity_Accepted;

   procedure Test_Get_Arity_Returns_Configured_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.7
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "ARITY_CHECK", Arity_In => Args.Required_Single_Arity);
   begin
      Assert
        (Aclida.CLI.Arity.Minimum_Required (Args.Get_Arity (Entity))
         = Aclida.CLI.Arity.Minimum_Required (Args.Required_Single_Arity),
         "Get_Arity must return the arity passed as Arity_In to the factory");
   end Test_Get_Arity_Returns_Configured_Arity;

   ---------------------------------------------------------------------------
   --  Test Case 5: Boolean_Mode_Test (FUNC-ENV-007)
   ---------------------------------------------------------------------------

   type Boolean_Mode_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Boolean_Mode_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Boolean_Mode_Test);

   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_Value_Mode_Is_Env_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_Presence_Mode_Is_Presence_Type (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Presence_Means_True_Stored (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Presence_Means_False_Stored (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_True_Parsed_From_String_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_True_Parsed_From_String_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_True_Parsed_From_String_Yes (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_False_Parsed_From_String_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-007)
   procedure Test_Bool_Numeric_Disabled_Does_Not_Accept_One (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Boolean_Mode_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Boolean Mode Tests (FUNC-ENV-007)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Boolean_Mode_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Value_Mode_Is_Env_Variable_Class'Access,
          AUnit.Format ("Bool value-mode: entity is in Environment_Variable'Class"))); --  @relation(FUNC-ENV-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Presence_Mode_Is_Presence_Type'Access,
          AUnit.Format ("Bool presence-mode: entity is Boolean_Presence_Environment_Variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Means_True_Stored'Access,
          AUnit.Format ("Bool presence-mode: Get_Presence_Means returns True when set")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Means_False_Stored'Access,
          AUnit.Format ("Bool presence-mode: Get_Presence_Means returns False when set")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_True_Parsed_From_String_True'Access,
          AUnit.Format ("Bool value-mode: 'true' parses to True"))); --  @relation(FUNC-ENV-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_True_Parsed_From_String_One'Access,
          AUnit.Format ("Bool value-mode: '1' parses to True when numeric enabled"))); --  @relation(FUNC-ENV-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_True_Parsed_From_String_Yes'Access,
          AUnit.Format ("Bool value-mode: 'yes' parses to True when yes-no enabled"))); --  @relation(FUNC-ENV-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_False_Parsed_From_String_Zero'Access,
          AUnit.Format ("Bool value-mode: '0' parses to False when numeric enabled"))); --  @relation(FUNC-ENV-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Numeric_Disabled_Does_Not_Accept_One'Access,
          AUnit.Format ("Bool value-mode: '1' rejected when Enable_Numeric => False"))); --  @relation(FUNC-ENV-007)
   end Register_Tests;

   procedure Test_Bool_Value_Mode_Is_Env_Variable_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => "FEAT_FLAG");
   begin
      Assert
        (Entity.all in Args.Environment_Variable'Class,
         "Boolean value-mode entity must be in Environment_Variable'Class");
   end Test_Bool_Value_Mode_Is_Env_Variable_Class;

   procedure Test_Bool_Presence_Mode_Is_Presence_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.10
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => "NO_COLOR", Presence_Means => False);
   begin
      Assert
        (Entity.all in Booleans.Boolean_Presence_Environment_Variable'Class,
         "Presence-mode entity must be Boolean_Presence_Environment_Variable");
   end Test_Bool_Presence_Mode_Is_Presence_Type;

   procedure Test_Presence_Means_True_Stored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Presence_Means constructor round-trip; no presence-based synthesis or binding (llr_17_env.12/.13)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => "FORCE_COLOR", Presence_Means => True);
   begin
      Assert
        (Booleans.Get_Presence_Means (Booleans.Boolean_Presence_Environment_Variable (Entity.all)),
         "Get_Presence_Means must return True when Presence_Means => True was passed");
   end Test_Presence_Means_True_Stored;

   procedure Test_Presence_Means_False_Stored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Presence_Means constructor round-trip; no presence-based synthesis or binding (llr_17_env.12/.13)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => "NO_COLOR_2", Presence_Means => False);
   begin
      Assert
        (not Booleans.Get_Presence_Means (Booleans.Boolean_Presence_Environment_Variable (Entity.all)),
         "Get_Presence_Means must return False when Presence_Means => False was passed");
   end Test_Presence_Means_False_Stored;

   procedure Test_Bool_True_Parsed_From_String_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => "PARSE_TRUE");
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"true");
      Assert (Bool_Enums.Has_Value (Entity), "Has_Value must be True after binding 'true'");
      Assert (Bool_Enums.Get_Value (Entity) = True, "Get_Value must return True after binding 'true'");
   end Test_Bool_True_Parsed_From_String_True;

   procedure Test_Bool_True_Parsed_From_String_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Environment_Variable (Name => "PARSE_ONE", Enable_Numeric => True);
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"1");
      Assert (Bool_Enums.Has_Value (Entity), "Has_Value must be True after binding '1' with numeric aliases enabled");
      Assert
        (Bool_Enums.Get_Value (Entity) = True,
         "Get_Value must return True after binding '1' with numeric aliases enabled");
   end Test_Bool_True_Parsed_From_String_One;

   procedure Test_Bool_True_Parsed_From_String_Yes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Environment_Variable (Name => "PARSE_YES", Enable_Yes_No => True);
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"yes");
      Assert (Bool_Enums.Has_Value (Entity), "Has_Value must be True after binding 'yes' with yes-no aliases enabled");
      Assert (Bool_Enums.Get_Value (Entity) = True, "Get_Value must return True after binding 'yes'");
   end Test_Bool_True_Parsed_From_String_Yes;

   procedure Test_Bool_False_Parsed_From_String_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Environment_Variable (Name => "PARSE_ZERO", Enable_Numeric => True);
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"0");
      Assert (Bool_Enums.Has_Value (Entity), "Has_Value must be True after binding '0' with numeric aliases enabled");
      Assert (Bool_Enums.Get_Value (Entity) = False, "Get_Value must return False after binding '0'");
   end Test_Bool_False_Parsed_From_String_Zero;

   procedure Test_Bool_Numeric_Disabled_Does_Not_Accept_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Environment_Variable (Name => "NO_NUMERIC", Enable_Numeric => False);
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Entity, +"1")
         = "value '1' is not one of the allowed values: 'true'/'yes'/'on', 'false'/'no'/'off'",
         "When Enable_Numeric => False, '1' is reported as a rejection");
      Assert
        (not Bool_Enums.Has_Value (Entity),
         "When Enable_Numeric => False, '1' must not be accepted as a valid Boolean value");
   end Test_Bool_Numeric_Disabled_Does_Not_Accept_One;

   ---------------------------------------------------------------------------
   --  Test Case 6: Multi_Value_Test (FUNC-ENV-009)
   ---------------------------------------------------------------------------

   type Multi_Value_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Multi_Value_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Multi_Value_Test);

   --  @relation(FUNC-ENV-009)
   procedure Test_Variadic_Int_Accepts_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-009)
   procedure Test_Variadic_Enum_Preserves_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Multi_Value_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Multi-Value Tests (FUNC-ENV-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Multi_Value_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Variadic_Int_Accepts_Multiple_Values'Access,
          AUnit.Format ("Multi-value: variadic int entity accumulates values"))); --  @relation(FUNC-ENV-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Variadic_Enum_Preserves_Order'Access,
          AUnit.Format ("Multi-value: variadic enum entity preserves binding order"))); --  @relation(FUNC-ENV-009)
   end Register_Tests;

   procedure Test_Variadic_Int_Accepts_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: direct Add_Value_From_String accumulation; no Decode_Multi_Value, delimiter or Validate_Arity
      --  (llr_17_env.16/.17)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => "MULTI_PORTS", Arity_In => (Kind => Aclida.CLI.Arity.One_Or_More));
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"1000");
      Aclida_Value_Support.Add_Accepted (Entity.all, +"2000");
      Aclida_Value_Support.Add_Accepted (Entity.all, +"3000");
      Assert (Port_Ints.Value_Count (Entity) = 3, "Value_Count must be 3 after three Add_Value_From_String calls");
      Assert (Port_Ints.Get_Value_At (Entity, 1) = 1_000, "First value must be 1000");
      Assert (Port_Ints.Get_Value_At (Entity, 2) = 2_000, "Second value must be 2000");
      Assert (Port_Ints.Get_Value_At (Entity, 3) = 3_000, "Third value must be 3000");
   end Test_Variadic_Int_Accepts_Multiple_Values;

   procedure Test_Variadic_Enum_Preserves_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: direct Add_Value_From_String accumulation; no Decode_Multi_Value, delimiter or Validate_Arity
      --  (llr_17_env.16/.17)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Level_Enums.Create_Environment_Variable
          (Name => "MULTI_LEVELS", Arity_In => (Kind => Aclida.CLI.Arity.One_Or_More));
   begin
      Aclida_Value_Support.Add_Accepted (Entity.all, +"info");
      Aclida_Value_Support.Add_Accepted (Entity.all, +"warn");
      Assert (Level_Enums.Value_Count (Entity) = 2, "Value_Count must be 2 after two Add_Value_From_String calls");
      Assert (Level_Enums.Get_Value_At (Entity, 1) = Info, "First enum value must be Info");
      Assert (Level_Enums.Get_Value_At (Entity, 2) = Warn, "Second enum value must be Warn");
   end Test_Variadic_Enum_Preserves_Order;

   ---------------------------------------------------------------------------
   --  Test Case 7: Help_Section_Test (FUNC-ENV-010)
   ---------------------------------------------------------------------------

   type Help_Section_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_Section_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Help_Section_Test);

   --  @relation(FUNC-ENV-010)
   procedure Test_Env_Section_In_Help_Default_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-010)
   procedure Test_Env_Section_In_Help_Set_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-010)
   procedure Test_Env_Section_In_Help_Toggled_Back_To_False (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Help_Section_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help Section Tests (FUNC-ENV-010)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Help_Section_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Section_In_Help_Default_False'Access,
          AUnit.Format ("Help: Get_Env_Section_In_Help returns False by default"))); --  @relation(FUNC-ENV-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Section_In_Help_Set_True'Access,
          AUnit.Format ("Help: Get_Env_Section_In_Help returns True after Set (True)"))); --  @relation(FUNC-ENV-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Section_In_Help_Toggled_Back_To_False'Access,
          AUnit.Format ("Help: Get_Env_Section_In_Help reflects Set (False)"))); --  @relation(FUNC-ENV-010)
   end Register_Tests;

   procedure Test_Env_Section_In_Help_Default_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Env_Section_In_Help default only; no help is rendered (llr_17_env.18)
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"help-test-app-1");
   begin
      Assert (not RC.Get_Env_Section_In_Help (Root), "Get_Env_Section_In_Help must return False by default");
   end Test_Env_Section_In_Help_Default_False;

   procedure Test_Env_Section_In_Help_Set_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set/Get_Env_Section_In_Help round-trip only; no help is rendered (llr_17_env.18)
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"help-test-app-2");
   begin
      RC.Set_Env_Section_In_Help (Root, True);
      Assert
        (RC.Get_Env_Section_In_Help (Root),
         "Get_Env_Section_In_Help must return True after Set_Env_Section_In_Help (Root, True)");
   end Test_Env_Section_In_Help_Set_True;

   procedure Test_Env_Section_In_Help_Toggled_Back_To_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set/Get_Env_Section_In_Help round-trip only; no help is rendered (llr_17_env.18)
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"help-test-app-3");
   begin
      RC.Set_Env_Section_In_Help (Root, True);
      RC.Set_Env_Section_In_Help (Root, False);
      Assert
        (not RC.Get_Env_Section_In_Help (Root), "Get_Env_Section_In_Help must return False after being toggled back");
   end Test_Env_Section_In_Help_Toggled_Back_To_False;

   ---------------------------------------------------------------------------
   --  Test Case 8: Sensitive_Test (FUNC-ENV-011)
   ---------------------------------------------------------------------------

   type Sensitive_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Sensitive_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Sensitive_Test);

   --  @relation(FUNC-ENV-011)
   procedure Test_Sensitive_Default_False_On_Entity (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-011)
   procedure Test_Sensitive_True_Via_Factory (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-011)
   procedure Test_Sensitive_Set_True_Via_Setter (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Sensitive_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Sensitive Tests (FUNC-ENV-011)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Sensitive_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Default_False_On_Entity'Access,
          AUnit.Format ("Sensitive: Is_Sensitive defaults to False"))); --  @relation(FUNC-ENV-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_True_Via_Factory'Access,
          AUnit.Format ("Sensitive: Is_Sensitive = True when Sensitive => True in factory")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Set_True_Via_Setter'Access,
          AUnit.Format ("Sensitive: Is_Sensitive = True after Set_Sensitive (True)"))); --  @relation(FUNC-ENV-011)
   end Register_Tests;

   procedure Test_Sensitive_Default_False_On_Entity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sensitive-flag storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "PLAIN_PORT");
   begin
      Assert (not Args.Is_Sensitive (Entity), "Is_Sensitive must be False by default");
   end Test_Sensitive_Default_False_On_Entity;

   procedure Test_Sensitive_True_Via_Factory (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sensitive-flag storage only; raw-value retention and logging (llr_17_env.25) are not exercised
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "SECRET_DB_PORT", Sensitive => True);
   begin
      Assert (Args.Is_Sensitive (Entity), "Is_Sensitive must be True when Sensitive => True passed to factory");
   end Test_Sensitive_True_Via_Factory;

   procedure Test_Sensitive_Set_True_Via_Setter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sensitive-flag storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "SETTER_PORT");
   begin
      Args.Set_Sensitive (Entity.all, True);
      Assert (Args.Is_Sensitive (Entity), "Is_Sensitive must be True after Set_Sensitive (Entity.all, True)");
   end Test_Sensitive_Set_True_Via_Setter;

   ---------------------------------------------------------------------------
   --  Test Case 9: Constraint_Group_Test (FUNC-ENV-012)
   ---------------------------------------------------------------------------

   type Constraint_Group_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constraint_Group_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Constraint_Group_Test);

   --  @relation(FUNC-ENV-012)
   procedure Test_Group_ID_Default_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-012)
   procedure Test_Group_ID_Stored_Via_Factory (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-012)
   procedure Test_Group_ID_Set_Via_Setter (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Constraint_Group_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constraint Group Tests (FUNC-ENV-012)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Constraint_Group_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Group_ID_Default_Empty'Access,
          AUnit.Format ("Group: Group_ID is empty by default"))); --  @relation(FUNC-ENV-012)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Group_ID_Stored_Via_Factory'Access,
          AUnit.Format ("Group: Group_ID stored when passed to factory"))); --  @relation(FUNC-ENV-012)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Group_ID_Set_Via_Setter'Access,
          AUnit.Format ("Group: Group_ID updated via Set_Group_ID setter"))); --  @relation(FUNC-ENV-012)
   end Register_Tests;

   procedure Test_Group_ID_Default_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "UNGROUPED_PORT");
   begin
      Assert (Length (Args.Get_Group_ID (Entity)) = 0, "Group_ID must be empty when not specified in factory call");
   end Test_Group_ID_Default_Empty;

   procedure Test_Group_ID_Stored_Via_Factory (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => "GROUPED_PORT", Group_ID => "db-group");
   begin
      Assert
        (To_Latin_1 (Args.Get_Group_ID (Entity)) = "db-group",
         "Group_ID must equal 'db-group' when passed as Group_ID to factory");
   end Test_Group_ID_Stored_Via_Factory;

   procedure Test_Group_ID_Set_Via_Setter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "SETTER_GROUP_PORT");
   begin
      Args.Set_Group_ID (Entity.all, +"net-group");
      Assert
        (To_Latin_1 (Args.Get_Group_ID (Entity)) = "net-group", "Group_ID must be 'net-group' after Set_Group_ID call");
   end Test_Group_ID_Set_Via_Setter;

   ---------------------------------------------------------------------------
   --  Test Case 10: Registration_Order_Test (FUNC-ENV-013)
   ---------------------------------------------------------------------------

   type Registration_Order_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Registration_Order_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Registration_Order_Test);

   --  @relation(FUNC-ENV-013)
   procedure Test_Count_Zero_Before_Any_Registration (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-013)
   procedure Test_Count_Increments_After_Add (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-013)
   procedure Test_Entity_Retrievable_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-013)
   procedure Test_Registration_Order_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-ENV-013)
   procedure Test_Sixty_Five_Entities_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Registration_Order_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Registration Order Tests (FUNC-ENV-013)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Registration_Order_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Count_Zero_Before_Any_Registration'Access,
          AUnit.Format ("Registration: count is zero before any Add_Environment_Variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Count_Increments_After_Add'Access,
          AUnit.Format ("Registration: count increments after each Add_Environment_Variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Entity_Retrievable_By_Index'Access,
          AUnit.Format ("Registration: Get_Env_Entity returns entity at correct index")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Registration_Order_Preserved'Access,
          AUnit.Format ("Registration: Get_Env_Entity preserves declaration order"))); --  @relation(FUNC-ENV-013)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sixty_Five_Entities_Accepted'Access,
          AUnit.Format ("Registration: 65 entities accepted without error"))); --  @relation(FUNC-ENV-013)
   end Register_Tests;

   procedure Test_Count_Zero_Before_Any_Registration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: environment-entity registration count/index accessors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"reg-test-app-1");
   begin
      Assert
        (RC.Get_Env_Entity_Count (Root) = 0,
         "Get_Env_Entity_Count must return 0 before any Add_Environment_Variable call");
   end Test_Count_Zero_Before_Any_Registration;

   procedure Test_Count_Increments_After_Add (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: environment-entity registration count/index accessors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Root   : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"reg-test-app-2");
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "REG_PORT");
   begin
      RC.Add_Environment_Variable (Root, Entity);
      Assert
        (RC.Get_Env_Entity_Count (Root) = 1,
         "Get_Env_Entity_Count must return 1 after one Add_Environment_Variable call");
   end Test_Count_Increments_After_Add;

   procedure Test_Entity_Retrievable_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: environment-entity registration count/index accessors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Root   : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"reg-test-app-3");
      Entity : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "INDEXED_PORT");
   begin
      RC.Add_Environment_Variable (Root, Entity);
      Assert (RC.Get_Env_Entity_Count (Root) = 1, "Count must be 1");
      Assert
        (To_Latin_1 (Args.Get_Name (RC.Get_Env_Entity (Root, 1))) = "INDEXED_PORT",
         "Get_Env_Entity (Root, 1) must return the registered entity by name");
   end Test_Entity_Retrievable_By_Index;

   procedure Test_Registration_Order_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: environment-entity registration count/index accessors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Root    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"reg-test-app-4");
      Entity1 : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => "FIRST_PORT");
      Entity2 : constant Args.Argument_Access := Level_Enums.Create_Environment_Variable (Name => "SECOND_LEVEL");
      Entity3 : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => "THIRD_FLAG");
   begin
      RC.Add_Environment_Variable (Root, Entity1);
      RC.Add_Environment_Variable (Root, Entity2);
      RC.Add_Environment_Variable (Root, Entity3);
      Assert (RC.Get_Env_Entity_Count (Root) = 3, "Count must be 3");
      Assert
        (To_Latin_1 (Args.Get_Name (RC.Get_Env_Entity (Root, 1))) = "FIRST_PORT",
         "Index 1 must be the first registered entity");
      Assert
        (To_Latin_1 (Args.Get_Name (RC.Get_Env_Entity (Root, 2))) = "SECOND_LEVEL",
         "Index 2 must be the second registered entity");
      Assert
        (To_Latin_1 (Args.Get_Name (RC.Get_Env_Entity (Root, 3))) = "THIRD_FLAG",
         "Index 3 must be the third registered entity");
   end Test_Registration_Order_Preserved;

   procedure Test_Sixty_Five_Entities_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: environment-entity registration count/index accessors are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"reg-test-app-5");
   begin
      --  Distinct names: one command cannot read one variable through two
      --  entities (FUNC-ENV-014 declaration check).
      for I in 1 .. 65 loop
         RC.Add_Environment_Variable
           (Root, Port_Ints.Create_Environment_Variable (Name => ("VAR_" & I'Image (2 .. I'Image'Last))));
      end loop;
      Assert (RC.Get_Env_Entity_Count (Root) = 65, "Must accept at least 65 environment variable registrations");
   end Test_Sixty_Five_Entities_Accepted;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Test Case 11: Binding_Phase_Test (FUNC-ENV-007 / FUNC-ENV-008 / FUNC-ENV-009 / FUNC-ENV-011)
   --
   --  Exercises the standalone environment-variable binding phase of Run
   --  through the public API, unlike the direct Add_Value_From_String tests
   --  above: presence-mode synthesis (llr_17_env.12/.13), variadic decoding
   --  (llr_17_env.16) and sensitive raw-value non-retention (llr_17_env.25).
   ---------------------------------------------------------------------------

   type Binding_Phase_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Binding_Phase_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Binding_Phase_Test);
   overriding
   procedure Set_Up (T : in out Binding_Phase_Test);
   overriding
   procedure Tear_Down (T : in out Binding_Phase_Test);

   procedure Test_Presence_Mode_Feeds_Synthesised_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Presence_Mode_Synthesis_Matrix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Variadic_Env_Decodes_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Variadic_Env_Error_Names_Variable (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Env_Value_Not_Logged (T : in out AUnit.Test_Cases.Test_Case'Class);

   ENV_PRESENCE : constant String := "ACLIDA_R2T_PRESENCE";
   ENV_PORTS    : constant String := "ACLIDA_R2T_PORTS";
   ENV_SECRET   : constant String := "ACLIDA_R2T_SECRET";
   ENV_PLAIN    : constant String := "ACLIDA_R2T_PLAIN";
   SECRET_RAW   : constant String := "ACLIDA_R2T_TOPSECRET";

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   overriding
   function Name (T : Binding_Phase_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Standalone env-var binding phase (FUNC-ENV-007/008/009/011)");
   end Name;

   overriding
   procedure Set_Up (T : in out Binding_Phase_Test) is
      pragma Unreferenced (T);
   begin
      Aclida_Integration_Support.Restore_Env;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Binding_Phase_Test) is
      pragma Unreferenced (T);
   begin
      Aclida_Integration_Support.Restore_Env;
   end Tear_Down;

   procedure Test_Presence_Mode_Feeds_Synthesised_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.12
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Entity : constant Args.Argument_Access :=
        Booleans.Create_Presence_Environment_Variable (Name => ENV_PRESENCE, Presence_Means => True);
   begin
      RC.Add_Environment_Variable (App, Entity);
      Aclida_Integration_Support.Set_Env (ENV_PRESENCE, "1");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "presence-mode binding must succeed: " & Run.Stderr);
      end;
      Assert (Args.Is_Set (Entity), "llr_17_env.12: Is_Set SHALL be True after a present variable");
      Assert (Booleans.Bool_Enums.Has_Value (Entity), "llr_17_env.12: Has_Value SHALL be True, as in value mode");
      Assert (Booleans.Bool_Enums.Get_Value (Entity), "llr_17_env.12: Get_Value SHALL be the synthesised True");
      Assert
        (Args.Get_Value_Source (Entity) = VS.Environment,
         "llr_17_env.12: the value source SHALL be Environment, as in value mode");
      Assert (Booleans.Bool_Enums.Value_Count (Entity) = 1, "llr_17_env.12: exactly one value");
      Assert
        (not Aclida.CLI.Types.Validation_Results.Is_Failure (Args.Validate (Entity)),
         "llr_17_env.12: Validate SHALL pass exactly as in value-parsing mode");
      Aclida_Integration_Support.Clear_Env (ENV_PRESENCE);
   end Test_Presence_Mode_Feeds_Synthesised_Value;

   procedure Test_Presence_Mode_Synthesis_Matrix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.13
      pragma Unreferenced (T);

      procedure Check
        (Presence_Means : Boolean;
         Env_Value      : String;
         Allow_Empty    : Boolean;
         Set_Var        : Boolean;
         Expect_Set     : Boolean;
         Expect_Value   : Boolean;
         Label          : String)
      is
         App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
         Entity : constant Args.Argument_Access :=
           Booleans.Create_Presence_Environment_Variable
             (Name => ENV_PRESENCE, Presence_Means => Presence_Means, Allow_Empty_Env => Allow_Empty);
      begin
         RC.Add_Environment_Variable (App, Entity);
         if Set_Var then
            Aclida_Integration_Support.Set_Env (ENV_PRESENCE, Env_Value);
         else
            Aclida_Integration_Support.Clear_Env (ENV_PRESENCE);
         end if;
         declare
            Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
         begin
            Assert (Run.Code = RC.Exit_Success, Label & ": the run must succeed: " & Run.Stderr);
         end;
         Assert (Args.Is_Set (Entity) = Expect_Set, Label & ": Is_Set SHALL match the text");
         if Expect_Set then
            Assert
              (Booleans.Bool_Enums.Get_Value (Entity) = Expect_Value,
               Label & ": the synthesised value SHALL be Presence_Means");
            Assert (Args.Get_Value_Source (Entity) = VS.Environment, Label & ": the source SHALL be Environment");
         else
            Assert
              (Args.Get_Value_Source (Entity) /= VS.Environment,
               Label & ": nothing SHALL be synthesised (Unset or Default)");
         end if;
      end Check;
   begin
      --  Presence_Means => True (FORCE_COLOR-style)
      Check (True, "1", False, True, True, True, "force: present non-empty");
      Check (True, "", True, True, True, True, "force: empty with Allow_Empty_Env");
      Check (True, "", False, True, False, False, "force: empty without Allow_Empty_Env");
      Check (True, "", False, False, False, False, "force: unset");
      --  Presence_Means => False (NO_COLOR-style)
      Check (False, "1", False, True, True, False, "nocolor: present non-empty");
      Check (False, "", True, True, True, False, "nocolor: empty with Allow_Empty_Env");
      Check (False, "", False, True, False, False, "nocolor: empty without Allow_Empty_Env");
      Check (False, "", False, False, False, False, "nocolor: unset");
   end Test_Presence_Mode_Synthesis_Matrix;

   procedure Test_Variadic_Env_Decodes_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.16
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_PORTS, Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      RC.Add_Environment_Variable (App, Entity);
      Aclida_Integration_Support.Set_Env (ENV_PORTS, "11:22:33");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "a delimited variadic value must bind: " & Run.Stderr);
      end;
      Assert (Port_Ints.Value_Count (Entity) = 3, "llr_17_env.16: Decode_Multi_Value SHALL yield three elements");
      Assert (Port_Ints.Get_Value_At (Entity, 1) = 11, "llr_17_env.16: the first element is converted in order");
      Assert (Port_Ints.Get_Value_At (Entity, 2) = 22, "llr_17_env.16: the second element is converted in order");
      Assert (Port_Ints.Get_Value_At (Entity, 3) = 33, "llr_17_env.16: the third element is converted in order");
      Aclida_Integration_Support.Clear_Env (ENV_PORTS);
   end Test_Variadic_Env_Decodes_In_Order;

   procedure Test_Variadic_Env_Error_Names_Variable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.16
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_PORTS, Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      RC.Add_Environment_Variable (App, Entity);
      Aclida_Integration_Support.Set_Env (ENV_PORTS, "11:not-a-number:33");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.16: a failing element SHALL produce a usage error, got" & Run.Code'Image);
         Assert
           (Has (Run.Stderr, ENV_PORTS),
            "llr_17_env.16: the error SHALL identify the source variable, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_PORTS);
   end Test_Variadic_Env_Error_Names_Variable;

   procedure Test_Sensitive_Env_Value_Not_Logged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.25
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_SECRET, Sensitive => True);
      Plain  : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_PLAIN, Sensitive => False);
   begin
      RC.Add_Environment_Variable (App, Secret);
      RC.Add_Environment_Variable (App, Plain);

      --  A sensitive entity's invalid raw value must not be logged.
      Aclida_Integration_Support.Set_Env (ENV_SECRET, SECRET_RAW);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "an invalid sensitive value SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, SECRET_RAW),
            "llr_17_env.25: the raw sensitive value SHALL NOT be logged, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, ENV_SECRET),
            "llr_17_env.25: the sensitive diagnostic SHALL still name the variable, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SECRET);

      --  Contrast: a non-sensitive entity does log the offending value.
      Aclida_Integration_Support.Set_Env (ENV_PLAIN, SECRET_RAW);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "an invalid plain value SHALL be a usage error");
         Assert
           (Has (Run.Stderr, SECRET_RAW),
            "the contrast fixture: a non-sensitive invalid value is shown, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_PLAIN);
   end Test_Sensitive_Env_Value_Not_Logged;

   overriding
   procedure Register_Tests (T : in out Binding_Phase_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Mode_Feeds_Synthesised_Value'Access,
          AUnit.Format ("Presence mode feeds the synthesised boolean (FUNC-ENV-007)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Mode_Synthesis_Matrix'Access,
          AUnit.Format ("Presence synthesis: unset / empty / Allow_Empty_Env (FUNC-ENV-007)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Variadic_Env_Decodes_In_Order'Access,
          AUnit.Format ("Variadic env decodes and converts in order (FUNC-ENV-009)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Variadic_Env_Error_Names_Variable'Access,
          AUnit.Format ("Variadic env error names the variable (FUNC-ENV-009)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Env_Value_Not_Logged'Access,
          AUnit.Format ("Sensitive env raw value is not logged (FUNC-ENV-011)")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Case 12: Statement_Coverage_Test (FUNC-ENV-001/004/005/008/011)
   --
   --  Real tests for the standalone env-var statements R2c-G left uncovered:
   --  the dedicated entity contract (llr_17_env.1), Empty-versus-Unset and
   --  Allow_Empty_Env (llr_17_env.5), the Boolean no-false-from-absence rule
   --  (llr_17_env.6), mandatory-if rules through Typed_Rules (llr_17_env.9),
   --  the non-sensitive binding diagnostic (llr_17_env.14) and the sensitive
   --  masking of that diagnostic (llr_17_env.23), plus the help-section
   --  contract probes (llr_17_env.21/.22/.24).
   ---------------------------------------------------------------------------

   ENV_ONE           : constant String := "ACLIDA_R2T2_ONE";
   ENV_EMPTY_PLAIN   : constant String := "ACLIDA_R2T2_EMPTY_PLAIN";
   ENV_EMPTY_DEF     : constant String := "ACLIDA_R2T2_EMPTY_DEF";
   ENV_BOOL_PLAIN    : constant String := "ACLIDA_R2T2_BOOL_PLAIN";
   ENV_BOOL_DEF      : constant String := "ACLIDA_R2T2_BOOL_DEF";
   ENV_BOOL_EMPTY    : constant String := "ACLIDA_R2T2_BOOL_EMPTY";
   ENV_BOOL_EMPTY_D  : constant String := "ACLIDA_R2T2_BOOL_EMPTY_D";
   ENV_RULE_SRC      : constant String := "ACLIDA_R2T2_RULE_SRC";
   ENV_RULE_TGT      : constant String := "ACLIDA_R2T2_RULE_TGT";
   ENV_DIAG          : constant String := "ACLIDA_R2T2_DIAG";
   ENV_SENS_DIAG     : constant String := "ACLIDA_R2T2_SENS_DIAG";
   RAW_BAD           : constant String := "ACLIDA_R2T2_NOT_A_NUMBER";
   ENV_ALLOW_SETTER  : constant String := "ACLIDA_R2T2_ALLOW_SETTER";
   ENV_ALLOW_FACT    : constant String := "ACLIDA_R2T2_ALLOW_FACTORY";
   ENV_SENS_VAR      : constant String := "ACLIDA_R2T2_SENS_VAR";
   ENV_SENS_OPT      : constant String := "ACLIDA_R2T2_SENS_OPT";
   ENV_SENS_ROT      : constant String := "ACLIDA_R2T2_SENS_ROT";
   ENV_SENS_FLAG     : constant String := "ACLIDA_R2T2_SENS_FLAG";
   ENV_SENS_FLAG_ROT : constant String := "ACLIDA_R2T2_SENS_FLAG_ROT";
   ENV_SENS_CON      : constant String := "ACLIDA_R2T2_SENS_CON";
   ENV_SENS_CON2     : constant String := "ACLIDA_R2T2_SENS_CON2";
   ENV_SENS_DUMP     : constant String := "ACLIDA_R2T2_SENS_DUMP";
   SECRET_OK         : constant String := "54321";
   SECRET_BAD        : constant String := "ACLIDA_R2T2_SECRET_BAD";
   ENV_REQ           : constant String := "ACLIDA_R2T2_REQ";
   ENV_OPT           : constant String := "ACLIDA_R2T2_OPT";
   ENV_STAND         : constant String := "ACLIDA_R2T2_STAND";
   ENV_TOK           : constant String := "ACLIDA_R2T2_TOK";
   ENV_SENS_HELP     : constant String := "ACLIDA_R2T2_SENS_HELP";
   ENV_HIDDEN        : constant String := "ACLIDA_R2T2_HIDDEN";
   ENV_SENS_VAL      : constant String := "ACLIDA_R2T2_SENS_VAL";
   ENV_SENS_ANN      : constant String := "ACLIDA_R2T2_SENS_ANN";
   ENV_SENS_DEP      : constant String := "ACLIDA_R2T2_SENS_DEP";

   --  Library-level spy: the command handler records what it reads from the
   --  standalone env entity through the captured handle during Run.
   Handler_Calls  : Natural := 0;
   Handler_Entity : Args.Nullable_Argument_Access := null;
   Handler_Set    : Boolean := False;
   Handler_Value  : Test_Port := Test_Port'First;
   Handler_Source : VS.Value_Source := VS.Unset;

   procedure Captured_Handle_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Calls := Handler_Calls + 1;
      if Handler_Entity /= null then
         Handler_Set := Args.Is_Set (Args.Argument_Access (Handler_Entity));
         Handler_Value := Port_Ints.Get_Value (Args.Argument_Access (Handler_Entity));
         Handler_Source := Args.Get_Value_Source (Args.Argument_Access (Handler_Entity));
      end if;
   end Captured_Handle_Handler;

   --  A failing validator whose message embeds the value it was given (the
   --  typed value, i.e. the raw string for a string entity/option).
   function Reject_Embedding_Value (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      return
        Aclida.CLI.Types.Validation_Failure
          (To_String_Type ("REJECT-MARKER value '" & Value & "' is rejected"));
   end Reject_Embedding_Value;

   --  A spy validator: counts its calls and embeds both the value and a
   --  distinctive marker in its failure text.
   Validator_Calls : Natural := 0;

   function Reject_With_Marker (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      Validator_Calls := Validator_Calls + 1;
      return
        Aclida.CLI.Types.Validation_Failure
          (To_String_Type ("REJECT-MARKER value '" & Value & "' is rejected"));
   end Reject_With_Marker;

   type Statement_Coverage_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Statement_Coverage_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Statement_Coverage_Test);
   overriding
   procedure Set_Up (T : in out Statement_Coverage_Test);
   overriding
   procedure Tear_Down (T : in out Statement_Coverage_Test);

   procedure Test_Standalone_Entity_Dedicated_And_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Env_Unset_Or_Allow_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boolean_Absence_Never_Environment_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mandatory_If_Rule_Over_Env_Entities (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Env_Member_Of_Value_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Sensitive_Env_Error_Details (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Env_Error_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Variadic_Env_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Option_Env_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Env_Constraint_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Env_Dump_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Env_Error_Constructor_Redacts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Section_Left_Column_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Bound_Reserved_Category_First (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Help_Masks_Default_And_Hides (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Option_Env_Validator_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Standalone_Env_Validator_Runs_In_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Help_Masks_Non_Identity_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Standalone_Env_Validator_Runs_On_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Env_Category_Pinned_First_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Env_Category_Unpinned_Priority (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Env_Category_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Env_Category_Getters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Option_Help_Masks_All_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Sensitive_Option_Help_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Option_Without_Env_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sensitive_Flag_Help_Masks_Non_Identity_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Statement_Coverage_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Standalone env-var statement coverage (FUNC-ENV-001/004/005/008/011)");
   end Name;

   overriding
   procedure Set_Up (T : in out Statement_Coverage_Test) is
      pragma Unreferenced (T);
   begin
      Aclida_Integration_Support.Restore_Env;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Statement_Coverage_Test) is
      pragma Unreferenced (T);
   begin
      Aclida_Integration_Support.Restore_Env;
   end Tear_Down;

   --  llr_17_env.1: a standalone entity is a dedicated Environment_Variable,
   --  never a CLI argument/option/flag, resolved in the binding phase from
   --  the environment or its declared default and rendered in the dedicated
   --  help section.
   procedure Test_Standalone_Entity_Dedicated_And_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.1
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access :=
        RC.New_Root_Command (Name => +"app", Handler => Captured_Handle_Handler'Access);
      Extra  : constant Args.Argument_Access :=
        Str_Args.Create_Argument
          (Name => "extra", Description => "positional", Arity_In => Args.Optional_Single_Arity);
      Entity : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_ONE, Description => "Standalone port", Default => 8_080);
   begin
      RC.Add_Environment_Variable (App, Entity);
      RC.Add_Argument (App, Extra);
      RC.Set_Env_Section_In_Help (App, True);

      Assert
        (Entity.all in Args.Environment_Variable'Class, "llr_17_env.1: the entity SHALL be an Environment_Variable");
      Assert (not Args.Is_Option (Entity), "llr_17_env.1: a standalone entity SHALL NOT be an option");
      Assert (not Args.Is_Flag (Entity), "llr_17_env.1: a standalone entity SHALL NOT be a flag");
      Assert (not Args.Is_Argument (Entity), "llr_17_env.1: a standalone entity SHALL NOT be a positional");

      declare
         Help_Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Help_Text, "Environment variables:"), "llr_17_env.1: the dedicated section SHALL render");
         Assert (Has (Help_Text, ENV_ONE), "llr_17_env.1: the entity SHALL be listed in that section");
      end;

      Aclida_Integration_Support.Clear_Env (ENV_ONE);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.1: the binding phase SHALL succeed: " & Run.Stderr);
      end;
      Assert (Args.Is_Set (Entity), "llr_17_env.1: the declared default SHALL leave Is_Set True");
      Assert (Port_Ints.Get_Value (Entity) = 8_080, "llr_17_env.1: Get_Value SHALL expose the typed default 8080");
      Assert
        (Args.Get_Value_Source (Entity) = VS.Default,
         "llr_17_env.1: an unset variable's only non-environment source is the declared default");

      --  The entity is never an option/flag: a --<name> token cannot set it.
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "--" & ENV_ONE & "=5555");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.1: a --<name> token SHALL be rejected (never the entity), got" & Run.Code'Image);
      end;

      --  Nor is it a positional: a bare token goes to the positional argument
      --  while the entity's value still comes from the environment, and the
      --  handler reads it through the captured handle during Run.
      Aclida_Integration_Support.Set_Env (ENV_ONE, "9090");
      Handler_Calls := 0;
      Handler_Entity := Entity;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "5555");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.1: the positional run SHALL succeed: " & Run.Stderr);
      end;
      Assert
        (Aclida_Occurrence_Test_Support.Values_Image (Extra) = "5555",
         "llr_17_env.1: the bare token SHALL bind the positional, not the entity");
      Assert (Args.Is_Set (Entity), "llr_17_env.1: the environment SHALL set the entity");
      Assert (Port_Ints.Get_Value (Entity) = 9_090, "llr_17_env.1: Get_Value SHALL expose the environment value");
      Assert
        (Args.Get_Value_Source (Entity) = VS.Environment,
         "llr_17_env.1: the environment SHALL win over the declared default (only these two sources)");
      Assert (Handler_Calls = 1, "llr_17_env.1: the command handler SHALL run");
      Assert
        (Handler_Set and then Handler_Value = 9_090 and then Handler_Source = VS.Environment,
         "llr_17_env.1: the handler SHALL read the environment value through the captured handle");
      Aclida_Integration_Support.Clear_Env (ENV_ONE);
   end Test_Standalone_Entity_Dedicated_And_Bound;

   --  llr_17_env.5: Empty is Unset by default; Set_Allow_Empty_Env makes the
   --  empty raw value a present value through conversion.
   procedure Test_Empty_Env_Unset_Or_Allow_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.5
      pragma Unreferenced (T);
      App      : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain    : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => ENV_EMPTY_PLAIN);
      With_Def : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_EMPTY_DEF, Default => "fallback");
      By_Set   : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => ENV_ALLOW_SETTER);
      By_Fact  : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_ALLOW_FACT, Allow_Empty_Env => True);
   begin
      RC.Add_Environment_Variable (App, Plain);
      RC.Add_Environment_Variable (App, With_Def);
      RC.Add_Environment_Variable (App, By_Set);
      RC.Add_Environment_Variable (App, By_Fact);
      --  The statement names the Set_Allow_Empty_Env opt-in API.
      Args.Set_Allow_Empty_Env (By_Set.all, True);
      Aclida_Integration_Support.Set_Env (ENV_EMPTY_PLAIN, "");
      Aclida_Integration_Support.Set_Env (ENV_EMPTY_DEF, "");
      Aclida_Integration_Support.Set_Env (ENV_ALLOW_SETTER, "");
      Aclida_Integration_Support.Set_Env (ENV_ALLOW_FACT, "");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.5: an Empty variable SHALL not fail: " & Run.Stderr);
      end;
      Assert (not Args.Is_Set (Plain), "llr_17_env.5: Empty without a default SHALL be treated as Unset");
      Assert (Args.Get_Value_Source (Plain) = VS.Unset, "llr_17_env.5: ... and report Value_Source.Unset");
      Assert
        (Args.Get_Value_Source (With_Def) = VS.Default,
         "llr_17_env.5: Empty with a declared default SHALL fall back to Default");
      Assert
        (Str_Args.Get_Value (With_Def) = "fallback", "llr_17_env.5: the declared default SHALL be the bound value");
      Assert (Args.Is_Set (By_Set), "llr_17_env.5: Set_Allow_Empty_Env SHALL make the empty value present");
      Assert
        (Args.Get_Value_Source (By_Set) = VS.Environment,
         "llr_17_env.5: the setter opt-in SHALL give the empty value the Environment source");
      Assert (Str_Args.Has_Value (By_Set), "llr_17_env.5: the setter opt-in value SHALL pass through conversion");
      Assert (Str_Args.Get_Value (By_Set) = "", "llr_17_env.5: the setter opt-in SHALL bind the empty raw string");
      Assert (Args.Is_Set (By_Fact), "llr_17_env.5: the factory opt-in SHALL make the empty value present too");
      Assert
        (Args.Get_Value_Source (By_Fact) = VS.Environment,
         "llr_17_env.5: the factory opt-in SHALL give the empty value the Environment source");
      Assert (Str_Args.Get_Value (By_Fact) = "", "llr_17_env.5: the factory opt-in SHALL bind the empty raw string");
      Aclida_Integration_Support.Clear_Env (ENV_EMPTY_PLAIN);
      Aclida_Integration_Support.Clear_Env (ENV_EMPTY_DEF);
      Aclida_Integration_Support.Clear_Env (ENV_ALLOW_SETTER);
      Aclida_Integration_Support.Clear_Env (ENV_ALLOW_FACT);
   end Test_Empty_Env_Unset_Or_Allow_Empty;

   --  llr_17_env.6: an unset or empty-without-opt-in Boolean reports Unset,
   --  or Default when it declares one, never Environment with False.
   procedure Test_Boolean_Absence_Never_Environment_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.6
      pragma Unreferenced (T);
      App       : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain     : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => ENV_BOOL_PLAIN);
      Defaulted : constant Args.Argument_Access :=
        Bool_Enums.Create_Environment_Variable (Name => ENV_BOOL_DEF, Default => False);
      Empty     : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => ENV_BOOL_EMPTY);
      Empty_Def : constant Args.Argument_Access :=
        Bool_Enums.Create_Environment_Variable (Name => ENV_BOOL_EMPTY_D, Default => False);
   begin
      RC.Add_Environment_Variable (App, Plain);
      RC.Add_Environment_Variable (App, Defaulted);
      RC.Add_Environment_Variable (App, Empty);
      RC.Add_Environment_Variable (App, Empty_Def);
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_PLAIN);
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_DEF);
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_EMPTY);
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_EMPTY_D);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.6: an unset Boolean SHALL not fail: " & Run.Stderr);
      end;
      Assert (Args.Get_Value_Source (Plain) = VS.Unset, "llr_17_env.6: unset without default SHALL be Unset");
      Assert (not Bool_Enums.Has_Value (Plain), "llr_17_env.6: ... with no value");
      Assert (Args.Get_Value_Source (Defaulted) = VS.Default, "llr_17_env.6: unset with a default SHALL be Default");
      Assert (Bool_Enums.Get_Value (Defaulted) = False, "llr_17_env.6: the declared default SHALL be bound");

      Aclida_Integration_Support.Set_Env (ENV_BOOL_EMPTY, "");
      Aclida_Integration_Support.Set_Env (ENV_BOOL_EMPTY_D, "");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.6: an empty Boolean SHALL not fail: " & Run.Stderr);
      end;
      Assert (Args.Get_Value_Source (Empty) = VS.Unset, "llr_17_env.6: empty without Allow_Empty_Env SHALL be Unset");
      Assert (not Bool_Enums.Has_Value (Empty), "llr_17_env.6: ... with no value");
      Assert
        (Args.Get_Value_Source (Empty_Def) = VS.Default,
         "llr_17_env.6: empty with a declared default SHALL be Default");
      Assert (Bool_Enums.Get_Value (Empty_Def) = False, "llr_17_env.6: the declared default SHALL be bound");
      Assert
        (Args.Get_Value_Source (Defaulted) /= VS.Environment
         and then Args.Get_Value_Source (Empty_Def) /= VS.Environment,
         "llr_17_env.6: a False value SHALL never be reported as Environment with False");
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_EMPTY);
      Aclida_Integration_Support.Clear_Env (ENV_BOOL_EMPTY_D);
   end Test_Boolean_Absence_Never_Environment_False;

   --  llr_17_env.9: a compound mandatory-if rule (Typed_Rules + Add_Constraint)
   --  makes a variable mandatory only when another variable is also set.
   procedure Test_Mandatory_If_Rule_Over_Env_Entities (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.9
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Source : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => ENV_RULE_SRC);
      Target : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => ENV_RULE_TGT);
   begin
      RC.Add_Environment_Variable (App, Source);
      RC.Add_Environment_Variable (App, Target);
      RC.Add_Constraint (App, TR.Requires (Source, Target));

      Aclida_Integration_Support.Clear_Env (ENV_RULE_SRC);
      Aclida_Integration_Support.Clear_Env (ENV_RULE_TGT);
      Aclida_Integration_Support.Set_Env (ENV_RULE_SRC, "1");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.9: source set SHALL make the target mandatory-if, got" & Run.Code'Image);
      end;

      Aclida_Integration_Support.Set_Env (ENV_RULE_TGT, "2");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.9: both set SHALL satisfy the rule: " & Run.Stderr);
      end;

      Aclida_Integration_Support.Clear_Env (ENV_RULE_SRC);
      Aclida_Integration_Support.Clear_Env (ENV_RULE_TGT);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.9: source absent SHALL not trigger the rule: " & Run.Stderr);
      end;

      Aclida_Integration_Support.Set_Env (ENV_RULE_TGT, "2");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Success,
            "llr_17_env.9: target alone SHALL be accepted (source is the trigger): " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_RULE_TGT);
   end Test_Mandatory_If_Rule_Over_Env_Entities;

   --  O-U5a-1: a constrained-string environment variable is a member of a value-based typed rule
   --  declared through Add_Constraint (llr_9_val.22: a standalone environment entity is a valid rule
   --  member, evaluated at validation time) and Environment is the recorded source of the value
   --  (llr_17_env.26: the Set_Value_Source clause for a present value). Before the fix the string
   --  Has_Typed_Value ignored the environment, so the rule never applied.
   procedure Test_String_Env_Member_Of_Value_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.22 llr_17_env.26
      pragma Unreferenced (T);
      ENV_MODE   : constant String := "ACLIDA_U5A_RULE_MODE";
      ENV_TARGET : constant String := "ACLIDA_U5A_RULE_TARGET";
      App        : constant RC.Root_Command_Access :=
        RC.New_Root_Command (Name => +"app", Handler => Captured_Handle_Handler'Access);
      Mode       : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => ENV_MODE);
      Target     : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => ENV_TARGET);
   begin
      RC.Add_Environment_Variable (App, Mode);
      RC.Add_Environment_Variable (App, Target);
      RC.Add_Constraint
        (App, Str_Args.When_Value_Requires (Option_Instance => Mode, Expected => "json", Required_Args => [Target]));

      Handler_Entity := null;

      --  Conforming value, target present: the rule is satisfied.
      Handler_Calls := 0;
      Aclida_Integration_Support.Clear_Env (ENV_TARGET);
      Aclida_Integration_Support.Set_Env (ENV_MODE, "json");
      Aclida_Integration_Support.Set_Env (ENV_TARGET, "out.txt");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Success,
            "llr_9_val.22: value json with its target SHALL satisfy the rule: " & Run.Stderr);
         Assert
           (Args.Get_Value_Source (Mode) = VS.Environment,
            "llr_17_env.26: a present variable SHALL record Environment as its source");
         Assert (Handler_Calls = 1, "llr_9_val.22: the handler SHALL run for json with its target");
      end;

      --  Triggering value, target missing: the rule is evaluated on the environment value and fails.
      Handler_Calls := 0;
      Aclida_Integration_Support.Clear_Env (ENV_TARGET);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_9_val.22: value json without its target SHALL be a usage error, got" & Run.Code'Image);
         Assert
           (Args.Get_Value_Source (Mode) = VS.Environment,
            "llr_17_env.26: the source SHALL stay Environment when the rule fails");
         Assert (Handler_Calls = 0, "llr_9_val.22: the rule SHALL be evaluated before the handler runs");
      end;

      --  Non-triggering value: the rule does not apply.
      Handler_Calls := 0;
      Aclida_Integration_Support.Set_Env (ENV_MODE, "text");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_9_val.22: value text SHALL not trigger the rule: " & Run.Stderr);
         Assert (Handler_Calls = 1, "llr_9_val.22: the handler SHALL run for value text");
      end;

      Aclida_Integration_Support.Clear_Env (ENV_MODE);
      Aclida_Integration_Support.Clear_Env (ENV_TARGET);
   end Test_String_Env_Member_Of_Value_Rule;

   --  llr_17_env.14: a non-sensitive binding error names the variable, the
   --  raw failing value and the rejection reason.
   procedure Test_Non_Sensitive_Env_Error_Details (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.14
      pragma Unreferenced (T);
      App  : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Port : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => ENV_DIAG);
   begin
      RC.Add_Environment_Variable (App, Port);
      Aclida_Integration_Support.Set_Env (ENV_DIAG, RAW_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.14: an unconvertible value SHALL be a usage error");
         Assert
           (Has (Run.Stderr, ENV_DIAG),
            "llr_17_env.14: the diagnostic SHALL name the exact declared variable, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, RAW_BAD),
            "llr_17_env.14: the diagnostic SHALL show the raw failing value, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "not an integer"),
            "llr_17_env.14: the diagnostic SHALL state the rejection reason, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_DIAG);
   end Test_Non_Sensitive_Env_Error_Details;

   --  llr_17_env.23: a sensitive entity's binding error omits the raw value
   --  while still naming the variable and stating the reason.
   procedure Test_Sensitive_Env_Error_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_SENS_DIAG, Sensitive => True);
   begin
      RC.Add_Environment_Variable (App, Secret);
      Aclida_Integration_Support.Set_Env (ENV_SENS_DIAG, RAW_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: an invalid sensitive value SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, RAW_BAD),
            "llr_17_env.23: the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_SENS_DIAG & "'"),
            "llr_17_env.23: the diagnostic SHALL still name the variable, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "is not valid"),
            "llr_17_env.23: the diagnostic SHALL still state the rejection reason, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_DIAG);
   end Test_Sensitive_Env_Error_Masks_Value;

   --  llr_17_env.23 (variadic): a sensitive variadic element failure masks the
   --  offending raw element while naming the variable.
   procedure Test_Sensitive_Variadic_Env_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => ENV_SENS_VAR, Sensitive => True, Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      RC.Add_Environment_Variable (App, Secret);
      Aclida_Integration_Support.Set_Env (ENV_SENS_VAR, "1:" & RAW_BAD & ":3");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: a variadic element failure SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, RAW_BAD),
            "llr_17_env.23 (variadic): the raw sensitive element SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_SENS_VAR & "'"),
            "llr_17_env.23 (variadic): the diagnostic SHALL name the variable, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "is not valid"),
            "llr_17_env.23 (variadic): the diagnostic SHALL state the rejection reason, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VAR);
   end Test_Sensitive_Variadic_Env_Masks_Value;

   --  llr_17_env.23 (option-bound): the same masking holds when the sensitive
   --  entity is an option bound to an environment variable.
   procedure Test_Sensitive_Option_Env_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Opt : constant Args.Argument_Access :=
        Port_Ints.Create_Option (Long_Name => "workers", Description => "Workers");
   begin
      Args.Set_Env_Name (Opt.all, +ENV_SENS_OPT);
      Args.Set_Sensitive (Opt.all, True);
      RC.Add_Option (App, Opt);
      Aclida_Integration_Support.Set_Env (ENV_SENS_OPT, RAW_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: an option-bound env failure SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, RAW_BAD),
            "llr_17_env.23 (option-bound): the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_SENS_OPT & "'"),
            "llr_17_env.23 (option-bound): the diagnostic SHALL name the variable, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "is not valid"),
            "llr_17_env.23 (option-bound): the diagnostic SHALL state the rejection reason, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_OPT);
   end Test_Sensitive_Option_Env_Masks_Value;

   --  Constraint diagnostics are not tagged llr_17_env.23: by design the
   --  role-derived message carries neither the standalone entity's name nor a
   --  value-rejection reason (standalone env entities are not in Custom_Args).
   --  This routine keeps the value-absence guard.
   procedure Test_Sensitive_Env_Constraint_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a constraint diagnostic carries neither the entity name nor a value-rejection reason; only
      --  raw-value absence can be checked here
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_SENS_CON, Sensitive => True);
      Other  : constant Args.Argument_Access := Port_Ints.Create_Environment_Variable (Name => ENV_SENS_CON2);
   begin
      RC.Add_Environment_Variable (App, Secret);
      RC.Add_Environment_Variable (App, Other);
      RC.Add_Constraint (App, TR.Mutually_Exclusive ([Secret, Other]));
      Aclida_Integration_Support.Set_Env (ENV_SENS_CON, SECRET_OK);
      Aclida_Integration_Support.Set_Env (ENV_SENS_CON2, "7");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: the constraint violation SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, SECRET_OK),
            "llr_17_env.23 (constraint): the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_CON);
      Aclida_Integration_Support.Clear_Env (ENV_SENS_CON2);
   end Test_Sensitive_Env_Constraint_Masks_Value;

   --  The registry dump is not an error, diagnostic or log surface named by
   --  llr_17_env.23; this routine only guards the machine-readable dump.
   procedure Test_Sensitive_Env_Dump_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a registry dump is not an error message, diagnostic or log entry; it only guards the
      --  machine-readable dump against carrying the raw value
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_SENS_DUMP, Sensitive => True);
   begin
      RC.Add_Environment_Variable (App, Secret);
      Aclida_Integration_Support.Set_Env (ENV_SENS_DUMP, SECRET_OK);
      declare
         Bind : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Bind.Code = RC.Exit_Success, "llr_17_env.23: the binding run SHALL succeed: " & Bind.Stderr);
      end;
      declare
         Dump : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
      begin
         Assert (Dump.Code = RC.Exit_Success, "llr_17_env.23: __dump-registry SHALL succeed: " & Dump.Stderr);
         Assert (Has (Dump.Stdout, ENV_SENS_DUMP), "llr_17_env.23 (dump): the dump SHALL name the variable");
         Assert
           (not Has (Dump.Stdout, SECRET_OK), "llr_17_env.23 (dump): the dump SHALL NOT carry the raw sensitive value");
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_DUMP);
   end Test_Sensitive_Env_Dump_Masks_Value;

   --  llr_17_env.23 (constructor): the public Invalid_Env_Value_Error masks a
   --  sensitive value and keeps the variable name.
   procedure Test_Sensitive_Env_Error_Constructor_Redacts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      Err : constant Errs.CLI_Error :=
        Errs.Invalid_Env_Value_Error
          (Argument_Name => +"workers",
           Env_Name      => +ENV_SENS_DUMP,
           Value         => +SECRET_BAD,
           Expected_Type => +"integer",
           Sensitive     => True);
      Msg : constant String := To_Latin_1 (Errs.Get_Message (Err));
   begin
      Assert
        (not Has (Msg, SECRET_BAD), "llr_17_env.23: the error constructor SHALL redact the sensitive value: " & Msg);
      Assert
        (Has (Msg, "'" & ENV_SENS_DUMP & "'"),
         "llr_17_env.23: the error constructor SHALL still name the variable: " & Msg);
      Assert
        (Has (Msg, "which is not of the type 'integer'"),
         "llr_17_env.23: the error constructor SHALL state the rejection reason: " & Msg);
      Assert (Has (Msg, "<redacted>"), "llr_17_env.23: the redaction marker SHALL be explicit: " & Msg);
   end Test_Sensitive_Env_Error_Constructor_Redacts;

   --  llr_17_env.21: the section entry's left column is the name followed by
   --  its placeholder (<NAME> required, [TYPE] optional).
   procedure Test_Env_Section_Left_Column_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.21
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Req : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => ENV_REQ, Description => "Required var", Arity_In => Args.Required_Single_Arity);
      Opt : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_OPT, Description => "Optional var", Default => 7);
   begin
      RC.Add_Environment_Variable (App, Req);
      RC.Add_Environment_Variable (App, Opt);
      RC.Set_Env_Section_In_Help (App, True);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert
           (Has (Text, ENV_REQ & " <" & ENV_REQ & ">"),
            "llr_17_env.21: a required entity's left column SHALL be 'NAME <NAME>': " & Text);
         Assert
           (Has (Text, ENV_OPT & " [INTEGER]"),
            "llr_17_env.21: an optional entity's left column SHALL be 'NAME [TYPE]': " & Text);
      end;
   end Test_Env_Section_Left_Column_Placeholder;

   --  llr_17_env.22: by default only standalone entities are listed and
   --  option-bound ones keep [env: NAME]; the opt-in reserved category
   --  renders first.
   procedure Test_Option_Bound_Reserved_Category_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Tok        : constant Args.Argument_Access :=
        Str_Args.Create_Option (Long_Name => "token", Description => "Inline token");
      Standalone : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_STAND, Description => "Standalone var");
   begin
      Args.Set_Env_Name (Tok.all, +ENV_TOK);
      RC.Add_Option (App, Tok);
      RC.Add_Environment_Variable (App, Standalone);
      RC.Set_Env_Section_In_Help (App, True);
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
      begin
         Assert (Has (Text, "[env: " & ENV_TOK & "]"), "llr_17_env.22: the inline [env:] annotation SHALL stay");
         Assert (not Has (Section, ENV_TOK), "llr_17_env.22: option-bound vars SHALL NOT be listed by default");
         Assert (Has (Section, ENV_STAND), "llr_17_env.22: standalone entities SHALL be listed by default");
      end;

      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
         Tok_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_TOK);
         Std_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_STAND);
      begin
         Assert (Has (Section, ENV_TOK), "llr_17_env.22: the opt-in SHALL list the option-bound variable");
         Assert (Has (Section, "--token"), "llr_17_env.22: the reserved entry SHALL point at the option");
         Assert
           (Tok_At > 0 and then Std_At > 0 and then Tok_At < Std_At,
            "llr_17_env.22: the reserved category SHALL render first: " & Section);
      end;
   end Test_Option_Bound_Reserved_Category_First;

   --  llr_17_env.24: a sensitive entity's help entry shows only identity,
   --  never a cleartext default or the current value; a hidden entity is
   --  omitted.
   procedure Test_Sensitive_Help_Masks_Default_And_Hides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.24
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => ENV_SENS_HELP, Description => "Secret help var", Default => 42_424, Sensitive => True);
      Hidden : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_HIDDEN, Description => "Hidden help var", Hidden => True);
   begin
      RC.Add_Environment_Variable (App, Secret);
      RC.Add_Environment_Variable (App, Hidden);
      RC.Set_Env_Section_In_Help (App, True);
      Aclida_Integration_Support.Set_Env (ENV_SENS_HELP, "9999");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.24: the fixture run SHALL succeed: " & Run.Stderr);
      end;
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Text, ENV_SENS_HELP), "llr_17_env.24: the sensitive name SHALL be shown");
         Assert (Has (Text, "Secret help var"), "llr_17_env.24: the description SHALL be shown");
         Assert (Has (Text, "(optional)"), "llr_17_env.24: the required/optional status SHALL be shown");
         Assert (not Has (Text, "[default: 42424]"), "llr_17_env.24: the cleartext default SHALL NOT be shown");
         Assert (not Has (Text, "9999"), "llr_17_env.24: the current environment value SHALL NOT be shown");
         Assert (not Has (Text, ENV_HIDDEN), "llr_17_env.24: a hidden entity SHALL be omitted");
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_HELP);
   end Test_Sensitive_Help_Masks_Default_And_Hides;

   --  A48 (llr_17_env.23): a failing validator on a sensitive option bound to
   --  an environment variable SHALL show the generic source-aware rejection,
   --  naming the variable, and SHALL NOT echo the validator's text or the raw
   --  value.
   procedure Test_Sensitive_Option_Env_Validator_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Opt : constant Args.Argument_Access := Str_Args.Create_Option (Long_Name => "token", Description => "Token");
   begin
      Args.Set_Env_Name (Opt.all, +ENV_SENS_VAL);
      Args.Set_Sensitive (Opt.all, True);
      Str_Args.Add_Validator (Opt, Reject_Embedding_Value'Access);
      RC.Add_Option (App, Opt);
      Aclida_Integration_Support.Set_Env (ENV_SENS_VAL, SECRET_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: the validator failure SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.23 (validator): the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.23 (validator): the validator's own text SHALL NOT be shown, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "the value of '" & ENV_SENS_VAL & "' does not pass validation"),
            "llr_17_env.23 (validator): the generic A48 message SHALL name the variable and reason, stderr: "
            & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VAL);
   end Test_Sensitive_Option_Env_Validator_Masks_Value;

   --  A49/A51 (llr_17_env.26): a custom validator attached to a standalone
   --  Environment_Variable SHALL run in the binding phase; a failure SHALL be
   --  a usage error naming the variable (and, when sensitive, the A48 generic
   --  message without the raw value or the validator's text).
   procedure Test_Standalone_Env_Validator_Runs_In_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.26
      pragma Unreferenced (T);
      ENV_STAND_VALID : constant String := "ACLIDA_R2T2_STAND_VALID";
      ENV_SENS_VALID  : constant String := "ACLIDA_R2T2_SENS_VALID";
      ENV_FREE_VALID  : constant String := "ACLIDA_R2T2_FREE_VALID";
      Plain_App       : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Sens_App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain           : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_STAND_VALID);
      Secret          : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_SENS_VALID, Sensitive => True);
   begin
      Str_Args.Add_Validator (Plain, Reject_With_Marker'Access);
      Str_Args.Add_Validator (Secret, Reject_With_Marker'Access);
      RC.Add_Environment_Variable (Plain_App, Plain);
      RC.Add_Environment_Variable (Sens_App, Secret);

      --  Plain half: the installed validator is the cause (spy count = 1), its
      --  distinctive marker reaches the diagnostic, and the variable name is
      --  an exact quoted token.
      Aclida_Integration_Support.Set_Env (ENV_STAND_VALID, "plain-value");
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Plain_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26: the installed validator SHALL run exactly once");
         Assert
           (Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26: the validator's marker SHALL reach the diagnostic, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_STAND_VALID & "'"),
            "llr_17_env.26: the diagnostic SHALL name the variable as an exact token, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_STAND_VALID);

      --  The same value is accepted when no validator is attached: the failure
      --  is the validator's, not a value or binding flaw.
      declare
         Free_App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
         Free     : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => ENV_FREE_VALID);
      begin
         RC.Add_Environment_Variable (Free_App, Free);
         Aclida_Integration_Support.Set_Env (ENV_FREE_VALID, "plain-value");
         declare
            Run : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (Free_App, "");
         begin
            Assert
              (Run.Code = RC.Exit_Success,
               "llr_17_env.26: the same value SHALL be accepted without the validator, got" & Run.Code'Image);
         end;
         Aclida_Integration_Support.Clear_Env (ENV_FREE_VALID);
      end;

      --  Sensitive half: the exact A48 generic line, the name inside it, no raw
      --  value, and no validator text (appending REJECT-MARKER fails).
      Aclida_Integration_Support.Set_Env (ENV_SENS_VALID, SECRET_BAD);
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Sens_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing sensitive standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26: the sensitive validator SHALL run exactly once");
         Assert
           (Has (Run.Stderr, "the value of '" & ENV_SENS_VALID & "' does not pass validation"),
            "llr_17_env.26 (sensitive): the A48 generic line SHALL name the variable and reason, stderr: "
            & Run.Stderr);
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.26 (sensitive): the raw value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26 (sensitive): the validator's text SHALL NOT be appended, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VALID);
   end Test_Standalone_Env_Validator_Runs_In_Binding;

   --  llr_17_env.24: a sensitive entity shows only its identity annotations
   --  (name, description, placeholder, required/optional status, [sensitive]);
   --  allowed values, a delimiter annotation and deprecation must not render.
   procedure Test_Sensitive_Help_Masks_Non_Identity_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.24 llr_17_env.34
      pragma Unreferenced (T);
      App               : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret_Enum       : constant Args.Argument_Access :=
        Level_Enums.Create_Environment_Variable
          (Name => ENV_SENS_ANN, Description => "Secret level", Sensitive => True);
      Deprecated_Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_SENS_DEP, Description => "Secret port", Sensitive => True);
      --  A delimiter can only be declared on an Option; an option-bound
      --  environment variable is listed in this section through the opt-in.
      Delimited_Secret  : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name   => "secret-pair",
           Description => "Secret pair",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.Delimiters (+",;"));
   begin
      Args.Set_Deprecated (Deprecated_Secret.all, True);
      Args.Set_Deprecation_Message (Deprecated_Secret.all, +"SECRET-DEPRECATION-TEXT");
      Args.Set_Env_Name (Delimited_Secret.all, To_String_Type (ENV_SENS_DEP & "_PAIR"));
      Args.Set_Sensitive (Delimited_Secret.all, True);
      RC.Add_Environment_Variable (App, Secret_Enum);
      RC.Add_Environment_Variable (App, Deprecated_Secret);
      RC.Add_Option (App, Delimited_Secret);
      RC.Set_Env_Section_In_Help (App, True);
      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Text, ENV_SENS_ANN), "llr_17_env.24: the sensitive name SHALL be shown");
         Assert
           (not Has (Text, "Allowed"),
            "llr_17_env.24: allowed values SHALL NOT be shown for a sensitive entity: " & Text);
         Assert
           (not Has (Text, "DEPRECATED"),
            "llr_17_env.24: the deprecation marker SHALL NOT be shown for a sensitive entity: " & Text);
         Assert
           (not Has (Text, "SECRET-DEPRECATION-TEXT"),
            "llr_17_env.24: the deprecation message SHALL NOT be shown for a sensitive entity: " & Text);
         Assert
           (not Has (Text, "values separated by"),
            "llr_17_env.24: a delimiter annotation SHALL NOT be shown for a sensitive env-bound entity: " & Text);
      end;
   end Test_Sensitive_Help_Masks_Non_Identity_Annotations;

   --  llr_17_env.26: a standalone entity resolved from its declared default
   --  has its custom validators run in the binding phase, once per resolved
   --  value (and the same A48 masking applies when sensitive).
   procedure Test_Standalone_Env_Validator_Runs_On_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.26
      pragma Unreferenced (T);
      ENV_DEF_VALID : constant String := "ACLIDA_R2T2_DEF_VALID";
      ENV_SENS_DEF  : constant String := "ACLIDA_R2T2_SENS_DEF";
      ENV_FREE_DEF  : constant String := "ACLIDA_R2T2_FREE_DEF";
      Plain_App     : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Sens_App      : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain         : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_DEF_VALID, Default => "plain-default");
      Secret        : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => ENV_SENS_DEF, Sensitive => True, Default => SECRET_BAD);
   begin
      Str_Args.Add_Validator (Plain, Reject_With_Marker'Access);
      Str_Args.Add_Validator (Secret, Reject_With_Marker'Access);
      RC.Add_Environment_Variable (Plain_App, Plain);
      RC.Add_Environment_Variable (Sens_App, Secret);

      --  Plain half: the unset variable falls back to its declared default and
      --  the installed validator is the cause (spy count = 1).
      Aclida_Integration_Support.Clear_Env (ENV_DEF_VALID);
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Plain_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26 (default): a rejected default SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26 (default): the validator SHALL run exactly once on the default");
         Assert
           (Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26 (default): the validator's marker SHALL reach the diagnostic, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_DEF_VALID & "'"),
            "llr_17_env.26 (default): the diagnostic SHALL name the variable as an exact token, stderr: " & Run.Stderr);
      end;

      --  Sensitive half: the A48 generic line, no raw default, no validator text.
      Aclida_Integration_Support.Clear_Env (ENV_SENS_DEF);
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Sens_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26 (sensitive default): a rejected default SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26 (sensitive default): the validator SHALL run exactly once");
         Assert
           (Has (Run.Stderr, "the value of '" & ENV_SENS_DEF & "' does not pass validation"),
            "llr_17_env.26 (sensitive default): the A48 generic line SHALL name the variable, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.26 (sensitive default): the raw value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26 (sensitive default): the validator's text SHALL NOT be shown, stderr: " & Run.Stderr);
      end;

      --  Without a validator the same default is accepted.
      declare
         Free_App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
         Free     : constant Args.Argument_Access :=
           Str_Args.Create_Environment_Variable (Name => ENV_FREE_DEF, Default => "plain-default");
      begin
         RC.Add_Environment_Variable (Free_App, Free);
         Aclida_Integration_Support.Clear_Env (ENV_FREE_DEF);
         declare
            Run : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (Free_App, "");
         begin
            Assert
              (Run.Code = RC.Exit_Success,
               "llr_17_env.26 (default): the same default SHALL be accepted without a validator, got" & Run.Code'Image);
         end;
      end;
   end Test_Standalone_Env_Validator_Runs_On_Default;

   --  llr_17_env.22: the opt-in reserved option-bound category is pinned first
   --  by default, and the new knobs' getters return their defaults.
   procedure Test_Option_Env_Category_Pinned_First_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Tok        : constant Args.Argument_Access :=
        Str_Args.Create_Option (Long_Name => "token", Description => "Inline token");
      Standalone : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_STAND, Description => "Standalone var");
   begin
      Args.Set_Env_Name (Tok.all, +ENV_TOK);
      RC.Add_Option (App, Tok);
      RC.Add_Environment_Variable (App, Standalone);
      RC.Set_Env_Section_In_Help (App, True);
      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      Assert
        (RC.Is_Option_Env_Category_Pinned_First (App),
         "llr_17_env.22: the reserved category SHALL be pinned by default");
      Assert
        (RC.Get_Option_Env_Category_Display_Priority (App) = 0,
         "llr_17_env.22: the reserved category priority SHALL default to 0");
      Assert
        (not RC.Is_Option_Env_Category_Hidden (App),
         "llr_17_env.22: the reserved category SHALL NOT be hidden by default");
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
         Tok_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_TOK);
         Std_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_STAND);
      begin
         Assert
           (Tok_At > 0 and then Std_At > 0 and then Tok_At < Std_At,
            "llr_17_env.22: the pinned reserved category SHALL render first: " & Section);
      end;
   end Test_Option_Env_Category_Pinned_First_Default;

   --  llr_17_env.22: with the pin cleared, the configured priority orders the
   --  reserved category after a lower-priority category.
   procedure Test_Option_Env_Category_Unpinned_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Cat        : constant Args.Category_Access :=
        new Args.Category_Description'(Name => +"Aardvark", Description => +"");
      Tok        : constant Args.Argument_Access :=
        Str_Args.Create_Option (Long_Name => "token", Description => "Inline token");
      Standalone : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_STAND, Description => "Standalone var", Category => Cat);
   begin
      Args.Set_Env_Name (Tok.all, +ENV_TOK);
      RC.Add_Option (App, Tok);
      RC.Add_Environment_Variable (App, Standalone);
      RC.Set_Env_Section_In_Help (App, True);
      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      RC.Set_Option_Env_Category_Pinned_First (App, False);
      RC.Set_Option_Env_Category_Display_Priority (App, 10);
      RC.Set_Option_Category_Display_Priority (App, +"Aardvark", 1);
      Assert (not RC.Is_Option_Env_Category_Pinned_First (App), "llr_17_env.22: clearing the pin SHALL be observable");
      Assert
        (RC.Get_Option_Env_Category_Display_Priority (App) = 10,
         "llr_17_env.22: the configured priority SHALL be observable");
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
         Aa_At   : constant Natural := Ada.Strings.Fixed.Index (Section, "Aardvark");
         Tok_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_TOK);
      begin
         Assert (Aa_At > 0 and then Tok_At > 0, "llr_17_env.22: both categories SHALL render: " & Section);
         Assert (Aa_At < Tok_At, "llr_17_env.22: an unpinned reserved category SHALL sort by priority: " & Section);
      end;
   end Test_Option_Env_Category_Unpinned_Priority;

   --  llr_17_env.22: hiding the reserved category removes it and its entries
   --  while the inline [env: NAME] annotation stays.
   procedure Test_Option_Env_Category_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Tok        : constant Args.Argument_Access :=
        Str_Args.Create_Option (Long_Name => "token", Description => "Inline token");
      Standalone : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => ENV_STAND, Description => "Standalone var");
   begin
      Args.Set_Env_Name (Tok.all, +ENV_TOK);
      RC.Add_Option (App, Tok);
      RC.Add_Environment_Variable (App, Standalone);
      RC.Set_Env_Section_In_Help (App, True);
      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      RC.Set_Option_Env_Category_Hidden (App, True);
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
      begin
         Assert (RC.Is_Option_Env_Category_Hidden (App), "llr_17_env.22: hiding SHALL be observable");
         Assert
           (Has (Text, "[env: " & ENV_TOK & "]"),
            "llr_17_env.22: the inline [env:] annotation SHALL stay when the category is hidden");
         Assert
           (not Has (Section, ENV_TOK),
            "llr_17_env.22: a hidden reserved category SHALL NOT list its entries: " & Section);
         Assert
           (Has (Section, ENV_STAND),
            "llr_17_env.22: hiding the reserved category SHALL NOT hide standalone entities: " & Section);
      end;
   end Test_Option_Env_Category_Hidden;

   --  llr_17_env.22: the new knobs' getters return their per-root defaults and
   --  observe each setter.
   procedure Test_Option_Env_Category_Getters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
   begin
      Assert (RC.Is_Option_Env_Category_Pinned_First (App), "llr_17_env.22: pinned-first SHALL default to True");
      Assert
        (RC.Get_Option_Env_Category_Display_Priority (App) = 0, "llr_17_env.22: display priority SHALL default to 0");
      Assert (not RC.Is_Option_Env_Category_Hidden (App), "llr_17_env.22: hidden SHALL default to False");
      RC.Set_Option_Env_Category_Display_Priority (App, 7);
      RC.Set_Option_Env_Category_Pinned_First (App, False);
      RC.Set_Option_Env_Category_Hidden (App, True);
      Assert (RC.Get_Option_Env_Category_Display_Priority (App) = 7, "llr_17_env.22: priority setter SHALL round-trip");
      Assert (not RC.Is_Option_Env_Category_Pinned_First (App), "llr_17_env.22: pinned-first setter SHALL round-trip");
      Assert (RC.Is_Option_Env_Category_Hidden (App), "llr_17_env.22: hidden setter SHALL round-trip");
   end Test_Option_Env_Category_Getters;

   --  llr_17_env.24 (A55): a sensitive option bound to an env variable shows
   --  only its name, description, placeholder, required/optional status and
   --  the [sensitive] marker; default, allowed values, delimiter, deprecation
   --  and repeatable are all suppressed.
   procedure Test_Sensitive_Option_Help_Masks_All_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.34
      pragma Unreferenced (T);
      App     : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Allowed : Str_Args.Value_Vector := Str_Args.Value_Vectors.Empty_Vector;
      Secret  : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name           => "secret",
           Description         => "Secret value",
           Arity_In            => Args.One_Plus,
           Delimiters          => Args.Delimiters (+",;"),
           Is_Deprecated       => True,
           Deprecation_Message => "SECRET-DEPRECATION-MARKER",
           Env_Name            => ENV_SENS_OPT,
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Default             => "SECRET-DEFAULT");
      Rotate  : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name       => "rotate",
           Description     => "Rotating secret",
           Env_Name        => ENV_SENS_ROT,
           Env_Is_Explicit => True,
           Sensitive       => True,
           Occurrences     => Args.Repeatable);
   begin
      Str_Args.Value_Vectors.Append (Allowed, "alpha");
      Str_Args.Value_Vectors.Append (Allowed, "beta");
      Str_Args.Allow_Values (Secret, Allowed);
      RC.Add_Option (App, Secret);
      RC.Add_Option (App, Rotate);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Text, "--secret"), "llr_17_env.24: the sensitive option name SHALL be shown");
         Assert (Has (Text, "Secret value"), "llr_17_env.24: the description SHALL be shown");
         Assert (Has (Text, "<SECRET"), "llr_17_env.24: the value placeholder SHALL be shown");
         Assert
           (Has (Text, ", sensitive]"), "llr_17_env.24: the sensitive marker SHALL be shown in the [env:] annotation");
         Assert
           (not Has (Text, "Allowed"),
            "llr_17_env.24: allowed values SHALL NOT be shown for a sensitive option: " & Text);
         Assert
           (not Has (Text, "[default:"),
            "llr_17_env.24: the default SHALL NOT be shown for a sensitive option: " & Text);
         Assert
           (not Has (Text, "values separated by"),
            "llr_17_env.24: the delimiter SHALL NOT be shown for a sensitive option: " & Text);
         Assert
           (not Has (Text, "DEPRECATED"),
            "llr_17_env.24: deprecation SHALL NOT be shown for a sensitive option: " & Text);
         Assert
           (not Has (Text, "SECRET-DEPRECATION-MARKER"),
            "llr_17_env.24: the deprecation message SHALL NOT be shown: " & Text);
         Assert
           (not Has (Text, "(repeatable)"),
            "llr_17_env.24: the repeatable annotation SHALL NOT be shown for a sensitive option: " & Text);
      end;
   end Test_Sensitive_Option_Help_Masks_All_Annotations;

   --  llr_17_env.24 (A55): the same option without the sensitive marker keeps
   --  every annotation -- non-sensitive help is unchanged.
   procedure Test_Non_Sensitive_Option_Help_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.34
      pragma Unreferenced (T);
      App          : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Allowed      : Str_Args.Value_Vector := Str_Args.Value_Vectors.Empty_Vector;
      Plain        : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name           => "public",
           Description         => "Public value",
           Arity_In            => Args.One_Plus,
           Delimiters          => Args.Delimiters (+",;"),
           Is_Deprecated       => True,
           Deprecation_Message => "PUBLIC-DEPRECATION-MARKER",
           Env_Name            => ENV_SENS_OPT,
           Env_Is_Explicit     => True,
           Sensitive           => False,
           Default             => "PUBLIC-DEFAULT");
      Plain_Rotate : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name       => "public-rotate",
           Description     => "Public rotating value",
           Env_Name        => ENV_SENS_ROT,
           Env_Is_Explicit => True,
           Sensitive       => False,
           Occurrences     => Args.Repeatable);
   begin
      Str_Args.Value_Vectors.Append (Allowed, "alpha");
      Str_Args.Value_Vectors.Append (Allowed, "beta");
      Str_Args.Allow_Values (Plain, Allowed);
      RC.Add_Option (App, Plain);
      RC.Add_Option (App, Plain_Rotate);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Text, "Allowed"), "llr_17_env.24: a non-sensitive option SHALL keep its allowed values: " & Text);
         Assert
           (Has (Text, "[default: PUBLIC-DEFAULT]"),
            "llr_17_env.24: a non-sensitive option SHALL keep its default: " & Text);
         Assert
           (Has (Text, "values separated by"),
            "llr_17_env.24: a non-sensitive option SHALL keep its delimiter: " & Text);
         Assert (Has (Text, "DEPRECATED"), "llr_17_env.24: a non-sensitive option SHALL keep deprecation: " & Text);
         Assert
           (Has (Text, "PUBLIC-DEPRECATION-MARKER"),
            "llr_17_env.24: a non-sensitive option SHALL keep its deprecation message: " & Text);
         Assert
           (Has (Text, "(repeatable)"),
            "llr_17_env.24: a non-sensitive option SHALL keep the repeatable annotation: " & Text);
      end;
   end Test_Non_Sensitive_Option_Help_Unchanged;

   --  llr_17_env.24 (A55): the mask applies to an option BOUND TO AN
   --  environment variable; a sensitive option with no env binding is not in
   --  scope and keeps its annotations (and has no [sensitive] marker).
   procedure Test_Sensitive_Option_Without_Env_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.34
      pragma Unreferenced (T);
      App     : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Allowed : Str_Args.Value_Vector := Str_Args.Value_Vectors.Empty_Vector;
      Solo    : constant Args.Argument_Access :=
        Str_Args.Create_Option
          (Long_Name           => "solo",
           Description         => "Solo secret",
           Is_Deprecated       => True,
           Deprecation_Message => "SOLO-DEPRECATED",
           Sensitive           => True,
           Default             => "SOLO-DEFAULT");
   begin
      Str_Args.Value_Vectors.Append (Allowed, "only");
      Str_Args.Allow_Values (Solo, Allowed);
      RC.Add_Option (App, Solo);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert
           (Has (Text, "Allowed"),
            "llr_17_env.24: a sensitive option with no env binding SHALL keep its allowed values: " & Text);
         Assert
           (Has (Text, "[default: SOLO-DEFAULT]"),
            "llr_17_env.24: a sensitive option with no env binding SHALL keep its default: " & Text);
         Assert (Has (Text, "DEPRECATED"), "llr_17_env.24: ... and its deprecation: " & Text);
         Assert
           (not Has (Text, ", sensitive]"),
            "llr_17_env.24: an option with no env binding SHALL NOT carry the sensitive marker: " & Text);
      end;
   end Test_Sensitive_Option_Without_Env_Unchanged;

   --  llr_17_env.34 (A55/A56): a sensitive flag bound to an env variable shows
   --  only its name, description and required/optional status (a flag has no
   --  value placeholder), plus the [sensitive] marker; deprecation, the
   --  visible default and repeatable are suppressed.
   procedure Test_Sensitive_Flag_Help_Masks_Non_Identity_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.34
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Force  : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name           => +"force",
           Description         => +"Force secret",
           Default_Value       => True,
           Is_Deprecated       => True,
           Deprecation_Message => +"FLAG-DEPRECATION-MARKER");
      Rotate : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"rotate-force", Description => +"Rotating force", Occurrences => Args.Repeatable);
   begin
      Args.Set_Env_Name (Force.all, +ENV_SENS_FLAG);
      Args.Set_Sensitive (Force.all, True);
      Args.Set_Env_Name (Rotate.all, +ENV_SENS_FLAG_ROT);
      Args.Set_Sensitive (Rotate.all, True);
      RC.Add_Flag (App, Force);
      RC.Add_Flag (App, Rotate);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         --  A flag renders no <PLACEHOLDER> and, in this renderer, no explicit
         --  required/optional annotation: it is an optional --[no-] switch.
         Assert (Has (Text, "--[no-]force"), "llr_17_env.34: the flag name SHALL be shown: " & Text);
         Assert (Has (Text, "Force secret"), "llr_17_env.34: the description SHALL be shown: " & Text);
         Assert
           (not Has (Text, "<FORCE"),
            "llr_17_env.34: a flag has no value placeholder, so none SHALL be shown: " & Text);
         Assert (Has (Text, ", sensitive]"), "llr_17_env.34: the sensitive marker SHALL be shown: " & Text);
         Assert
           (not Has (Text, "DEPRECATED"),
            "llr_17_env.34: deprecation SHALL NOT be shown for a sensitive flag: " & Text);
         Assert
           (not Has (Text, "FLAG-DEPRECATION-MARKER"),
            "llr_17_env.34: the deprecation message SHALL NOT be shown: " & Text);
         Assert
           (not Has (Text, "[default:"),
            "llr_17_env.34: a flag default SHALL NOT be shown for a sensitive flag: " & Text);
         Assert
           (not Has (Text, "(repeatable)"),
            "llr_17_env.34: the repeatable annotation SHALL NOT be shown for a sensitive flag: " & Text);
      end;
   end Test_Sensitive_Flag_Help_Masks_Non_Identity_Annotations;

   overriding
   procedure Register_Tests (T : in out Statement_Coverage_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Standalone_Entity_Dedicated_And_Bound'Access,
          AUnit.Format ("Standalone entity: dedicated, bound from env/default, rendered (FUNC-ENV-001)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Env_Unset_Or_Allow_Empty'Access,
          AUnit.Format ("Empty is Unset by default, present with Allow_Empty_Env (FUNC-ENV-004)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Boolean_Absence_Never_Environment_False'Access,
          AUnit.Format ("Unset/empty Boolean is Unset or Default, never Environment False (FUNC-ENV-004)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Mandatory_If_Rule_Over_Env_Entities'Access,
          AUnit.Format ("Mandatory-if rule over env entities via Typed_Rules (FUNC-ENV-005)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_String_Env_Member_Of_Value_Rule'Access,
          AUnit.Format ("Constrained-string env var is a value-rule member, source Environment (O-U5a-1)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_Sensitive_Env_Error_Details'Access,
          AUnit.Format ("Non-sensitive env error names variable, raw value, reason (FUNC-ENV-008)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Env_Error_Masks_Value'Access,
          AUnit.Format ("Sensitive env error masks the raw value but keeps name/reason (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Variadic_Env_Masks_Value'Access,
          AUnit.Format ("Sensitive variadic env element is masked (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Option_Env_Masks_Value'Access,
          AUnit.Format ("Sensitive option-bound env value is masked (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Env_Constraint_Masks_Value'Access,
          AUnit.Format ("Sensitive env value is absent from constraint diagnostics (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Env_Dump_Masks_Value'Access,
          AUnit.Format ("Sensitive env value is absent from the registry dump (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Env_Error_Constructor_Redacts'Access,
          AUnit.Format ("Sensitive env error constructor redacts the value (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Section_Left_Column_Placeholder'Access,
          AUnit.Format ("Env section entry placeholder in the left column (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Bound_Reserved_Category_First'Access,
          AUnit.Format ("Option-bound vars inline by default, reserved category first opt-in (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Help_Masks_Default_And_Hides'Access,
          AUnit.Format ("Sensitive help masks default/value, hidden entity omitted (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Option_Env_Validator_Masks_Value'Access,
          AUnit.Format ("Sensitive option-bound env validator failure is masked (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Standalone_Env_Validator_Runs_In_Binding'Access,
          AUnit.Format ("Standalone env validator runs in the binding phase (FUNC-ENV-013)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Help_Masks_Non_Identity_Annotations'Access,
          AUnit.Format ("Sensitive help masks allowed values, delimiters and deprecation (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Standalone_Env_Validator_Runs_On_Default'Access,
          AUnit.Format ("Standalone env validator runs on the declared default (FUNC-ENV-013)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Env_Category_Pinned_First_Default'Access,
          AUnit.Format ("Option-bound env category pinned first by default (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Env_Category_Unpinned_Priority'Access,
          AUnit.Format ("Unpinned option-bound env category sorts by priority (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Env_Category_Hidden'Access,
          AUnit.Format ("Hidden option-bound env category drops entries, keeps [env:] (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Env_Category_Getters'Access,
          AUnit.Format ("Option-bound env category knob getters/setters (FUNC-ENV-010)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Option_Help_Masks_All_Annotations'Access,
          AUnit.Format ("Sensitive option-bound env help masks every non-identity annotation (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_Sensitive_Option_Help_Unchanged'Access,
          AUnit.Format ("Non-sensitive option-bound env help is unchanged (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Option_Without_Env_Unchanged'Access,
          AUnit.Format ("Sensitive option without env binding keeps its help (FUNC-ENV-011)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Flag_Help_Masks_Non_Identity_Annotations'Access,
          AUnit.Format ("Sensitive env-bound flag help masks every non-identity annotation (FUNC-ENV-011)")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Type_Hierarchy_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Factory_Metadata_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_Binding_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Arity_Semantics_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Boolean_Mode_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Multi_Value_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Help_Section_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Sensitive_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constraint_Group_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Registration_Order_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Binding_Phase_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Statement_Coverage_Test));
      return Result;
   end Suite;

end Aclida_Typed_Env_Vars_Tests;
