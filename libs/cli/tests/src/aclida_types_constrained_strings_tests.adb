-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Strings_Tests - Tests for String Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types;     use String_Types;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Containers;
with Ada.Unchecked_Deallocation;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Types.Numeric_Conversions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Validation;
with Aclida.CLI.Value_State;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.Errors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

with Aclida_Value_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Types_Constrained_Strings_Tests is

   package Val renames Aclida.CLI.Validation;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;

   use Aclida.CLI.Types;
   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Arguments.Argument_Access;
   use type Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Test category constants (Category_Access references long-lived storage).
   Input_Options_Cat  : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category (Name => "Input Options", Description => "");
   Output_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category (Name => "Output Options", Description => "");

   ---------------------------------------------------------------------------
   --  Generic Instantiation
   --
   --  The package is generic with an empty formal list.  A single instantiation
   --  is sufficient for all test cases; additional instantiations verify that
   --  multiple independent package instances can coexist.
   ---------------------------------------------------------------------------

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package String_Args2 is new Aclida.CLI.Types.Constrained.Strings;

   --  Image_Of is unconstrained, so it may return text that starts at Positive'Last; the built-in 'Image never does.
   function Lone_Blank_At_Top (V : Integer) return Wide_Wide_String is
      pragma Unreferenced (V);
      Buffer : constant Wide_Wide_String (Positive'Last .. Positive'Last) := (others => ' ');
   begin
      return Buffer;
   end Lone_Blank_At_Top;

   function Blank_Digit_At_Top (V : Integer) return Wide_Wide_String is
      pragma Unreferenced (V);
      Buffer : constant Wide_Wide_String (Positive'Last - 1 .. Positive'Last) := (' ', '7');
   begin
      return Buffer;
   end Blank_Digit_At_Top;

   package Lone_Blank_Numeric is new Aclida.CLI.Types.Numeric_Conversions (T => Integer, Image_Of => Lone_Blank_At_Top);
   package Blank_Digit_Numeric is new
     Aclida.CLI.Types.Numeric_Conversions (T => Integer, Image_Of => Blank_Digit_At_Top);

   ---------------------------------------------------------------------------
   --  Evaluation Helpers
   --
   --  The string conditions read the typed value through the captured handle
   --  themselves (Has_Typed_Value / Get_Typed_Value); Is_Present is the only
   --  callback they consume, so presence means "the handle carries a typed
   --  value".  These callbacks let a condition or a typed rule be evaluated
   --  directly against a controlled argument setup.
   ---------------------------------------------------------------------------

   function Is_Present (Argument_Ref : Aclida.CLI.Arguments.Argument_Access) return Boolean is
   begin
      return String_Args.Has_Typed_Value (Argument_Ref);
   end Is_Present;

   function Get_Value (Argument_Ref : Aclida.CLI.Arguments.Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      if String_Args.Has_Typed_Value (Argument_Ref) then
         return String_Args.Get_Typed_Value (Argument_Ref);
      end if;
      return "";
   end Get_Value;

   --  Replace the captured handle's typed value (reset first, so a prior
   --  value never lingers).
   procedure Set_Value (Arg : String_Args.Argument_Access; Value : String_Type) is
   begin
      Aclida.CLI.Arguments.Reset (Arg.all);
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Value));
   end Set_Value;

   procedure Clear_Value (Arg : String_Args.Argument_Access) is
   begin
      Aclida.CLI.Arguments.Reset (Arg.all);
   end Clear_Value;

   function Make_Option (Name : String) return String_Args.Argument_Access is
   begin
      return String_Args.Create_Option (Long_Name => Name);
   end Make_Option;

   function Condition_True (Cond : Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref) return Boolean is
   begin
      return Cond.Evaluate (Is_Present'Access, Get_Value'Access);
   end Condition_True;

   function Rule_Succeeds (Rule : String_Args.Typed_Rule) return Boolean is
   begin
      return Val.Single_Results.Is_Success (Rules.Evaluate (Rule, Is_Present'Access, Get_Value'Access));
   end Rule_Succeeds;

   function Rule_Fails (Rule : String_Args.Typed_Rule) return Boolean is
   begin
      return Val.Single_Results.Is_Failure (Rules.Evaluate (Rule, Is_Present'Access, Get_Value'Access));
   end Rule_Fails;

   ---------------------------------------------------------------------------
   --  Helper: build a small Value_Vector
   ---------------------------------------------------------------------------

   function Make_Vector (A, B : String_Type) return String_Args.Value_Vector is
      V : String_Args.Value_Vector;
   begin
      String_Args.Value_Vectors.Append (V, String_Types.To_UTF_8 (A));
      String_Args.Value_Vectors.Append (V, String_Types.To_UTF_8 (B));
      return V;
   end Make_Vector;

   function Make_Vector_3 (A, B, C : String_Type) return String_Args.Value_Vector is
      V : String_Args.Value_Vector;
   begin
      String_Args.Value_Vectors.Append (V, String_Types.To_UTF_8 (A));
      String_Args.Value_Vectors.Append (V, String_Types.To_UTF_8 (B));
      String_Args.Value_Vectors.Append (V, String_Types.To_UTF_8 (C));
      return V;
   end Make_Vector_3;

   ---------------------------------------------------------------------------
   --  Test Case: Package Shape (FUNC-CS-001, FUNC-CS-002)
   ---------------------------------------------------------------------------
   type Package_Shape_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Package_Shape_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Package_Shape_Test_Case);

   procedure Test_Package_Is_Full_Constrained_Package (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Derived_Argument_Type_Exists (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Derived_Option_Type_Exists (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Instantiations_Are_Independent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Package_Shape_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Package Shape Tests (FUNC-CS-001, FUNC-CS-002)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Package_Shape_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Package_Is_Full_Constrained_Package'Access,
          AUnit.Format ("Package is a full constrained package, not a thin wrapper")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derived_Argument_Type_Exists'Access,
          AUnit.Format ("String_Argument type derived from Arguments.Argument")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derived_Option_Type_Exists'Access, AUnit.Format ("String_Option type derived from Arguments.Option")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Instantiations_Are_Independent'Access,
          AUnit.Format ("Multiple generic instantiations are independent")));
   end Register_Tests;

   --  @relation(FUNC-CS-001)
   procedure Test_Package_Is_Full_Constrained_Package (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.1
      pragma Unreferenced (T);
      --  Create an argument and option to verify first-class allocation
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "filename");
      Opt : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "output");
   begin
      --  The handle must be non-null — confirming allocation happened
      Assert (Arg /= null, "Create_Argument must return non-null handle");
      Assert (Opt /= null, "Create_Option must return non-null handle");
      --  Has_Value reflects typed storage, not the base string store
      Assert (not String_Args.Has_Value (Arg), "Fresh argument has no typed value");
      Assert (not String_Args.Has_Value (Opt), "Fresh option has no typed value");
   end Test_Package_Is_Full_Constrained_Package;

   --  @relation(FUNC-CS-002)
   procedure Test_Derived_Argument_Type_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.2
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "source");
   begin
      --  The returned handle must be usable through the base Arguments API
      Assert (Aclida.CLI.Arguments.Get_Name (Arg) = "source", "Get_Name must return 'source'");
   end Test_Derived_Argument_Type_Exists;

   --  @relation(FUNC-CS-002)
   procedure Test_Derived_Option_Type_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.2
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "format", Short_Name => 'f');
   begin
      Assert (Aclida.CLI.Arguments.Get_Name (Opt) = "format", "Get_Name must return 'format'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'f', "Get_Short_Name must return 'f'");
   end Test_Derived_Option_Type_Exists;

   --  @relation(FUNC-CS-001)
   procedure Test_Multiple_Instantiations_Are_Independent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.1
      pragma Unreferenced (T);
      Arg1 : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "first");
      Arg2 : constant String_Args2.Argument_Access := String_Args2.Create_Argument (Name => "second");
   begin
      --  Each instantiation must produce independent handles
      Assert (Arg1 /= null, "First instantiation handle is non-null");
      Assert (Arg2 /= null, "Second instantiation handle is non-null");
   end Test_Multiple_Instantiations_Are_Independent;

   ---------------------------------------------------------------------------
   --  Test Case: Constructor Coverage (FUNC-CS-003)
   ---------------------------------------------------------------------------
   type Constructor_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constructor_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Constructor_Test_Case);

   procedure Test_Create_Argument_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Short_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Short_Name_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Constructor_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constructor Coverage Tests (FUNC-CS-003)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Constructor_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_No_Default'Access, AUnit.Format ("Create_Argument with name only")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_With_Metadata'Access, AUnit.Format ("Create_Argument carries full metadata")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create_Option with long name only")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Short_Name'Access, AUnit.Format ("Create_Option with long and short name")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Option_Short_Name_Only'Access, AUnit.Format ("Create_Option with short name only is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata'Access, AUnit.Format ("Create_Option carries full metadata fields")));
   end Register_Tests;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Argument_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "path");
   begin
      Assert (Arg /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Name (Arg) = "path", "Name must be 'path'");
      Assert (not String_Args.Has_Value (Arg), "No value before parsing");
      Assert (String_Args.Value_Count (Arg) = 0, "Value count must be 0");
   end Test_Create_Argument_No_Default;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Argument_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access :=
        String_Args.Create_Argument
          (Name                => "config",
           Description         => "Configuration file path",
           Is_Deprecated       => True,
           Deprecation_Message => "Use --settings instead",
           Group_ID            => "inputs",
           Category            => Input_Options_Cat'Access,
           Hidden              => False,
           Env_Name            => "APP_CONFIG",
           Env_Is_Explicit     => True,
           Sensitive           => False,
           Allow_Empty_Env     => False);
   begin
      Assert (Arg /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Name (Arg) = "config", "Name must be 'config'");
      Assert (Aclida.CLI.Arguments.Get_Description (Arg) = "Configuration file path", "Description must match");
   end Test_Create_Argument_With_Metadata;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "output");
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Name (Opt) = "output", "Long name must be 'output'");
      Assert (not String_Args.Has_Value (Opt), "No value before parsing");
   end Test_Create_Option_No_Default;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_With_Short_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output", Short_Name => 'o', Description => "Output file");
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'o', "Short name must be 'o'");
   end Test_Create_Option_With_Short_Name;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_Short_Name_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "", Short_Name => 'x');
   begin
      --  Pre-condition allows long name empty if short name is set
      Assert (Opt /= null, "Short-name-only option handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'x', "Short name must be 'x'");
   end Test_Create_Option_Short_Name_Only;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name           => "format",
           Short_Name          => 'F',
           Description         => "Output format",
           Is_Deprecated       => False,
           Deprecation_Message => "",
           Group_ID            => "output-group",
           Category            => Output_Options_Cat'Access,
           Hidden              => False,
           Inheritable         => True,
           Env_Name            => "APP_FORMAT",
           Env_Is_Explicit     => True,
           Sensitive           => False,
           Allow_Empty_Env     => False);
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Name (Opt) = "format", "Long name must be 'format'");
   end Test_Create_Option_With_Metadata;

   ---------------------------------------------------------------------------
   --  Test Case: Default Values And Multi-Value Storage (FUNC-CS-004)
   ---------------------------------------------------------------------------
   type Default_Value_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Default_Value_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Default_Value_Test_Case);

   procedure Test_Create_Argument_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Value_Count_With_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Value_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Values_Returns_All (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Keeps_Native_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Equals_Text_When_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multi_Value_Storage_After_Parse (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reset_Clears_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Option_Get_Values_Shows_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fresh_Env_Handle_Shows_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Other_Family_Handle_Holds_No_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Default_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Value_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ill_Formed_Value_Is_Replaced (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Typed_Constraint_Reads_Set_Environment_Variable (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Declared_Default_Is_Typed_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bare_Occurrence_Binds_No_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parsed_Bare_Occurrence_Binds_No_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Argument_Access_Raw_Value_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Default_Value_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Default Values And Multi-Value Storage Tests (FUNC-CS-004)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Default_Value_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Typed_Constraint_Reads_Set_Environment_Variable'Access,
          AUnit.Format ("Typed constraint reads a set environment variable (O-U5a-1)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Declared_Default_Is_Typed_Value'Access,
          AUnit.Format ("Declared default alone is the typed value (O-U5a-1, ADR-0043 D16h)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bare_Occurrence_Binds_No_Declared_Default'Access,
          AUnit.Format ("Bare occurrence without implicit value binds no default (ADR-0043 D16h)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Parsed_Bare_Occurrence_Binds_No_Declared_Default'Access,
          AUnit.Format ("Parsed bare occurrence without implicit value binds no default (ADR-0043 D16h)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Single_Default'Access, AUnit.Format ("Create_Argument with single default value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Argument_Default_Collection'Access,
          AUnit.Format ("Create_Argument with default value collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Single_Default'Access, AUnit.Format ("Create_Option with single default value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create_Option with default value collection")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Count_With_Single_Default'Access,
          AUnit.Format ("Value_Count returns 1 when single default is set")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Value_With_Default'Access, AUnit.Format ("Get_Value returns default string value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Values_Returns_All'Access, AUnit.Format ("Get_Values returns all stored values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Value_At_Index'Access, AUnit.Format ("Get_Value_At returns value at 1-based index")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multi_Value_Storage_After_Parse'Access,
          AUnit.Format ("Multiple Add_Value_From_String calls accumulate values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Reset_Clears_Typed_Values'Access, AUnit.Format ("Reset clears typed values and restores defaults")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Absent_Option_Get_Values_Shows_Default'Access,
          AUnit.Format ("Get_Values of an absent option shows its declared default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fresh_Env_Handle_Shows_Declared_Default'Access,
          AUnit.Format ("Get_Value of a fresh environment variable handle shows its declared default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Other_Family_Handle_Holds_No_Values'Access,
          AUnit.Format ("Typed accessors of a handle from another family hold no values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Default_Round_Trips'Access, AUnit.Format ("A non-ASCII default value round-trips exactly")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Value_Round_Trips'Access, AUnit.Format ("A non-ASCII argument value round-trips exactly")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ill_Formed_Value_Is_Replaced'Access,
          AUnit.Format ("An ill-formed UTF-8 argument value is stored with U+FFFD replacement")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Keeps_Native_Octets'Access,
          AUnit.Format ("Get_Raw_Value returns the native octets of a replaced value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Equals_Text_When_Well_Formed'Access,
          AUnit.Format ("Get_Raw_Value of a well-formed value is its text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Raw_Value_At_Index'Access, AUnit.Format ("Get_Raw_Value_At returns the raw value at each index")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Access_Raw_Value_Keeps_Octets'Access,
          AUnit.Format ("Argument-level Get_Raw_Value keeps the ingress octets")));
   end Register_Tests;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Argument_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "env", Default => "production");
   begin
      Assert (String_Args.Has_Value (Arg), "Argument with default must have a value");
      Assert (String_Args.Value_Count (Arg) = 1, "Value count must be 1");
      Assert (String_Args.Get_Value (Arg) = "production", "Default value must be 'production'");
   end Test_Create_Argument_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Defaults : constant String_Args.Value_Vector := Make_Vector (To_String_Type ("debug"), To_String_Type ("info"));
      Arg      : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "levels", Defaults => Defaults);
   begin
      Assert (String_Args.Has_Value (Arg), "Argument with defaults collection must have a value");
      Assert (String_Args.Value_Count (Arg) = 2, "Value count must be 2");
      Assert (String_Args.Get_Value_At (Arg, 1) = "debug", "First default must be 'debug'");
      Assert (String_Args.Get_Value_At (Arg, 2) = "info", "Second default must be 'info'");
   end Test_Create_Argument_Default_Collection;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Option_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "format", Default => "json");
   begin
      Assert (String_Args.Has_Value (Opt), "Option with default must have a value");
      Assert (String_Args.Get_Value (Opt) = "json", "Default value must be 'json'");
   end Test_Create_Option_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Defaults : constant String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
      Opt      : constant String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "formats", Defaults => Defaults);
   begin
      Assert (String_Args.Has_Value (Opt), "Option with defaults collection must have a value");
      Assert (String_Args.Value_Count (Opt) = 3, "Value count must be 3");
   end Test_Create_Option_Default_Collection;

   --  @relation(FUNC-CS-004)
   procedure Test_Value_Count_With_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "mode", Default => "normal");
   begin
      Assert (String_Args.Value_Count (Opt) = 1, "Value_Count must return 1 for single default");
   end Test_Value_Count_With_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Value_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "region", Default => "us-east-1");
   begin
      Assert (String_Args.Get_Value (Arg) = "us-east-1", "Get_Value must return the default 'us-east-1'");
   end Test_Get_Value_With_Default;

   --  The backend text of a UTF-8 literal: decoded, not converted octet by octet.
   function Text_Of (Octets : String) return String_Type is
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (Octets);
   begin
      Assert (Is_Ok (Decoded), "fixture must be well-formed UTF-8");
      return Get_Value (Decoded);
   end Text_Of;

   --  A non-ASCII default is stored as Stored_String and comes back octet for octet (A-T2-2).
   procedure Test_Non_ASCII_Default_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored default round trip)
      pragma Unreferenced (T);
      Cafe_UTF_8 : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg        : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "city", Default => String_Types.To_UTF_8 (Text_Of (Cafe_UTF_8)));
   begin
      Assert (String_Args.Get_Value (Arg) = Cafe_UTF_8, "a non-ASCII default must round-trip exactly");
      Assert (String_Args.Get_Value (Arg)'First = 1, "Get_Value must have lower bound 1");
   end Test_Non_ASCII_Default_Round_Trips;

   --  A non-ASCII value is stored and read back exactly (ADR-0045 section 4).
   procedure Test_Non_ASCII_Value_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored value round trip)
      pragma Unreferenced (T);
      Cafe_UTF_8 : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg        : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "city");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, Cafe_UTF_8);
      Assert (String_Args.Get_Value (Arg) = Cafe_UTF_8, "a non-ASCII value must round-trip exactly");
      Assert (String_Args.Get_Value_At (Arg, 1) = Cafe_UTF_8, "Get_Value_At must return the same octets");
   end Test_Non_ASCII_Value_Round_Trips;

   --  An ill-formed value is replaced, not rejected: each maximal ill-formed subpart becomes U+FFFD (A-T2-5).
   procedure Test_Ill_Formed_Value_Is_Replaced (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, seam replacement outside the argv path (O-U3-11)
      pragma Unreferenced (T);
      --  "caf" followed by a lone lead octet E9: a maximal ill-formed subpart of one octet.
      Bad      : constant String := "caf" & Character'Val (16#E9#);
      Input    : constant String_Type := To_String_Type (Bad);
      Octets   : constant String := To_UTF_8 (Input);
      Expected : constant String := Aclida.UTF_8.Substitution.To_Well_Formed (Octets);
      Arg      : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "city");
   begin
      --  The value is replaced, not rejected (ADR-0045 D3): the value is accepted and stored.
      declare
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Arg.all, Aclida.UTF_8.Substitution.To_Well_Formed (Bad), Bad, Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "the ingress value must be accepted");
      end;
      Assert
        (String_Args.Get_Value (Arg) = Expected,
         "the stored value must be the U+FFFD substitution of the input octets");
      --  On the standard backend the input octets are the bytes of Bad, so the exact result is known.
      if Octets = Bad then
         Assert
           (String_Args.Get_Value (Arg)
            = "caf" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#),
            "the ill-formed E9 must become one U+FFFD");
      end if;
   end Test_Ill_Formed_Value_Is_Replaced;

   --  The argument-level raw value (Aclida.CLI.Arguments.Get_Raw_Value on an Argument_Access) keeps the
   --  octets the ingress received, byte for byte (ADR-0045 section 4).
   procedure Test_Argument_Access_Raw_Value_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Bad     : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Input   : constant String_Type := To_String_Type (Bad);
      Octets  : constant String := To_UTF_8 (Input);
      Handle  : constant Aclida.CLI.Arguments.Argument_Access := new Aclida.CLI.Arguments.Argument;
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Handle.all, Aclida.UTF_8.Substitution.To_Well_Formed (Bad), Bad, Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "the ingress value must be accepted");
      Assert
        (Aclida.CLI.Arguments.Get_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Octets),
         "the text must be the U+FFFD substitution of the native octets");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Handle) = Octets,
         "Get_Raw_Value on an Argument_Access must return the native octets");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Handle)'First = 1, "Get_Raw_Value must have lower bound 1");
      declare
         Str_Handle : constant Aclida.CLI.Arguments.Argument_Access := String_Args.Create_Argument (Name => "name");
      begin
         --  A string handle: the argument-level raw is the octets received, the same as its instance.
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Str_Handle.all, Aclida.UTF_8.Substitution.To_Well_Formed (Bad), Bad, Outcome);
         Assert
           (Aclida.CLI.Arguments.Get_Raw_Value (Str_Handle) = Octets,
            "a string handle's argument-level raw must be the octets received");
         Assert
           (Aclida.CLI.Arguments.Get_Raw_Value (Str_Handle) = String_Args.Get_Raw_Value (Str_Handle),
            "a string handle's argument-level raw must equal its instance raw");
      end;
   end Test_Argument_Access_Raw_Value_Keeps_Octets;

   --  The native octets of a replaced value are kept exactly (ADR-0045 section 4, Get_Raw_Value).
   procedure Test_Raw_Value_Keeps_Native_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      --  "caf" followed by a lone lead octet E9, then ".txt": the octets of argv (63 61 66 E9 2E 74 78 74).
      Bad      : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Input    : constant String_Type := To_String_Type (Bad);
      Octets   : constant String := To_UTF_8 (Input);
      Arg      : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "file");
      Replaced : constant String :=
        "caf" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & ".txt";
   begin
      declare
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Arg.all, Aclida.UTF_8.Substitution.To_Well_Formed (Bad), Bad, Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "the ingress value must be accepted");
      end;
      Assert
        (String_Args.Get_Value (Arg) = Aclida.UTF_8.Substitution.To_Well_Formed (Octets),
         "the text must be the U+FFFD substitution of the native octets");
      Assert (String_Args.Get_Raw_Value (Arg) = Octets, "Get_Raw_Value must return the native octets");
      Assert (String_Args.Get_Raw_Value (Arg)'First = 1, "Get_Raw_Value must have lower bound 1");
      Assert (String_Args.Get_Raw_Value_At (Arg, 1) = Octets, "Get_Raw_Value_At must return the native octets");
      --  On the standard backend the input octets are the bytes of Bad, so the exact octets are known
      --  (a wide backend decodes the E9 of To_String_Type as U+00E9, so nothing is replaced there).
      if Octets = Bad then
         Assert (String_Args.Get_Value (Arg) = Replaced, "the ill-formed E9 must become one U+FFFD");
         Assert
           (String_Args.Get_Raw_Value (Arg) = "caf" & Character'Val (16#E9#) & ".txt",
            "the raw value must keep the lone E9 octet");
      end if;
   end Test_Raw_Value_Keeps_Native_Octets;

   --  A well-formed value has no replacement, so its raw value is its text (ADR-0045 section 4).
   procedure Test_Raw_Value_Equals_Text_When_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Cafe_UTF_8 : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg        : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "city");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, Cafe_UTF_8);
      Assert (String_Args.Get_Raw_Value (Arg) = Cafe_UTF_8, "a well-formed value's raw value is its text");
      Assert (String_Args.Get_Raw_Value (Arg)'First = 1, "Get_Raw_Value must have lower bound 1");
   end Test_Raw_Value_Equals_Text_When_Well_Formed;

   --  Get_Raw_Value_At returns the raw value of each position of a multi-value argument.
   procedure Test_Raw_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Bad : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "tags");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, "alpha");
      declare
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Arg.all, Aclida.UTF_8.Substitution.To_Well_Formed (Bad), Bad, Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "the ingress value must be accepted");
      end;
      Aclida_Value_Support.Add_Accepted (Arg.all, "gamma");
      Assert (String_Args.Get_Raw_Value_At (Arg, 1) = "alpha", "Index 1 raw value must be 'alpha'");
      Assert (String_Args.Get_Raw_Value_At (Arg, 3) = "gamma", "Index 3 raw value must be 'gamma'");
      Assert
        (String_Args.Get_Raw_Value_At (Arg, 2) = To_UTF_8 (To_String_Type (Bad)),
         "Index 2 raw value must be the native octets the backend received");
   end Test_Raw_Value_At_Index;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Values_Returns_All (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "item");
   begin
      --  No values yet — empty vector
      declare
         V : constant String_Args.Value_Vector := String_Args.Get_Values (Arg);
      begin
         Assert (String_Args.Value_Vectors.Length (V) = 0, "Get_Values on fresh argument must return empty vector");
      end;
      --  Add a value through the base Add_Value_From_String
      Aclida_Value_Support.Add_Accepted (Arg.all, "alpha");
      declare
         V : constant String_Args.Value_Vector := String_Args.Get_Values (Arg);
      begin
         Assert
           (String_Args.Value_Vectors.Length (V) = 1, "Get_Values must return vector with one element after parse");
         Assert (String_Args.Value_Vectors.Element (V, 1) = "alpha", "The element must be 'alpha'");
      end;
   end Test_Get_Values_Returns_All;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "tags");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, "alpha");
      Aclida_Value_Support.Add_Accepted (Arg.all, "beta");
      Aclida_Value_Support.Add_Accepted (Arg.all, "gamma");

      Assert (String_Args.Get_Value_At (Arg, 1) = "alpha", "Index 1 must be 'alpha'");
      Assert (String_Args.Get_Value_At (Arg, 2) = "beta", "Index 2 must be 'beta'");
      Assert (String_Args.Get_Value_At (Arg, 3) = "gamma", "Index 3 must be 'gamma'");
   end Test_Get_Value_At_Index;

   --  @relation(FUNC-CS-004)
   procedure Test_Multi_Value_Storage_After_Parse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "files");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, "a.txt");
      Aclida_Value_Support.Add_Accepted (Arg.all, "b.txt");

      Assert (String_Args.Value_Count (Arg) = 2, "Must store 2 values");
      Assert (String_Args.Has_Value (Arg), "Has_Value must be True");
   end Test_Multi_Value_Storage_After_Parse;

   --  @relation(FUNC-CS-004)
   procedure Test_Reset_Clears_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "env", Default => "staging");
   begin
      --  Default is present before reset
      Assert (String_Args.Has_Value (Arg), "Should have default before reset");
      Aclida.CLI.Arguments.Reset (Arg.all);
      --  After reset, default-backed arguments still report Has_Value
      Assert (String_Args.Has_Value (Arg), "Has_Value must remain True after reset when default is configured");
   end Test_Reset_Clears_Typed_Values;

   --  An absent option (no occurrence) shows its declared default through
   --  Get_Values, as Has_Value and Value_Count already do (ADR-0043 D16h).
   --  @relation(FUNC-CS-004)
   procedure Test_Absent_Option_Get_Values_Shows_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4 llr_4_handler_captured_arg_access.2
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "opt", Default => "d");
   begin
      declare
         V : constant String_Args.Value_Vector := String_Args.Get_Values (Opt);
      begin
         Assert (String_Args.Value_Vectors.Length (V) = 1, "Get_Values of an absent option must show its default");
         Assert (String_Args.Value_Vectors.Element (V, 1) = "d", "The shown value must be 'd'");
      end;
   end Test_Absent_Option_Get_Values_Shows_Default;

   --  A freshly constructed environment-variable handle, with no environment
   --  lookup performed, shows its declared default through Get_Value and
   --  Get_Values (ADR-0043 D16h).
   --  @relation(FUNC-CS-004)
   procedure Test_Fresh_Env_Handle_Shows_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4 llr_4_handler_captured_arg_access.2
      pragma Unreferenced (T);
      Env : constant String_Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => "APP_LEVEL", Default => "d");
   begin
      Assert (String_Args.Get_Value (Env) = "d", "Get_Value of a fresh env handle must be 'd'");
      Assert
        (String_Args.Value_Vectors.Length (String_Args.Get_Values (Env)) = 1,
         "Get_Values of a fresh env handle must show its default");
   end Test_Fresh_Env_Handle_Shows_Declared_Default;

   --  A handle of another family (a flag) holds no string values, so every
   --  typed accessor answers "none" instead of reading a string store.
   --  @relation(FUNC-CS-004)
   procedure Test_Other_Family_Handle_Holds_No_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Flag : constant String_Args.Argument_Access :=
        Aclida.CLI.Arguments.To_Argument_Access (Aclida.CLI.Arguments.New_Flag (Long_Name => "verbose"));
   begin
      Assert (not String_Args.Has_Value (Flag), "A flag handle must report no string value");
      Assert (String_Args.Value_Count (Flag) = 0, "A flag handle must count no string values");
      Assert
        (String_Args.Value_Vectors.Is_Empty (String_Args.Get_Values (Flag)),
         "A flag handle must return an empty string vector");
   end Test_Other_Family_Handle_Holds_No_Values;

   ---------------------------------------------------------------------------
   --  Test Case: Built-In Validation Predicates (FUNC-CS-005)
   ---------------------------------------------------------------------------
   type Builtin_Validation_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Builtin_Validation_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Builtin_Validation_Test_Case);

   procedure Test_Length_At_Least_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_At_Least_Rejects_Short (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_At_Most_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_At_Most_Rejects_Long (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_In_Range_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_In_Range_Rejects_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Counts_Code_Points_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Counts_Code_Points_At_Most (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Counts_Code_Points_At_Least (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Max_Length_Validator_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Min_Length_Validator_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Counts_Supplementary_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Length_In_Range_Requires_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Length_Greater_Than_Requires_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Length_In_Range_Requires_Supplementary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Characters_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Character_Set_Message_Shows_Whole_Characters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Non_Empty_Rejects_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Values_Accepts_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Values_Rejects_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Values_Accepts_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Values_Rejects_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Distinguishes_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Characters_Distinguishes_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alphabetic_Helper_Default_Is_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alphanumeric_Helper_Case_Sensitive_Is_Lowercase_Plus_Digits
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Characters_Rejects_Forbidden (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Values_Error_Displays_Allowed_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Error_Displays_Allowed_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name_With_Extras
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Characters_Error_Displays_Forbidden_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Accepts_Correct (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Accepts_Correct (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Longer_Than_Value_Rejects (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Non_ASCII_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Longer_Than_Value_Rejects (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Numeric_Lone_Blank_At_Top_Image (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Numeric_Blank_Digit_At_Top_Image (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Non_ASCII_Rejects_Inner (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Mixed_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Suffix_Mixed_Rejects_Wrong_Last (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Prefix_Ascii_On_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Substring_Accepts_Containing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Substring_Rejects_Missing (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Builtin_Validation_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Built-In String Validation Tests (FUNC-CS-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Builtin_Validation_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_At_Least_Accepts_Valid'Access, AUnit.Format ("Length_At_Least: accepts value meeting minimum")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Length_At_Least_Rejects_Short'Access, AUnit.Format ("Length_At_Least: rejects value below minimum")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Length_At_Most_Accepts_Valid'Access, AUnit.Format ("Length_At_Most: accepts value within maximum")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_At_Most_Rejects_Long'Access, AUnit.Format ("Length_At_Most: rejects value exceeding maximum")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Length_In_Range_Accepts_Valid'Access, AUnit.Format ("Length_In_Range: accepts value in range")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_In_Range_Rejects_Out_Of_Range'Access,
          AUnit.Format ("Length_In_Range: rejects value outside range")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_Counts_Code_Points_In_Range'Access,
          AUnit.Format ("KI-046 H: Length_In_Range counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_Counts_Code_Points_At_Most'Access, AUnit.Format ("KI-046 H: Length_At_Most counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_Counts_Code_Points_At_Least'Access,
          AUnit.Format ("KI-046 H: Length_At_Least counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Max_Length_Validator_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: Max_Length validator counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Min_Length_Validator_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: Min_Length validator counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Length_Counts_Supplementary_In_Range'Access,
          AUnit.Format ("KI-046 H: Length_In_Range counts U+1F600 as one code point")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Length_In_Range_Requires_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: When_Length_In_Range_Requires counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Length_Greater_Than_Requires_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: When_Length_Greater_Than_Requires counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Length_In_Range_Requires_Supplementary'Access,
          AUnit.Format ("KI-046 H: When_Length_In_Range_Requires counts U+1F600 as one code point")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: Allow_Only_Characters compares code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Characters_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: Forbid_Characters compares code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Character_Set_Message_Shows_Whole_Characters'Access,
          AUnit.Format ("KI-046 H: character-set messages show whole characters")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Require_Non_Empty_Rejects_Empty'Access, AUnit.Format ("Require_Non_Empty: rejects empty string")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Allow_Values_Accepts_Member'Access, AUnit.Format ("Allow_Values: accepts allowed member")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Allow_Values_Rejects_Non_Member'Access, AUnit.Format ("Allow_Values: rejects non-member")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Values_Accepts_Non_Member'Access, AUnit.Format ("Forbid_Values: accepts non-forbidden value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Forbid_Values_Rejects_Member'Access, AUnit.Format ("Forbid_Values: rejects forbidden value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Accepts_Valid'Access,
          AUnit.Format ("Allow_Only_Characters: accepts value with only allowed characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Rejects_Invalid'Access,
          AUnit.Format ("Allow_Only_Characters: rejects value with disallowed character")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Distinguishes_Code_Points'Access,
          AUnit.Format ("Allow_Only_Characters: the allowed set holds code points, not lead octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Characters_Distinguishes_Code_Points'Access,
          AUnit.Format ("Forbid_Characters: the forbidden set holds code points, not lead octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Multibyte_Description_Intact'Access, AUnit.Format ("Long multibyte description comes out intact")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alphabetic_Helper_Default_Is_Case_Insensitive'Access,
          AUnit.Format ("Alphabetic_Characters helper returns both cases by default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alphanumeric_Helper_Case_Sensitive_Is_Lowercase_Plus_Digits'Access,
          AUnit.Format ("Alphanumeric_Characters helper returns lowercase plus digits in case-sensitive mode")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Characters_Accepts_Valid'Access,
          AUnit.Format ("Forbid_Characters: accepts value without forbidden characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Characters_Rejects_Forbidden'Access,
          AUnit.Format ("Forbid_Characters: rejects value containing forbidden character")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Values_Error_Displays_Allowed_Set'Access,
          AUnit.Format ("Allow_Values: error text lists actual allowed values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Error_Displays_Allowed_Set'Access,
          AUnit.Format ("Allow_Only_Characters: error text lists actual allowed characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name'Access,
          AUnit.Format ("Allow_Only_Characters: error text uses semantic name for recognized character sets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name_With_Extras'Access,
          AUnit.Format ("Allow_Only_Characters: error text combines semantic names with extra literal characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Forbid_Characters_Error_Displays_Forbidden_Set'Access,
          AUnit.Format ("Forbid_Characters: error text lists actual forbidden characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Accepts_Correct'Access,
          AUnit.Format ("Require_Prefix: accepts value with required prefix")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Rejects_Wrong'Access,
          AUnit.Format ("Require_Prefix: rejects value missing required prefix")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Accepts_Correct'Access,
          AUnit.Format ("Require_Suffix: accepts value with required suffix")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Rejects_Wrong'Access,
          AUnit.Format ("Require_Suffix: rejects value missing required suffix")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Non_ASCII_Accepts'Access,
          AUnit.Format ("Require_Prefix: non-ASCII prefix matches octet by octet")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Non_ASCII_Accepts'Access,
          AUnit.Format ("Require_Suffix: non-ASCII suffix at the end is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Non_ASCII_Rejects_Inner'Access,
          AUnit.Format ("Require_Suffix: non-ASCII suffix found inside the value is rejected")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Mixed_Accepts'Access,
          AUnit.Format ("Require_Prefix: multi-octet prefix on a mixed value is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Mixed_Rejects_Wrong_Last'Access,
          AUnit.Format ("Require_Suffix: mixed value with another last character is rejected")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Full_Match_Accepts'Access,
          AUnit.Format ("Require_Suffix: value equal to the suffix is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Longer_Than_Value_Rejects'Access,
          AUnit.Format ("Require_Suffix: suffix longer than the value is rejected")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Suffix_Non_ASCII_Full_Match_Accepts'Access,
          AUnit.Format ("Require_Suffix: non-ASCII value equal to the suffix is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Full_Match_Accepts'Access,
          AUnit.Format ("Require_Prefix: value equal to the prefix is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Longer_Than_Value_Rejects'Access,
          AUnit.Format ("Require_Prefix: prefix longer than the value is rejected")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Numeric_Lone_Blank_At_Top_Image'Access,
          AUnit.Format ("Numeric image: lone blank at Positive'Last trims to empty")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Numeric_Blank_Digit_At_Top_Image'Access,
          AUnit.Format ("Numeric image: blank then digit at the top indices trims to the digit")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Prefix_Ascii_On_Non_ASCII_Accepts'Access,
          AUnit.Format ("Require_Prefix: ASCII prefix on a non-ASCII value is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Substring_Accepts_Containing'Access,
          AUnit.Format ("Require_Substring: accepts value containing substring")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Substring_Rejects_Missing'Access,
          AUnit.Format ("Require_Substring: rejects value missing substring")));
   end Register_Tests;

   --  Helper: run Validate and report whether it returns a failure
   function Validation_Fails (Arg : String_Args.Argument_Access) return Boolean is
      Result : constant Validation_Result := Aclida.CLI.Arguments.Validate (Arg);
   begin
      return Validation_Results.Is_Failure (Result);
   end Validation_Fails;

   function Validation_Error_Message (Arg : String_Args.Argument_Access) return String is
      Result : constant Validation_Result := Aclida.CLI.Arguments.Validate (Arg);
   begin
      if Validation_Results.Is_Failure (Result) then
         return (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)));
      end if;
      return "";
   end Validation_Error_Message;

   function Contains (Source : String; Fragment : String) return Boolean is
   begin
      if Fragment'Length = 0 then
         return True;
      end if;

      if Source'Length < Fragment'Length then
         return False;
      end if;

      for I in Source'First .. Source'Last - Fragment'Length + 1 loop
         if Source (I .. I + Fragment'Length - 1) = Fragment then
            return True;
         end if;
      end loop;

      return False;
   end Contains;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Least_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "username");
   begin
      String_Args.Length_At_Least (Arg, 3);
      Aclida_Value_Support.Add_Accepted (Arg.all, "alice");
      Assert (not Validation_Fails (Arg), "Value 'alice' (5 chars) must pass Length_At_Least(3)");
   end Test_Length_At_Least_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Least_Rejects_Short (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "username");
   begin
      String_Args.Length_At_Least (Arg, 5);
      Aclida_Value_Support.Add_Accepted (Arg.all, "al");
      Assert (Validation_Fails (Arg), "Value 'al' (2 chars) must fail Length_At_Least(5)");
   end Test_Length_At_Least_Rejects_Short;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Most_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "tag");
   begin
      String_Args.Length_At_Most (Arg, 8);
      Aclida_Value_Support.Add_Accepted (Arg.all, "short");
      Assert (not Validation_Fails (Arg), "Value 'short' (5 chars) must pass Length_At_Most(8)");
   end Test_Length_At_Most_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Most_Rejects_Long (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "tag");
   begin
      String_Args.Length_At_Most (Arg, 4);
      Aclida_Value_Support.Add_Accepted (Arg.all, "toolong");
      Assert (Validation_Fails (Arg), "Value 'toolong' (7 chars) must fail Length_At_Most(4)");
   end Test_Length_At_Most_Rejects_Long;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_In_Range_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "password");
   begin
      String_Args.Length_In_Range (Arg, Min => 8, Max => 32);
      Aclida_Value_Support.Add_Accepted (Arg.all, "mysecret");
      Assert (not Validation_Fails (Arg), "Value 'mysecret' (8 chars) must pass Length_In_Range(8, 32)");
   end Test_Length_In_Range_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_In_Range_Rejects_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "password");
   begin
      String_Args.Length_In_Range (Arg, Min => 8, Max => 32);
      Aclida_Value_Support.Add_Accepted (Arg.all, "short");
      Assert (Validation_Fails (Arg), "Value 'short' (5 chars) must fail Length_In_Range(8, 32)");
   end Test_Length_In_Range_Rejects_Out_Of_Range;

   --  "été" (U+00E9 = C3 A9): 3 code points, 5 bytes on standard. Decoded
   --  with From_UTF_8, so every back end carries the same value (KI-046 H).
   function Ete return String_Type is
      Raw     : constant String :=
        Character'Val (16#C3#) & Character'Val (16#A9#) & "t" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: été must decode on every back end");
      return String_Types.Get_Value (Decoded);
   end Ete;

   --  Length bounds count code points, not storage units (KI-046 H,
   --  2026-11-18): 'été' has 3 code points on every back end.
   --  @relation(FUNC-CS-005)
   procedure Test_Length_Counts_Code_Points_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Length_In_Range (Arg, Min => 3, Max => 3);
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Ete));
      Assert
        (not Validation_Fails (Arg),
         "KI-046 H: 'été' (3 code points) must pass Length_In_Range(3, 3) on every back end");
   end Test_Length_Counts_Code_Points_In_Range;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_Counts_Code_Points_At_Most (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Length_At_Most (Arg, 3);
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Ete));
      Assert (not Validation_Fails (Arg), "KI-046 H: 'été' (3 code points) must pass Length_At_Most(3)");
   end Test_Length_Counts_Code_Points_At_Most;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_Counts_Code_Points_At_Least (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Length_At_Least (Arg, 4);
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Ete));
      Assert (Validation_Fails (Arg), "KI-046 H: 'été' (3 code points) must fail Length_At_Least(4)");
   end Test_Length_Counts_Code_Points_At_Least;

   --  The built-in Max_Length and Min_Length validators use the same unit
   --  (llr_10_constrained_strings.5 defines the length predicates).
   procedure Test_Max_Length_Validator_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.CLI.Validation.Single_Results.Is_Success (Aclida.CLI.Validation.Max_Length (To_UTF_8 (Ete), 3)),
         "KI-046 H: 'été' (3 code points) must pass Max_Length(3) on every back end");
      Assert
        (not Aclida.CLI.Validation.Single_Results.Is_Success (Aclida.CLI.Validation.Max_Length (To_UTF_8 (Ete), 2)),
         "KI-046 H: 'été' (3 code points) must fail Max_Length(2)");
   end Test_Max_Length_Validator_Counts_Code_Points;

   procedure Test_Min_Length_Validator_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.CLI.Validation.Single_Results.Is_Success (Aclida.CLI.Validation.Min_Length (To_UTF_8 (Ete), 3)),
         "KI-046 H: 'été' (3 code points) must pass Min_Length(3) on every back end");
      Assert
        (not Aclida.CLI.Validation.Single_Results.Is_Success (Aclida.CLI.Validation.Min_Length (To_UTF_8 (Ete), 4)),
         "KI-046 H: 'été' (3 code points) must fail Min_Length(4)");
   end Test_Min_Length_Validator_Counts_Code_Points;

   --  U+1F600 (F0 9F 98 80): 1 code point, 4 bytes on standard, 2 UTF-16 units
   --  on wide_string (KI-046 H).
   function Smile return String_Type is
      Raw     : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: U+1F600 must decode on every back end");
      return String_Types.Get_Value (Decoded);
   end Smile;

   --  The relationship tests evaluate their rule with this presence callback:
   --  only Rel_Option is present, the requirement argument is absent.
   Rel_Option : String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");

   function Rel_Present (Argument_Ref : Aclida.CLI.Arguments.Argument_Access) return Boolean is
   begin
      return Argument_Ref = Rel_Option;
   end Rel_Present;

   --  True when a When_Length_In_Range_Requires rule over Value succeeds with
   --  its requirement absent: the rule is not triggered.
   function In_Range_Requires_Succeeds (Value : String_Type; Min : Positive; Max : Positive) return Boolean is
      Extra : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "extra");
   begin
      Rel_Option := String_Args.Create_Argument (Name => "word");
      Aclida_Value_Support.Add_Accepted (Rel_Option.all, To_UTF_8 (Value));
      return
        Aclida.CLI.Validation.Single_Results.Is_Success
          (Aclida.CLI.Validation.Typed_Rules.Evaluate
             (String_Args.When_Length_In_Range_Requires (Rel_Option, Min, Max, [Extra]), Rel_Present'Access));
   end In_Range_Requires_Succeeds;

   --  The same for When_Length_Greater_Than_Requires.
   function Greater_Than_Requires_Succeeds (Value : String_Type; Threshold : Positive) return Boolean is
      Extra : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "extra");
   begin
      Rel_Option := String_Args.Create_Argument (Name => "word");
      Aclida_Value_Support.Add_Accepted (Rel_Option.all, To_UTF_8 (Value));
      return
        Aclida.CLI.Validation.Single_Results.Is_Success
          (Aclida.CLI.Validation.Typed_Rules.Evaluate
             (String_Args.When_Length_Greater_Than_Requires (Rel_Option, Threshold, [Extra]), Rel_Present'Access));
   end Greater_Than_Requires_Succeeds;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_Counts_Supplementary_In_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "emoji");
   begin
      String_Args.Length_In_Range (Arg, Min => 1, Max => 1);
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Smile));
      Assert
        (not Validation_Fails (Arg),
         "KI-046 H: U+1F600 (1 code point, 4 bytes, 2 UTF-16 units) must pass Length_In_Range(1, 1)");
   end Test_Length_Counts_Supplementary_In_Range;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Length_In_Range_Requires_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
   begin
      Assert
        (not In_Range_Requires_Succeeds (Ete, 3, 3),
         "KI-046 H: 'été' (3 code points) is in 3 .. 3, so the absent requirement must fail");
      Assert
        (In_Range_Requires_Succeeds (To_String_Type ("ab"), 3, 3),
         "KI-046 H: 'ab' (2 code points) is not in 3 .. 3, so the rule is not triggered");
   end Test_When_Length_In_Range_Requires_Counts_Code_Points;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Length_Greater_Than_Requires_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
   begin
      Assert
        (Greater_Than_Requires_Succeeds (Ete, 3),
         "KI-046 H: 'été' (3 code points) is not greater than 3, so the rule is not triggered");
      Assert
        (not Greater_Than_Requires_Succeeds (To_String_Type ("abcd"), 3),
         "KI-046 H: 'abcd' (4 code points) is greater than 3, so the absent requirement must fail");
   end Test_When_Length_Greater_Than_Requires_Counts_Code_Points;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Length_In_Range_Requires_Supplementary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
   begin
      Assert
        (not In_Range_Requires_Succeeds (Smile, 1, 1),
         "KI-046 H: U+1F600 (1 code point) is in 1 .. 1, so the absent requirement must fail");
   end Test_When_Length_In_Range_Requires_Supplementary;

   --  A value built from UTF-8 bytes, so every back end carries the same
   --  code points (KI-046 H).
   function Value_From_Bytes (Raw : String) return String_Type is
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: the bytes must decode on every back end");
      return String_Types.Get_Value (Decoded);
   end Value_From_Bytes;

   --  U+00E9 (C3 A9), U+00E0 (C3 A0), U+00E1 (C3 A1), U+00A1 (C2 A1).  On
   --  standard these share lead and continuation bytes, so a byte-wise set
   --  test confuses them.
   function E_Acute return String_Type
   is (Value_From_Bytes ([Character'Val (16#C3#), Character'Val (16#A9#)]));

   function A_Grave return String_Type
   is (Value_From_Bytes ([Character'Val (16#C3#), Character'Val (16#A0#)]));

   function A_Acute return String_Type
   is (Value_From_Bytes ([Character'Val (16#C3#), Character'Val (16#A1#)]));

   function Inverted_Bang return String_Type
   is (Value_From_Bytes ([Character'Val (16#C2#), Character'Val (16#A1#)]));

   --  Each check builds its own argument: one set, one value, one verdict.
   function Allow_Only_Fails (Allowed, Value : String_Type) return Boolean is
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Allow_Only_Characters (Arg, String_Types.To_UTF_8 (Allowed));
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Value));
      return Validation_Fails (Arg);
   end Allow_Only_Fails;

   function Forbid_Fails (Forbidden, Value : String_Type) return Boolean is
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Forbid_Characters (Arg, String_Types.To_UTF_8 (Forbidden));
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (Value));
      return Validation_Fails (Arg);
   end Forbid_Fails;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      --  The set holds U+00E9 and U+00A1; U+00E1 is neither, though its two
      --  standard bytes (C3, A1) come one from each member.
      Set : constant String_Type := E_Acute & Inverted_Bang;
   begin
      Assert (not Allow_Only_Fails (Set, E_Acute), "KI-046 H: U+00E9 is in the allowed set");
      Assert (not Allow_Only_Fails (Set, Inverted_Bang & E_Acute), "KI-046 H: U+00A1 U+00E9 are in the allowed set");
      Assert (Allow_Only_Fails (Set, A_Acute), "KI-046 H: U+00E1 is not in the allowed set");
      Assert (Allow_Only_Fails (Set, A_Grave), "KI-046 H: U+00E0 is not in the allowed set");
      Assert (Allow_Only_Fails (Set, Smile), "KI-046 H: U+1F600 is not in the allowed set");
   end Test_Allow_Only_Characters_Counts_Code_Points;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
   begin
      --  U+00E0 shares its lead byte with the forbidden U+00E9: it must pass.
      Assert (not Forbid_Fails (E_Acute, A_Grave), "KI-046 H: U+00E0 is not forbidden when only U+00E9 is");
      Assert (Forbid_Fails (E_Acute, E_Acute), "KI-046 H: U+00E9 is forbidden");
      Assert
        (Forbid_Fails (E_Acute, To_String_Type ("a") & E_Acute), "KI-046 H: U+00E9 is forbidden in a longer value");
      Assert (Forbid_Fails (Smile, To_String_Type ("a") & Smile), "KI-046 H: U+1F600 is forbidden in a longer value");
      Assert (not Forbid_Fails (Smile, E_Acute), "KI-046 H: U+00E9 is not forbidden when only U+1F600 is");
   end Test_Forbid_Characters_Counts_Code_Points;

   --  @relation(FUNC-CS-005)
   procedure Test_Character_Set_Message_Shows_Whole_Characters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Allow_Only_Characters (Arg, String_Types.To_UTF_8 (E_Acute & Smile));
      Aclida_Value_Support.Add_Accepted (Arg.all, To_UTF_8 (A_Grave));
      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert
           (Contains (Message, "'" & String_Types.To_UTF_8 (A_Grave) & "'"),
            "KI-046 H: the message names the rejected U+00E0 as one character: " & Message);
         Assert
           (Contains (Message, "'" & String_Types.To_UTF_8 (E_Acute) & "'"),
            "KI-046 H: the message lists the allowed U+00E9 as one character: " & Message);
         Assert
           (Contains (Message, "'" & String_Types.To_UTF_8 (Smile) & "'"),
            "KI-046 H: the message lists the allowed U+1F600 as one character: " & Message);
      end;
   end Test_Character_Set_Message_Shows_Whole_Characters;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Non_Empty_Rejects_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "name");
   begin
      String_Args.Require_Non_Empty (Arg);
      Aclida_Value_Support.Add_Accepted (Arg.all, "");
      Assert (Validation_Fails (Arg), "Empty string must fail Require_Non_Empty");
   end Test_Require_Non_Empty_Rejects_Empty;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Accepts_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "format");
      Allowed : constant String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida_Value_Support.Add_Accepted (Arg.all, "json");
      Assert (not Validation_Fails (Arg), "'json' must pass Allow_Values ([json, yaml, toml])");
   end Test_Allow_Values_Accepts_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Rejects_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "format");
      Allowed : constant String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida_Value_Support.Add_Accepted (Arg.all, "xml");
      Assert (Validation_Fails (Arg), "'xml' must fail Allow_Values ([json, yaml, toml])");
   end Test_Allow_Values_Rejects_Non_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Values_Accepts_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg       : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "env");
      Forbidden : constant String_Args.Value_Vector :=
        Make_Vector (To_String_Type ("prod"), To_String_Type ("production"));
   begin
      String_Args.Forbid_Values (Arg, Forbidden);
      Aclida_Value_Support.Add_Accepted (Arg.all, "staging");
      Assert (not Validation_Fails (Arg), "'staging' must pass Forbid_Values ([prod, production])");
   end Test_Forbid_Values_Accepts_Non_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Values_Rejects_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg       : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "env");
      Forbidden : constant String_Args.Value_Vector :=
        Make_Vector (To_String_Type ("prod"), To_String_Type ("production"));
   begin
      String_Args.Forbid_Values (Arg, Forbidden);
      Aclida_Value_Support.Add_Accepted (Arg.all, "prod");
      Assert (Validation_Fails (Arg), "'prod' must fail Forbid_Values ([prod, production])");
   end Test_Forbid_Values_Rejects_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "slug");
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => "abcdefghijklmnopqrstuvwxyz-");
      Aclida_Value_Support.Add_Accepted (Arg.all, "my-service");
      Assert (not Validation_Fails (Arg), "'my-service' must pass Allow_Only_Characters (lowercase + '-')");
   end Test_Allow_Only_Characters_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "slug");
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => "abcdefghijklmnopqrstuvwxyz-");
      Aclida_Value_Support.Add_Accepted (Arg.all, "My_Service");
      Assert (Validation_Fails (Arg), "'My_Service' (uppercase + underscore) must fail Allow_Only_Characters");
   end Test_Allow_Only_Characters_Rejects_Invalid;

   procedure Test_Allow_Only_Characters_Distinguishes_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: code-point regression of the allowed character set only (llr_10_constrained_strings.5 subset)
      --  U+00E9 (C3 A9) and U+00E8 (C3 A8) share their lead octet: the allowed set holds code points.
      pragma Unreferenced (T);
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      E_Grave : constant String := Character'Val (16#C3#) & Character'Val (16#A8#);
      Acute   : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
      Grave   : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "letter");
   begin
      String_Args.Allow_Only_Characters (Acute, Allowed_Characters => E_Acute);
      Aclida_Value_Support.Add_Accepted (Acute.all, E_Acute);
      Assert (not Validation_Fails (Acute), "the allowed set holding e-acute must accept e-acute");

      String_Args.Allow_Only_Characters (Grave, Allowed_Characters => E_Acute);
      Aclida_Value_Support.Add_Accepted (Grave.all, E_Grave);
      Assert (Validation_Fails (Grave), "the allowed set holding only e-acute must reject e-grave");
   end Test_Allow_Only_Characters_Distinguishes_Code_Points;

   procedure Test_Forbid_Characters_Distinguishes_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: code-point regression of the forbidden character set only (llr_10_constrained_strings.5 subset)
      --  The forbidden set is compared per code point: forbidding e-acute leaves e-grave allowed.
      pragma Unreferenced (T);
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      E_Grave : constant String := Character'Val (16#C3#) & Character'Val (16#A8#);
      Grave   : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "letter");
      Acute   : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "word");
   begin
      String_Args.Forbid_Characters (Grave, Forbidden_Characters => E_Acute);
      Aclida_Value_Support.Add_Accepted (Grave.all, E_Grave);
      Assert (not Validation_Fails (Grave), "forbidding e-acute must not reject e-grave");

      String_Args.Forbid_Characters (Acute, Forbidden_Characters => E_Acute);
      Aclida_Value_Support.Add_Accepted (Acute.all, E_Acute);
      Assert (Validation_Fails (Acute), "forbidding e-acute must reject e-acute");
   end Test_Forbid_Characters_Distinguishes_Code_Points;

   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the text of a user-supplied description is not governed by a test-verified LLR
      --  One unit: U+00E9 (C3 A9), U+20AC (E2 82 AC), U+1F600 (F0 9F 98 80): 9 octets, 3 code points.
      pragma Unreferenced (T);
      Unit : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Desc : String (1 .. 9 * 20_000);
   begin
      for I in 0 .. 19_999 loop
         Desc (9 * I + 1 .. 9 * I + 9) := Unit;
      end loop;
      declare
         Arg : constant String_Args.Argument_Access :=
           String_Args.Create_Argument (Name => "payload", Description => Desc);
      begin
         Assert
           (Desc'Length = 180_000 and then Aclida.CLI.Arguments.Get_Description (Arg) = Desc,
            "Description should come out byte for byte, above any conversion bound");
      end;
   end Test_Long_Multibyte_Description_Intact;

   --  @relation(FUNC-CS-005)
   procedure Test_Alphabetic_Helper_Default_Is_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Allowed : constant String := String_Args.Alphabetic_Characters;
   begin
      Assert (Contains (Allowed, "abc"), "Alphabetic_Characters must include lowercase letters by default");
      Assert (Contains (Allowed, "ABC"), "Alphabetic_Characters must include uppercase letters by default");
      Assert (not Contains (Allowed, "0"), "Alphabetic_Characters must not include digits");
   end Test_Alphabetic_Helper_Default_Is_Case_Insensitive;

   --  @relation(FUNC-CS-005)
   procedure Test_Alphanumeric_Helper_Case_Sensitive_Is_Lowercase_Plus_Digits
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Allowed : constant String := String_Args.Alphanumeric_Characters (Case_Sensitive => String_Args.Lowercase);
   begin
      Assert (Contains (Allowed, "abc"), "Case-sensitive alphanumeric helper must include lowercase letters");
      Assert (Contains (Allowed, "012"), "Case-sensitive alphanumeric helper must include digits");
      Assert (not Contains (Allowed, "ABC"), "Case-sensitive alphanumeric helper must exclude uppercase letters");
   end Test_Alphanumeric_Helper_Case_Sensitive_Is_Lowercase_Plus_Digits;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "token");
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => " \t\n");
      Aclida_Value_Support.Add_Accepted (Arg.all, "abc123");
      Assert (not Validation_Fails (Arg), "'abc123' must pass Forbid_Characters (whitespace)");
   end Test_Forbid_Characters_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Rejects_Forbidden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "token");
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => " ");
      Aclida_Value_Support.Add_Accepted (Arg.all, "has space");
      Assert (Validation_Fails (Arg), "'has space' must fail Forbid_Characters (' ')");
   end Test_Forbid_Characters_Rejects_Forbidden;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Error_Displays_Allowed_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "format");
      Allowed : constant String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida_Value_Support.Add_Accepted (Arg.all, "xml");

      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert (Contains (Message, "allowed values"), "Validation error must mention allowed values");
         Assert (Contains (Message, "'json'"), "Validation error must display 'json'");
         Assert (Contains (Message, "'yaml'"), "Validation error must display 'yaml'");
         Assert (Contains (Message, "'toml'"), "Validation error must display 'toml'");
      end;
   end Test_Allow_Values_Error_Displays_Allowed_Set;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Error_Displays_Allowed_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "slug");
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => "abc-");
      Aclida_Value_Support.Add_Accepted (Arg.all, "d");

      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert (Contains (Message, "allowed characters"), "Validation error must mention allowed characters");
         Assert (Contains (Message, "'a'"), "Validation error must display 'a'");
         Assert (Contains (Message, "'b'"), "Validation error must display 'b'");
         Assert (Contains (Message, "'c'"), "Validation error must display 'c'");
         Assert (Contains (Message, "'-'"), "Validation error must display '-'");
      end;
   end Test_Allow_Only_Characters_Error_Displays_Allowed_Set;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "identifier");
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => String_Args.Alphabetic_Characters);
      Aclida_Value_Support.Add_Accepted (Arg.all, "abc1");

      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert (Contains (Message, "allowed characters"), "Validation error must mention allowed characters");
         Assert (Contains (Message, "alphabetic"), "Validation error must use the semantic set name");
         Assert
           (not Contains (Message, "'a'"),
            "Validation error must not expand recognized alphabetic sets into literal characters");
      end;
   end Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name_With_Extras
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "identifier");
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => String_Args.Alphanumeric_Characters & "-_");
      Aclida_Value_Support.Add_Accepted (Arg.all, "bad!");

      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert (Contains (Message, "alphanumeric"), "Validation error must keep the semantic base name");
         Assert (Contains (Message, "'-'"), "Validation error must display the extra hyphen character");
         Assert (Contains (Message, "'_'"), "Validation error must display the extra underscore character");
      end;
   end Test_Allow_Only_Characters_Error_Uses_Semantic_Set_Name_With_Extras;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Error_Displays_Forbidden_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "token");
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => " ");
      Aclida_Value_Support.Add_Accepted (Arg.all, "has space");

      declare
         Message : constant String := Validation_Error_Message (Arg);
      begin
         Assert (Contains (Message, "forbidden characters"), "Validation error must mention forbidden characters");
         Assert (Contains (Message, "' '"), "Validation error must display the forbidden space character");
      end;
   end Test_Forbid_Characters_Error_Displays_Forbidden_Set;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Accepts_Correct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "service-name");
   begin
      String_Args.Require_Prefix (Arg, Prefix => "svc-");
      Aclida_Value_Support.Add_Accepted (Arg.all, "svc-auth");
      Assert (not Validation_Fails (Arg), "'svc-auth' must pass Require_Prefix('svc-')");
   end Test_Require_Prefix_Accepts_Correct;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "service-name");
   begin
      String_Args.Require_Prefix (Arg, Prefix => "svc-");
      Aclida_Value_Support.Add_Accepted (Arg.all, "auth-service");
      Assert (Validation_Fails (Arg), "'auth-service' must fail Require_Prefix('svc-')");
   end Test_Require_Prefix_Rejects_Wrong;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Accepts_Correct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "filename");
   begin
      String_Args.Require_Suffix (Arg, Suffix => ".json");
      Aclida_Value_Support.Add_Accepted (Arg.all, "config.json");
      Assert (not Validation_Fails (Arg), "'config.json' must pass Require_Suffix('.json')");
   end Test_Require_Suffix_Accepts_Correct;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "filename");
   begin
      String_Args.Require_Suffix (Arg, Suffix => ".json");
      Aclida_Value_Support.Add_Accepted (Arg.all, "config.yaml");
      Assert (Validation_Fails (Arg), "'config.yaml' must fail Require_Suffix('.json')");
   end Test_Require_Suffix_Rejects_Wrong;

   --  Required prefix and suffix are compared octet by octet against the UTF-8 octets of the value.
   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Prefix (Arg, Prefix => Accent);
      Aclida_Value_Support.Add_Accepted (Arg.all, Accent & "a");
      Assert (not Validation_Fails (Arg), "e-acute a must pass Require_Prefix(e-acute)");
   end Test_Require_Prefix_Non_ASCII_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Suffix (Arg, Suffix => Accent);
      Aclida_Value_Support.Add_Accepted (Arg.all, "a" & Accent);
      Assert (not Validation_Fails (Arg), "a e-acute must pass Require_Suffix(e-acute)");
   end Test_Require_Suffix_Non_ASCII_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Non_ASCII_Rejects_Inner (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Suffix (Arg, Suffix => Accent);
      Aclida_Value_Support.Add_Accepted (Arg.all, "a" & Accent & "b");
      Assert (Validation_Fails (Arg), "a e-acute b must fail Require_Suffix(e-acute)");
   end Test_Require_Suffix_Non_ASCII_Rejects_Inner;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Mixed_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Check  : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Prefix (Arg, Prefix => Check);
      Aclida_Value_Support.Add_Accepted (Arg.all, Check & Accent);
      Assert (not Validation_Fails (Arg), "check mark e-acute must pass Require_Prefix(check mark)");
   end Test_Require_Prefix_Mixed_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Mixed_Rejects_Wrong_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Check  : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Suffix (Arg, Suffix => Check);
      Aclida_Value_Support.Add_Accepted (Arg.all, Check & Accent);
      Assert (Validation_Fails (Arg), "check mark e-acute must fail Require_Suffix(check mark)");
   end Test_Require_Suffix_Mixed_Rejects_Wrong_Last;

   --  Prefix and suffix checks at the bounds of the value: a full-length match ends on Value'Last, and a required
   --  text longer than the value is rejected before any index is formed.
   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "filename");
   begin
      String_Args.Require_Suffix (Arg, Suffix => ".json");
      Aclida_Value_Support.Add_Accepted (Arg.all, ".json");
      Assert (not Validation_Fails (Arg), "'.json' must pass Require_Suffix('.json')");
   end Test_Require_Suffix_Full_Match_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Longer_Than_Value_Rejects (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "filename");
   begin
      String_Args.Require_Suffix (Arg, Suffix => ".json");
      Aclida_Value_Support.Add_Accepted (Arg.all, "n");
      Assert (Validation_Fails (Arg), "'n' must fail Require_Suffix('.json')");
   end Test_Require_Suffix_Longer_Than_Value_Rejects;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Non_ASCII_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Suffix (Arg, Suffix => Accent);
      Aclida_Value_Support.Add_Accepted (Arg.all, Accent);
      Assert (not Validation_Fails (Arg), "e-acute alone must pass Require_Suffix(e-acute)");
   end Test_Require_Suffix_Non_ASCII_Full_Match_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Full_Match_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Prefix (Arg, Prefix => "ab");
      Aclida_Value_Support.Add_Accepted (Arg.all, "ab");
      Assert (not Validation_Fails (Arg), "'ab' must pass Require_Prefix('ab')");
   end Test_Require_Prefix_Full_Match_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Longer_Than_Value_Rejects (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Prefix (Arg, Prefix => "abc");
      Aclida_Value_Support.Add_Accepted (Arg.all, "ab");
      Assert (Validation_Fails (Arg), "'ab' must fail Require_Prefix('abc')");
   end Test_Require_Prefix_Longer_Than_Value_Rejects;

   --  The numeric adapter's trimming of a leading blank at the top index: the constrained-type bodies never produce
   --  such an image, but the generic's unconstrained formal accepts it.
   procedure Test_Numeric_Lone_Blank_At_Top_Image (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the numeric image adapter is an internal helper that no LLR states (U5e-E4-FIX)
      pragma Unreferenced (T);
   begin
      Assert (Lone_Blank_Numeric.Image (0) = "", "a lone blank image at Positive'Last trims to the empty text");
   end Test_Numeric_Lone_Blank_At_Top_Image;

   procedure Test_Numeric_Blank_Digit_At_Top_Image (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the numeric image adapter is an internal helper that no LLR states (U5e-E4-FIX)
      pragma Unreferenced (T);
   begin
      Assert (Blank_Digit_Numeric.Image (7) = "7", "a blank then a digit at the top indices trims to the digit");
   end Test_Numeric_Blank_Digit_At_Top_Image;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Ascii_On_Non_ASCII_Accepts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arg    : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "word");
   begin
      String_Args.Require_Prefix (Arg, Prefix => "ab");
      Aclida_Value_Support.Add_Accepted (Arg.all, "ab" & Accent);
      Assert (not Validation_Fails (Arg), "ab e-acute must pass Require_Prefix(ab)");
   end Test_Require_Prefix_Ascii_On_Non_ASCII_Accepts;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Substring_Accepts_Containing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "url");
   begin
      String_Args.Require_Substring (Arg, Substring => "://");
      Aclida_Value_Support.Add_Accepted (Arg.all, "https://example.com");
      Assert (not Validation_Fails (Arg), "'https://example.com' must pass Require_Substring('://')");
   end Test_Require_Substring_Accepts_Containing;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Substring_Rejects_Missing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "url");
   begin
      String_Args.Require_Substring (Arg, Substring => "://");
      Aclida_Value_Support.Add_Accepted (Arg.all, "example.com");
      Assert (Validation_Fails (Arg), "'example.com' must fail Require_Substring('://')");
   end Test_Require_Substring_Rejects_Missing;

   ---------------------------------------------------------------------------
   --  Test Case: Regex Absence From Built-In API (FUNC-CS-006)
   ---------------------------------------------------------------------------
   type Regex_Absence_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Regex_Absence_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Regex_Absence_Test_Case);

   procedure Test_Regex_Via_Custom_Validator (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Regex_Absence_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Regex Absence And Custom Validator Path (FUNC-CS-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Regex_Absence_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Regex_Via_Custom_Validator'Access,
          AUnit.Format ("Regex-style validation works through custom Add_Validator")));
   end Register_Tests;

   --  Simulated pattern-check custom validator (application-owned, no regex engine)
   function Validate_Starts_With_Https (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      S : constant String := Value;
   begin
      if S'Length >= 8 and then S (S'First .. S'First + 7) = "https://" then
         return Validation_Success;
      end if;
      return Validation_Failure ("Value must start with 'https://'");
   end Validate_Starts_With_Https;

   --  @relation(FUNC-CS-006)
   procedure Test_Regex_Via_Custom_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.6
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "url");
   begin
      --  Regex-like constraint supplied through Add_Validator, not a built-in
      String_Args.Add_Validator (Arg, Validate_Starts_With_Https'Access);

      Aclida_Value_Support.Add_Accepted (Arg.all, "https://example.com");
      Assert (not Validation_Fails (Arg), "HTTPS URL must pass custom validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      Aclida_Value_Support.Add_Accepted (Arg.all, "http://example.com");
      Assert (Validation_Fails (Arg), "HTTP URL must fail custom validator checking for 'https://'");
   end Test_Regex_Via_Custom_Validator;

   ---------------------------------------------------------------------------
   --  Test Case: Type-Level and Instance-Level Validators (FUNC-CS-007)
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Instance_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Instance_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Instance_Validators_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Validation_Order_Builtin_Then_Type_Then_Instance (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Instance_Validator_Raise_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Validator_Raise_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raise_Stops_Later_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Copy_Of_Validated_Argument_Finalizes_Cleanly (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validator Registration And Order Tests (FUNC-CS-007)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Instance_Validator_Accepts_Valid'Access,
          AUnit.Format ("Instance validator: accepts value that passes")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Instance_Validator_Rejects_Invalid'Access,
          AUnit.Format ("Instance validator: rejects value that fails")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Instance_Validators_Order'Access,
          AUnit.Format ("Multiple instance validators applied in registration order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Type_Validator_Accepts_Valid'Access, AUnit.Format ("Type-level validator: accepts valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Type_Validator_Rejects_Invalid'Access, AUnit.Format ("Type-level validator: rejects invalid value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Validation_Order_Builtin_Then_Type_Then_Instance'Access,
          AUnit.Format ("Validation order: built-in, then type-level, then instance")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Instance_Validator_Raise_Is_Callback_Error'Access,
          AUnit.Format ("Raising instance validator: fails closed, outcome carries the exception")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Type_Validator_Raise_Is_Callback_Error'Access,
          AUnit.Format ("Raising type-level validator: fails closed, outcome carries the exception")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raise_Stops_Later_Validators'Access,
          AUnit.Format ("A raise ends the validator chain: later validators do not run")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Copy_Of_Validated_Argument_Finalizes_Cleanly'Access,
          AUnit.Format ("A copy of a validated argument validates and finalizes cleanly")));
   end Register_Tests;

   --  Validator: value must not be "admin"
   function Reject_Admin (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      if Value = "admin" then
         return Validation_Failure ("'admin' is a reserved username");
      end if;
      return Validation_Success;
   end Reject_Admin;

   --  Validator: value must not be "root"
   function Reject_Root (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      if Value = "root" then
         return Validation_Failure ("'root' is a reserved username");
      end if;
      return Validation_Success;
   end Reject_Root;

   --  Type-level validator: value must be lowercase only
   function Type_Require_Lowercase (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
      S : constant String := Value;
   begin
      for C of S loop
         if C in 'A' .. 'Z' then
            return Validation_Failure ("Value must be entirely lowercase");
         end if;
      end loop;
      return Validation_Success;
   end Type_Require_Lowercase;

   --  @relation(FUNC-CS-007)
   procedure Test_Instance_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "alice");
      Assert (not Validation_Fails (Arg), "'alice' must pass instance validator Reject_Admin");
   end Test_Instance_Validator_Accepts_Valid;

   --  @relation(FUNC-CS-007)
   procedure Test_Instance_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "admin");
      Assert (Validation_Fails (Arg), "'admin' must fail instance validator Reject_Admin");
   end Test_Instance_Validator_Rejects_Invalid;

   --  @relation(FUNC-CS-007)
   procedure Test_Multiple_Instance_Validators_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      String_Args.Add_Validator (Arg, Reject_Root'Access);

      --  "admin" fails first validator
      Aclida_Value_Support.Add_Accepted (Arg.all, "admin");
      Assert (Validation_Fails (Arg), "'admin' must fail the first validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "root" passes first, fails second
      Aclida_Value_Support.Add_Accepted (Arg.all, "root");
      Assert (Validation_Fails (Arg), "'root' must fail the second validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "bob" passes both
      Aclida_Value_Support.Add_Accepted (Arg.all, "bob");
      Assert (not Validation_Fails (Arg), "'bob' must pass both validators");
   end Test_Multiple_Instance_Validators_Order;

   --  A raising validator: the run never sees an exception, the value fails
   --  closed and the outcome carries the exception (ADR-0042 layer 8).
   function Raise_On_Admin (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      if Value = "admin" then
         raise Program_Error with "admin check";
      end if;
      return Validation_Success;
   end Raise_On_Admin;

   function Raise_On_Type_Check (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      if Value = "boom" then
         raise Program_Error with "type check";
      end if;
      return Validation_Success;
   end Raise_On_Type_Check;

   --  @relation(llr_9_val.33)
   procedure Test_Instance_Validator_Raise_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
   begin
      String_Args.Add_Validator (Arg, Raise_On_Admin'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "admin");
      Assert (Validation_Fails (Arg), "a raising instance validator fails closed");
      declare
         Outcome : constant Aclida.CLI.Callback_Outcome.Outcome := Aclida.CLI.Arguments.Last_Validator_Outcome (Arg);
      begin
         Assert (not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome), "the raise is recorded on the argument");
         Assert
           (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome) = "PROGRAM_ERROR",
            "the outcome names the exception, got " & Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome));
         Assert
           (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome) = "admin check",
            "the outcome carries the exception message, got "
            & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome));
      end;
      Aclida.CLI.Arguments.Reset (Arg.all);
      Aclida_Value_Support.Add_Accepted (Arg.all, "alice");
      Assert
        (not Validation_Fails (Arg),
         "a value the validator accepts is valid: the recorded raise is per call, not sticky");
      Assert
        (Aclida.CLI.Callback_Outcome.Is_Ok (Aclida.CLI.Arguments.Last_Validator_Outcome (Arg)),
         "a Validate call that does not raise records Ok");
   end Test_Instance_Validator_Raise_Is_Callback_Error;

   --  @relation(llr_9_val.33)
   procedure Test_Type_Validator_Raise_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "slug");
   begin
      String_Args.Set_Type_Validator (Arg, Raise_On_Type_Check'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "boom");
      Assert (Validation_Fails (Arg), "a raising type-level validator fails closed");
      Assert
        (not Aclida.CLI.Callback_Outcome.Is_Ok (Aclida.CLI.Arguments.Last_Validator_Outcome (Arg)),
         "the type-level raise is recorded on the argument");
   end Test_Type_Validator_Raise_Is_Callback_Error;

   --  @relation(llr_9_val.33)
   procedure Test_Raise_Stops_Later_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Arg     : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      String_Args.Add_Validator (Arg, Raise_On_Admin'Access);
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "admin");
      Assert (Validation_Fails (Arg), "'admin' fails");
      Outcome := Aclida.CLI.Arguments.Last_Validator_Outcome (Arg);
      Assert
        (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome) = "admin check",
         "the first raise ends the chain: Reject_Admin does not run, got "
         & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome));
   end Test_Raise_Stops_Later_Validators;

   type Option_Pointer is access all String_Args.String_Option;
   procedure Free_Option is new Ada.Unchecked_Deallocation (String_Args.String_Option, Option_Pointer);

   --  A copy of a validated argument owns its own validator store: both copies
   --  validate, and freeing the copy finalizes its store without a double free.
   procedure Test_Copy_Of_Validated_Argument_Finalizes_Cleanly (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "username");
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      declare
         --  A heap copy: a local object cannot be named through the library-level access type.
         Copy : Option_Pointer := new String_Args.String_Option'(String_Args.String_Option (Arg.all));
      begin
         Aclida_Value_Support.Add_Accepted (Copy.all, "admin");
         Assert (Validation_Fails (String_Args.Argument_Access (Copy)), "the copy keeps the validator");
         Free_Option (Copy);
         Assert (not Validation_Fails (Arg), "the original has no value and is valid");
      end;
      Assert (not Validation_Fails (Arg), "the original still validates after the copy is finalized");
   end Test_Copy_Of_Validated_Argument_Finalizes_Cleanly;

   --  @relation(FUNC-CS-007)
   procedure Test_Type_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "slug");
   begin
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "lowercase-slug");
      Assert (not Validation_Fails (Arg), "'lowercase-slug' must pass type-level lowercase validator");
   end Test_Type_Validator_Accepts_Valid;

   --  @relation(FUNC-CS-007)
   procedure Test_Type_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "slug");
   begin
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      Aclida_Value_Support.Add_Accepted (Arg.all, "Mixed-Case");
      Assert (Validation_Fails (Arg), "'Mixed-Case' must fail type-level lowercase validator");
   end Test_Type_Validator_Rejects_Invalid;

   --  @relation(FUNC-CS-007)
   --
   --  Validation order (§7.3): built-in constraints → type-level → instance.
   --  Test: built-in Length_At_Least(3) rejects "ab" before type validator sees it.
   procedure Test_Validation_Order_Builtin_Then_Type_Then_Instance (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "label");
   begin
      --  Built-in constraint runs first
      String_Args.Length_At_Least (Arg, 3);
      --  Type validator runs second
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      --  Instance validator runs last
      String_Args.Add_Validator (Arg, Reject_Admin'Access);

      --  "ab" is too short — must fail at built-in stage
      Aclida_Value_Support.Add_Accepted (Arg.all, "ab");
      Assert (Validation_Fails (Arg), "'ab' must fail built-in Length_At_Least(3)");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "UPPERCASE" passes length but fails type validator
      Aclida_Value_Support.Add_Accepted (Arg.all, "UPPERCASE");
      Assert (Validation_Fails (Arg), "'UPPERCASE' must fail type-level lowercase check");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "admin" passes length and type, fails instance
      Aclida_Value_Support.Add_Accepted (Arg.all, "admin");
      Assert (Validation_Fails (Arg), "'admin' must fail instance validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "alice" passes all
      Aclida_Value_Support.Add_Accepted (Arg.all, "alice");
      Assert (not Validation_Fails (Arg), "'alice' must pass all validation stages");
   end Test_Validation_Order_Builtin_Then_Type_Then_Instance;

   ---------------------------------------------------------------------------
   --  Test Case: Constraint Builder API (FUNC-CS-008)
   ---------------------------------------------------------------------------
   type Constraint_Builder_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constraint_Builder_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Constraint_Builder_Test_Case);

   procedure Test_Builder_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_One_Of (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Length_Conditions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Prefix_Suffix_Contains (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Character_Conditions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Character_Conditions_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Constraint_Builder_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constraint Builder API Tests (FUNC-CS-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Constraint_Builder_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Builder_Equals'Access, AUnit.Format ("Constraint_Builder.Equals evaluates true and false")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Builder_Not_Equals'Access, AUnit.Format ("Constraint_Builder.Not_Equals evaluates true and false")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_One_Of'Access, AUnit.Format ("Constraint_Builder.One_Of/Not_One_Of evaluate true and false")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Length_Conditions'Access,
          AUnit.Format ("Constraint_Builder length conditions evaluate true and false")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Prefix_Suffix_Contains'Access,
          AUnit.Format ("Constraint_Builder prefix/suffix/contains evaluate true and false")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Character_Conditions'Access,
          AUnit.Format ("Constraint_Builder character-set conditions evaluate true and false")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Character_Conditions_Code_Points'Access,
          AUnit.Format ("KI-046 H: Constraint_Builder character-set conditions compare code points")));
   end Register_Tests;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt  : constant String_Args.Argument_Access := Make_Option ("format");
      Cond : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Equals ("json");
   begin
      Assert (Cond /= null, "Constraint_Builder.Equals must produce a condition");
      Set_Value (Opt, To_String_Type ("json"));
      Assert (Condition_True (Cond), "Equals must be satisfied by the matching value");
      Set_Value (Opt, To_String_Type ("yaml"));
      Assert (not Condition_True (Cond), "Equals must not be satisfied by a different value");
      Clear_Value (Opt);
      Assert (not Condition_True (Cond), "Equals must not be satisfied when the option is absent");
   end Test_Builder_Equals;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Not_Equals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt  : constant String_Args.Argument_Access := Make_Option ("mode");
      Cond : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Not_Equals ("disabled");
   begin
      Assert (Cond /= null, "Constraint_Builder.Not_Equals must produce a condition");
      Set_Value (Opt, To_String_Type ("enabled"));
      Assert (Condition_True (Cond), "Not_Equals must be satisfied by a different value");
      Set_Value (Opt, To_String_Type ("disabled"));
      Assert (not Condition_True (Cond), "Not_Equals must not be satisfied by the equal value");
      Clear_Value (Opt);
      Assert (not Condition_True (Cond), "Not_Equals must not be satisfied when the option is absent");
   end Test_Builder_Not_Equals;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_One_Of (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt      : constant String_Args.Argument_Access := Make_Option ("format");
      Allowed  : constant String_Args.Value_Vector := Make_Vector (To_String_Type ("json"), To_String_Type ("yaml"));
      Cond_In  : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).One_Of (Allowed);
      Cond_Out : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Not_One_Of (Allowed);
   begin
      Assert (Cond_In /= null and then Cond_Out /= null, "One_Of / Not_One_Of must produce conditions");
      Set_Value (Opt, To_String_Type ("json"));
      Assert (Condition_True (Cond_In), "One_Of must accept a member");
      Assert (not Condition_True (Cond_Out), "Not_One_Of must reject a member");
      Set_Value (Opt, To_String_Type ("xml"));
      Assert (not Condition_True (Cond_In), "One_Of must reject a non-member");
      Assert (Condition_True (Cond_Out), "Not_One_Of must accept a non-member");
   end Test_Builder_One_Of;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Length_Conditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt     : constant String_Args.Argument_Access := Make_Option ("name");
      C_Lt    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Length_Less_Than (5);
      C_Le    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Length_Less_Or_Equal (5);
      C_Gt    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Length_Greater_Than (5);
      C_Ge    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Length_Greater_Or_Equal (5);
      C_Range : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Length_In_Range (3, 5);
   begin
      Set_Value (Opt, To_String_Type ("abcd"));
      Assert (Condition_True (C_Lt), "Length_Less_Than(5) is satisfied at length 4");
      Assert (Condition_True (C_Le), "Length_Less_Or_Equal(5) is satisfied at length 4");
      Assert (not Condition_True (C_Gt), "Length_Greater_Than(5) is not satisfied at length 4");
      Assert (not Condition_True (C_Ge), "Length_Greater_Or_Equal(5) is not satisfied at length 4");
      Assert (Condition_True (C_Range), "Length_In_Range(3, 5) is satisfied at length 4");
      Set_Value (Opt, To_String_Type ("abcdef"));
      Assert (not Condition_True (C_Lt), "Length_Less_Than(5) is not satisfied at length 6");
      Assert (not Condition_True (C_Le), "Length_Less_Or_Equal(5) is not satisfied at length 6");
      Assert (Condition_True (C_Gt), "Length_Greater_Than(5) is satisfied at length 6");
      Assert (Condition_True (C_Ge), "Length_Greater_Or_Equal(5) is satisfied at length 6");
      Assert (not Condition_True (C_Range), "Length_In_Range(3, 5) is not satisfied at length 6");
   end Test_Builder_Length_Conditions;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Prefix_Suffix_Contains (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt      : constant String_Args.Argument_Access := Make_Option ("path");
      C_Starts : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Starts_With ("/");
      C_Ends   : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Ends_With ("/");
      C_Cont   : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Contains ("src");
   begin
      Set_Value (Opt, To_String_Type ("/usr/src/"));
      Assert (Condition_True (C_Starts), "Starts_With('/') is satisfied by '/usr/src/'");
      Assert (Condition_True (C_Ends), "Ends_With('/') is satisfied by '/usr/src/'");
      Assert (Condition_True (C_Cont), "Contains('src') is satisfied by '/usr/src/'");
      Set_Value (Opt, To_String_Type ("/usr/bin/"));
      Assert (Condition_True (C_Starts), "Starts_With('/') is satisfied by '/usr/bin/'");
      Assert (Condition_True (C_Ends), "Ends_With('/') is satisfied by '/usr/bin/'");
      Assert (not Condition_True (C_Cont), "Contains('src') is not satisfied by '/usr/bin/'");
      Set_Value (Opt, To_String_Type ("usr/src"));
      Assert (not Condition_True (C_Starts), "Starts_With('/') is not satisfied by 'usr/src'");
      Assert (not Condition_True (C_Ends), "Ends_With('/') is not satisfied by 'usr/src'");
      Assert (Condition_True (C_Cont), "Contains('src') is satisfied by 'usr/src'");
   end Test_Builder_Prefix_Suffix_Contains;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Character_Conditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt       : constant String_Args.Argument_Access := Make_Option ("slug");
      C_Only    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Only_Characters ("abcdefghijklmnopqrstuvwxyz-");
      C_Without : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Without_Characters (" ");
   begin
      Set_Value (Opt, To_String_Type ("my-service"));
      Assert (Condition_True (C_Only), "Only_Characters accepts a value within the set");
      Assert (Condition_True (C_Without), "Without_Characters accepts a value without forbidden characters");
      Set_Value (Opt, To_String_Type ("My Service"));
      Assert (not Condition_True (C_Only), "Only_Characters rejects a value outside the set");
      Assert (not Condition_True (C_Without), "Without_Characters rejects a value with a forbidden character");
   end Test_Builder_Character_Conditions;

   --  The set holds U+00E9 and U+00A1.  U+00E1 shares one standard byte with
   --  each, U+00E0 shares the lead byte of U+00E9 (KI-046 H, 2026-11-18).
   procedure Test_Builder_Character_Conditions_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt       : constant String_Args.Argument_Access := Make_Option ("slug");
      C_Only    : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Only_Characters (String_Types.To_UTF_8 (E_Acute & Inverted_Bang));
      C_Without : constant Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Without_Characters (String_Types.To_UTF_8 (E_Acute));
   begin
      Set_Value (Opt, E_Acute & Inverted_Bang);
      Assert (Condition_True (C_Only), "Only_Characters accepts U+00E9 U+00A1 from {U+00E9, U+00A1}");
      Assert (not Condition_True (C_Without), "Without_Characters rejects U+00E9 when it is forbidden");
      Set_Value (Opt, A_Acute);
      Assert (not Condition_True (C_Only), "Only_Characters rejects U+00E1 though its bytes come from the set");
      Assert (Condition_True (C_Without), "Without_Characters accepts U+00E1 when only U+00E9 is forbidden");
      Set_Value (Opt, A_Grave);
      Assert (Condition_True (C_Without), "Without_Characters accepts U+00E0, which shares only a lead byte");
   end Test_Builder_Character_Conditions_Code_Points;

   ---------------------------------------------------------------------------
   --  Test Case: Relationship Helpers API (FUNC-CS-009)
   ---------------------------------------------------------------------------
   type Relationship_Helpers_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Relationship_Helpers_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Relationship_Helpers_Test_Case);

   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Not_Value_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_One_Of_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Length_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Starts_With_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Ends_With_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Contains_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Relationship_Helpers_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Relationship Helpers API Tests (FUNC-CS-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Relationship_Helpers_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Value_Requires'Access, AUnit.Format ("When_Value_Requires requires / does not apply")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Value_Forbids'Access, AUnit.Format ("When_Value_Forbids forbids / does not apply")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Not_Value_Helpers'Access, AUnit.Format ("When_Not_Value_Requires/Forbids evaluate their rules")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_One_Of_Helpers'Access, AUnit.Format ("When_One_Of_Requires/Forbids evaluate their rules")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Length_Helpers'Access, AUnit.Format ("When_Length_* helpers evaluate their rules")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Starts_With_Helpers'Access,
          AUnit.Format ("When_Starts_With_Requires/Forbids evaluate their rules")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Ends_With_Helpers'Access, AUnit.Format ("When_Ends_With_Requires/Forbids evaluate their rules")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Contains_Helpers'Access, AUnit.Format ("When_Contains_Requires/Forbids evaluate their rules")));
   end Register_Tests;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("format");
      Target  : constant String_Args.Argument_Access := Make_Option ("output");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      Rule    : constant String_Args.Typed_Rule :=
        String_Args.When_Value_Requires (Option_Instance => Source, Expected => "json", Required_Args => Targets);
   begin
      Set_Value (Source, To_String_Type ("json"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (Rule), "When_Value_Requires satisfied when source matches and target present");
      Clear_Value (Target);
      Assert (Rule_Fails (Rule), "When_Value_Requires violated when source matches and target missing");
      Set_Value (Source, To_String_Type ("yaml"));
      Assert (Rule_Succeeds (Rule), "When_Value_Requires does not apply when source differs");
   end Test_When_Value_Requires;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("mode");
      Target  : constant String_Args.Argument_Access := Make_Option ("output");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      Rule    : constant String_Args.Typed_Rule :=
        String_Args.When_Value_Forbids (Option_Instance => Source, Expected => "dry-run", Forbidden_Args => Targets);
   begin
      Set_Value (Source, To_String_Type ("dry-run"));
      Clear_Value (Target);
      Assert (Rule_Succeeds (Rule), "When_Value_Forbids satisfied when source matches and target absent");
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Fails (Rule), "When_Value_Forbids violated when source matches and target present");
      Set_Value (Source, To_String_Type ("apply"));
      Assert (Rule_Succeeds (Rule), "When_Value_Forbids does not apply when source differs");
   end Test_When_Value_Forbids;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Not_Value_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("fmt");
      Target  : constant String_Args.Argument_Access := Make_Option ("other");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      R1      : constant String_Args.Typed_Rule :=
        String_Args.When_Not_Value_Requires (Option_Instance => Source, Expected => "none", Required_Args => Targets);
      R2      : constant String_Args.Typed_Rule :=
        String_Args.When_Not_Value_Forbids (Option_Instance => Source, Expected => "none", Forbidden_Args => Targets);
   begin
      Set_Value (Source, To_String_Type ("custom"));
      Clear_Value (Target);
      Assert (Rule_Fails (R1), "When_Not_Value_Requires violated when source differs and target missing");
      Assert (Rule_Succeeds (R2), "When_Not_Value_Forbids satisfied when source differs and target absent");
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R1), "When_Not_Value_Requires satisfied when source differs and target present");
      Assert (Rule_Fails (R2), "When_Not_Value_Forbids violated when source differs and target present");
      Set_Value (Source, To_String_Type ("none"));
      Clear_Value (Target);
      Assert (Rule_Succeeds (R1), "When_Not_Value_Requires does not apply when source equals expected");
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R2), "When_Not_Value_Forbids does not apply when source equals expected");
   end Test_When_Not_Value_Helpers;

   --  @relation(FUNC-CS-009)
   procedure Test_When_One_Of_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source     : constant String_Args.Argument_Access := Make_Option ("format");
      Target     : constant String_Args.Argument_Access := Make_Option ("compress");
      Candidates : constant String_Args.Value_Vector := Make_Vector (To_String_Type ("json"), To_String_Type ("xml"));
      Targets    : constant String_Args.Argument_Access_Array := [1 => Target];
      R1         : constant String_Args.Typed_Rule :=
        String_Args.When_One_Of_Requires
          (Option_Instance => Source, Candidates => Candidates, Required_Args => Targets);
      R2         : constant String_Args.Typed_Rule :=
        String_Args.When_One_Of_Forbids
          (Option_Instance => Source, Candidates => Candidates, Forbidden_Args => Targets);
   begin
      Set_Value (Source, To_String_Type ("json"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R1), "When_One_Of_Requires satisfied when source in candidates and target present");
      Assert (Rule_Fails (R2), "When_One_Of_Forbids violated when source in candidates and target present");
      Clear_Value (Target);
      Assert (Rule_Fails (R1), "When_One_Of_Requires violated when source in candidates and target missing");
      Assert (Rule_Succeeds (R2), "When_One_Of_Forbids satisfied when source in candidates and target absent");
      Set_Value (Source, To_String_Type ("yaml"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R1), "When_One_Of_Requires does not apply outside the candidate set");
      Assert (Rule_Succeeds (R2), "When_One_Of_Forbids does not apply outside the candidate set");
   end Test_When_One_Of_Helpers;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Length_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("name");
      Target  : constant String_Args.Argument_Access := Make_Option ("other");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      R_Lt_R  : constant String_Args.Typed_Rule := String_Args.When_Length_Less_Than_Requires (Source, 5, Targets);
      R_Lt_F  : constant String_Args.Typed_Rule := String_Args.When_Length_Less_Than_Forbids (Source, 5, Targets);
      R_Gt_R  : constant String_Args.Typed_Rule := String_Args.When_Length_Greater_Than_Requires (Source, 5, Targets);
      R_Gt_F  : constant String_Args.Typed_Rule := String_Args.When_Length_Greater_Than_Forbids (Source, 5, Targets);
      R_Rg_R  : constant String_Args.Typed_Rule :=
        String_Args.When_Length_In_Range_Requires
          (Option_Instance => Source, Min_Length => 3, Max_Length => 5, Required_Args => Targets);
      R_Rg_F  : constant String_Args.Typed_Rule :=
        String_Args.When_Length_In_Range_Forbids
          (Option_Instance => Source, Min_Length => 3, Max_Length => 5, Forbidden_Args => Targets);
   begin
      Set_Value (Source, To_String_Type ("abcd"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R_Lt_R), "When_Length_Less_Than_Requires satisfied (length 4 < 5, present)");
      Assert (Rule_Fails (R_Lt_F), "When_Length_Less_Than_Forbids violated (length 4 < 5, present)");
      Assert (Rule_Succeeds (R_Gt_R), "When_Length_Greater_Than_Requires does not apply (length 4 not > 5)");
      Assert (Rule_Succeeds (R_Gt_F), "When_Length_Greater_Than_Forbids does not apply (length 4 not > 5)");
      Assert (Rule_Succeeds (R_Rg_R), "When_Length_In_Range_Requires satisfied (length 4 in 3..5, present)");
      Assert (Rule_Fails (R_Rg_F), "When_Length_In_Range_Forbids violated (length 4 in 3..5, present)");
      Clear_Value (Target);
      Assert (Rule_Fails (R_Lt_R), "When_Length_Less_Than_Requires violated (length 4 < 5, missing)");
      Assert (Rule_Succeeds (R_Lt_F), "When_Length_Less_Than_Forbids satisfied (length 4 < 5, absent)");
      Assert (Rule_Fails (R_Rg_R), "When_Length_In_Range_Requires violated (length 4 in 3..5, missing)");
      Assert (Rule_Succeeds (R_Rg_F), "When_Length_In_Range_Forbids satisfied (length 4 in 3..5, absent)");
      Set_Value (Source, To_String_Type ("abcdef"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R_Gt_R), "When_Length_Greater_Than_Requires satisfied (length 6 > 5, present)");
      Assert (Rule_Fails (R_Gt_F), "When_Length_Greater_Than_Forbids violated (length 6 > 5, present)");
      Clear_Value (Target);
      Assert (Rule_Fails (R_Gt_R), "When_Length_Greater_Than_Requires violated (length 6 > 5, missing)");
      Assert (Rule_Succeeds (R_Gt_F), "When_Length_Greater_Than_Forbids satisfied (length 6 > 5, absent)");
   end Test_When_Length_Helpers;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Starts_With_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("service");
      Target  : constant String_Args.Argument_Access := Make_Option ("ns");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      R1      : constant String_Args.Typed_Rule := String_Args.When_Starts_With_Requires (Source, "svc-", Targets);
      R2      : constant String_Args.Typed_Rule := String_Args.When_Starts_With_Forbids (Source, "svc-", Targets);
   begin
      Set_Value (Source, To_String_Type ("svc-auth"));
      Set_Value (Target, To_String_Type ("ns"));
      Assert (Rule_Succeeds (R1), "When_Starts_With_Requires satisfied when prefix present and target present");
      Assert (Rule_Fails (R2), "When_Starts_With_Forbids violated when prefix present and target present");
      Clear_Value (Target);
      Assert (Rule_Fails (R1), "When_Starts_With_Requires violated when prefix present and target missing");
      Assert (Rule_Succeeds (R2), "When_Starts_With_Forbids satisfied when prefix present and target absent");
      Set_Value (Source, To_String_Type ("auth-service"));
      Set_Value (Target, To_String_Type ("ns"));
      Assert (Rule_Succeeds (R1), "When_Starts_With_Requires does not apply when prefix absent");
      Assert (Rule_Succeeds (R2), "When_Starts_With_Forbids does not apply when prefix absent");
   end Test_When_Starts_With_Helpers;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Ends_With_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("file");
      Target  : constant String_Args.Argument_Access := Make_Option ("compress");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      R1      : constant String_Args.Typed_Rule := String_Args.When_Ends_With_Requires (Source, ".json", Targets);
      R2      : constant String_Args.Typed_Rule := String_Args.When_Ends_With_Forbids (Source, ".json", Targets);
   begin
      Set_Value (Source, To_String_Type ("config.json"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R1), "When_Ends_With_Requires satisfied when suffix present and target present");
      Assert (Rule_Fails (R2), "When_Ends_With_Forbids violated when suffix present and target present");
      Clear_Value (Target);
      Assert (Rule_Fails (R1), "When_Ends_With_Requires violated when suffix present and target missing");
      Assert (Rule_Succeeds (R2), "When_Ends_With_Forbids satisfied when suffix present and target absent");
      Set_Value (Source, To_String_Type ("config.yaml"));
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (R1), "When_Ends_With_Requires does not apply when suffix absent");
      Assert (Rule_Succeeds (R2), "When_Ends_With_Forbids does not apply when suffix absent");
   end Test_When_Ends_With_Helpers;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Contains_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Source  : constant String_Args.Argument_Access := Make_Option ("url");
      Target  : constant String_Args.Argument_Access := Make_Option ("tls");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      R1      : constant String_Args.Typed_Rule := String_Args.When_Contains_Requires (Source, "://", Targets);
      R2      : constant String_Args.Typed_Rule := String_Args.When_Contains_Forbids (Source, "://", Targets);
   begin
      Set_Value (Source, To_String_Type ("https://example.com"));
      Set_Value (Target, To_String_Type ("tls"));
      Assert (Rule_Succeeds (R1), "When_Contains_Requires satisfied when substring present and target present");
      Assert (Rule_Fails (R2), "When_Contains_Forbids violated when substring present and target present");
      Clear_Value (Target);
      Assert (Rule_Fails (R1), "When_Contains_Requires violated when substring present and target missing");
      Assert (Rule_Succeeds (R2), "When_Contains_Forbids satisfied when substring present and target absent");
      Set_Value (Source, To_String_Type ("example.com"));
      Set_Value (Target, To_String_Type ("tls"));
      Assert (Rule_Succeeds (R1), "When_Contains_Requires does not apply when substring absent");
      Assert (Rule_Succeeds (R2), "When_Contains_Forbids does not apply when substring absent");
   end Test_When_Contains_Helpers;

   ---------------------------------------------------------------------------
   --  Test Case: Captured-Handle-Only Access (FUNC-CS-010)
   ---------------------------------------------------------------------------
   type Captured_Handle_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Captured_Handle_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test_Case);

   procedure Test_Value_Access_Through_Captured_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Has_Typed_Value_Reflects_Typed_Store (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Captured_Handle_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Captured-Handle-Only Access Tests (FUNC-CS-010)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Value_Access_Through_Captured_Handle'Access,
          AUnit.Format ("Typed value access requires captured Argument_Access handle")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Has_Typed_Value_Reflects_Typed_Store'Access,
          AUnit.Format ("Has_Typed_Value reflects internal typed string store")));
   end Register_Tests;

   --  @relation(FUNC-CS-010)
   procedure Test_Value_Access_Through_Captured_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.10
      pragma Unreferenced (T);
      --  Registration site: capture handle
      Arg : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "region", Default => "eu-west-1");
   begin
      --  Handler site: read value through the captured handle, not by name/index
      Assert (String_Args.Has_Value (Arg), "Has_Value must be True when accessed through captured handle");
      Assert
        (String_Args.Get_Value (Arg) = "eu-west-1",
         "Get_Value must return default 'eu-west-1' through captured handle");
   end Test_Value_Access_Through_Captured_Handle;

   --  @relation(FUNC-CS-010)
   procedure Test_Has_Typed_Value_Reflects_Typed_Store (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.10
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "item");
   begin
      Assert (not String_Args.Has_Typed_Value (Arg), "Has_Typed_Value must be False before any value is stored");
      Aclida_Value_Support.Add_Accepted (Arg.all, "widget");
      Assert (String_Args.Has_Typed_Value (Arg), "Has_Typed_Value must be True after Add_Value_From_String");
   end Test_Has_Typed_Value_Reflects_Typed_Store;

   ---------------------------------------------------------------------------
   --  Test Case: Help Text Descriptions (FUNC-CS-011)
   ---------------------------------------------------------------------------
   type Help_Description_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_Description_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Help_Description_Test_Case);

   procedure Test_Allowed_Values_Description_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allowed_Values_Description_Contains_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allowed_Character_Description_Uses_Semantic_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allowed_Character_Description_Uses_Semantic_Name_With_Extras
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Value_As_String_Returns_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Value_As_String_Empty_Without_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Help_Description_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help Text Description Tests (FUNC-CS-011)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Help_Description_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allowed_Values_Description_Non_Empty'Access,
          AUnit.Format ("Get_Allowed_Values_Description is non-empty when constraints are active")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allowed_Values_Description_Contains_Bounds'Access,
          AUnit.Format ("Get_Allowed_Values_Description reflects length bounds")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allowed_Character_Description_Uses_Semantic_Name'Access,
          AUnit.Format ("Get_Allowed_Values_Description uses semantic names for recognized character sets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allowed_Character_Description_Uses_Semantic_Name_With_Extras'Access,
          AUnit.Format ("Get_Allowed_Values_Description combines semantic names with extra literal characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Value_As_String_Returns_Default'Access,
          AUnit.Format ("Get_Default_Value_As_String returns the default string")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Value_As_String_Empty_Without_Default'Access,
          AUnit.Format ("Get_Default_Value_As_String is empty when no default set")));
   end Register_Tests;

   --  @relation(FUNC-CS-011)
   procedure Test_Allowed_Values_Description_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg     : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "format");
      Allowed : constant String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      declare
         Desc     : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
         Desc_Str : constant String := Desc;
      begin
         Assert (Desc'Length > 0, "Get_Allowed_Values_Description must be non-empty when Allow_Values is set");
         Assert (Contains (Desc_Str, "'json'"), "Help description must display 'json'");
         Assert (Contains (Desc_Str, "'yaml'"), "Help description must display 'yaml'");
         Assert (Contains (Desc_Str, "'toml'"), "Help description must display 'toml'");
      end;
   end Test_Allowed_Values_Description_Non_Empty;

   --  @relation(FUNC-CS-011)
   procedure Test_Allowed_Values_Description_Contains_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "name");
   begin
      String_Args.Length_In_Range (Arg, Min => 3, Max => 32);
      declare
         Desc     : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
         Desc_Str : constant String := Desc;
      begin
         Assert (Desc_Str'Length > 0, "Get_Allowed_Values_Description must be non-empty with length bounds");
         Assert (Contains (Desc_Str, "3"), "Help description must display the minimum bound");
         Assert (Contains (Desc_Str, "32"), "Help description must display the maximum bound");
      end;
   end Test_Allowed_Values_Description_Contains_Bounds;

   --  @relation(FUNC-CS-011)
   procedure Test_Allowed_Character_Description_Uses_Semantic_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "identifier");
   begin
      String_Args.Allow_Only_Characters (Arg, String_Args.Alphanumeric_Characters);

      declare
         Desc_Str : constant String := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
      begin
         Assert (Contains (Desc_Str, "alphanumeric"), "Help description must use the recognized alphanumeric name");
         Assert
           (not Contains (Desc_Str, "'a'"),
            "Help description must not expand recognized alphanumeric sets into literals");
      end;
   end Test_Allowed_Character_Description_Uses_Semantic_Name;

   --  @relation(FUNC-CS-011)
   procedure Test_Allowed_Character_Description_Uses_Semantic_Name_With_Extras
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "identifier");
   begin
      String_Args.Allow_Only_Characters (Arg, String_Args.Alphanumeric_Characters & "-_");

      declare
         Desc_Str : constant String := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
      begin
         Assert (Contains (Desc_Str, "alphanumeric"), "Help description must keep the semantic base name");
         Assert (Contains (Desc_Str, "'-'"), "Help description must list extra literal characters");
         Assert (Contains (Desc_Str, "'_'"), "Help description must list underscore as an extra literal character");
      end;
   end Test_Allowed_Character_Description_Uses_Semantic_Name_With_Extras;

   --  @relation(FUNC-CS-011)
   procedure Test_Default_Value_As_String_Returns_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => "env", Default => "production");
   begin
      declare
         Def_Str : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Default_Value_As_String (Arg);
      begin
         Assert (Def_Str'Length > 0, "Get_Default_Value_As_String must return non-empty string for 'production'");
         Assert (Def_Str = "production", "Get_Default_Value_As_String must equal 'production'");
      end;
   end Test_Default_Value_As_String_Returns_Default;

   --  @relation(FUNC-CS-011)
   procedure Test_Default_Value_As_String_Empty_Without_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : constant String_Args.Argument_Access := String_Args.Create_Argument (Name => "target");
   begin
      declare
         Def_Str : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Default_Value_As_String (Arg);
      begin
         Assert (Def_Str = "", "Get_Default_Value_As_String must return empty string when no default");
      end;
   end Test_Default_Value_As_String_Empty_Without_Default;

   --  O-U5a-1: a typed constraint reads the value of a set environment variable;
   --  before the fix, Has_Typed_Value was False for every environment variable.
   procedure Test_Typed_Constraint_Reads_Set_Environment_Variable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: unit regression of typed-constraint evaluation on an environment-variable member (fix O-U5a-1)
      pragma Unreferenced (T);
      Mode    : constant String_Args.Argument_Access := String_Args.Create_Environment_Variable (Name => "APP_MODE");
      Target  : constant String_Args.Argument_Access := Make_Option ("output");
      Targets : constant String_Args.Argument_Access_Array := [1 => Target];
      Rule    : constant String_Args.Typed_Rule :=
        String_Args.When_Value_Requires (Option_Instance => Mode, Expected => "json", Required_Args => Targets);
   begin
      Set_Value (Mode, To_String_Type ("json"));
      Assert (String_Args.Has_Typed_Value (Mode), "A set environment variable carries a typed value");
      Assert
        (String_Args.Get_Typed_Value (Mode) = "json",
         "The typed value of a set environment variable is its ingress value");
      Clear_Value (Target);
      Assert (Rule_Fails (Rule), "When_Value_Requires applies to a set environment variable and its target is missing");
      Set_Value (Target, To_String_Type ("out.txt"));
      Assert (Rule_Succeeds (Rule), "When_Value_Requires is satisfied once the target is present");
   end Test_Typed_Constraint_Reads_Set_Environment_Variable;

   --  ADR-0043 D16h: an unset variable whose default is declared carries that default as its typed value.
   procedure Test_Declared_Default_Is_Typed_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: regression test of the typed accessors Has_Typed_Value/Get_Typed_Value (fix O-U5a-1)
      pragma Unreferenced (T);
      Mode : constant String_Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => "APP_MODE", Default => "dev");
   begin
      Assert (String_Args.Has_Typed_Value (Mode), "An unset variable with a declared default is typed");
      Assert
        (String_Args.Get_Typed_Value (Mode) = "dev", "The typed value of an unset variable is its declared default");
      Assert (String_Args.Has_Value (Mode), "An unset variable with a declared default has a value");
      Assert (String_Args.Get_Value (Mode) = "dev", "Get_Value of an unset variable is its declared default");
   end Test_Declared_Default_Is_Typed_Value;

   --  ADR-0043 D16h: a bare occurrence without implicit value binds no declared default.
   procedure Test_Bare_Occurrence_Binds_No_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: unit regression of the typed accessors under the Bare state (fix O-U5a-1)
      pragma Unreferenced (T);
      Opt : constant String_Args.Argument_Access := String_Args.Create_Option (Long_Name => "output", Default => "dev");
   begin
      Assert (String_Args.Has_Typed_Value (Opt), "Before any occurrence the declared default is the typed value");
      Aclida.CLI.Arguments.Set_Value_State (Opt.all, Aclida.CLI.Value_State.Bare);
      Assert
        (not String_Args.Has_Typed_Value (Opt),
         "A bare occurrence without implicit value must not take the declared default");
   end Test_Bare_Occurrence_Binds_No_Declared_Default;

   --  ADR-0043 D16h through the parser: --opt without value, no implicit value, declared default "d".
   procedure Test_Parsed_Bare_Occurrence_Binds_No_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
      App      : constant Aclida_Occurrence_Test_Support.Root.Root_Command_Access :=
        Aclida_Occurrence_Test_Support.New_App;
      Defaults : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;

      function Declared_Option return Aclida.CLI.Arguments.Argument_Access is
      begin
         String_Args.Value_Vectors.Append (Defaults, "d");
         return
           String_Args.Create_Optional_Value_Option
             (Long_Name       => "opt",
              Description     => "opt",
              Implicit_Values => String_Args.No_Implicit_Values,
              Defaults        => Defaults);
      end Declared_Option;

      Opt : constant Aclida.CLI.Arguments.Argument_Access := Declared_Option;
   begin
      Aclida_Occurrence_Test_Support.Root.Add_Option (App, Opt);
      Assert
        (Natural (Aclida_Occurrence_Test_Support.Root.Run (App, Aclida_Occurrence_Test_Support.Argv ("--opt")))
         = Natural (Aclida_Occurrence_Test_Support.Root.Exit_Success),
         "A bare occurrence parses");
      Assert
        (Aclida.CLI.Value_State."=" (Aclida.CLI.Arguments.State (Opt), Aclida.CLI.Value_State.Bare),
         "The occurrence is bare");
      Assert
        (Aclida.CLI.Value_Source."=" (Aclida.CLI.Arguments.Get_Value_Source (Opt), Aclida.CLI.Value_Source.CLI),
         "The value source of a bare occurrence is the command line");
      Assert (String_Args.Value_Count (Opt) = 0, "A bare occurrence without implicit value binds nothing");
      Assert
        (not String_Args.Has_Typed_Value (Opt), "The declared default is not the typed value of a bare occurrence");
   end Test_Parsed_Bare_Occurrence_Binds_No_Declared_Default;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Package_Shape_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constructor_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Default_Value_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Builtin_Validation_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Regex_Absence_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constraint_Builder_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Relationship_Helpers_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Captured_Handle_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Help_Description_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Strings_Tests;
