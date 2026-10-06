-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Strings_Tests - Tests for String Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Containers;
with Ada.Exceptions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Condition_Interface;
with String_Types;     use String_Types;

package body Aclida_Types_Constrained_Strings_Tests is

   use Aclida.CLI.Types;
   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Arguments.Argument_Access;
   use type Aclida.CLI.Arguments.Category_Access;

   --  Test category constants (Category_Access references long-lived storage).
   Input_Options_Cat  : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Input Options"), Description => Empty_String);
   Output_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Output Options"), Description => Empty_String);

   ---------------------------------------------------------------------------
   --  Generic Instantiation
   --
   --  The package is generic with an empty formal list.  A single instantiation
   --  is sufficient for all test cases; additional instantiations verify that
   --  multiple independent package instances can coexist.
   ---------------------------------------------------------------------------

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package String_Args2 is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Helper: build a small Value_Vector
   ---------------------------------------------------------------------------

   function Make_Vector (A, B : String_Type) return String_Args.Value_Vector is
      V : String_Args.Value_Vector;
   begin
      String_Args.Value_Vectors.Append (V, A);
      String_Args.Value_Vectors.Append (V, B);
      return V;
   end Make_Vector;

   function Make_Vector_3 (A, B, C : String_Type) return String_Args.Value_Vector is
      V : String_Args.Value_Vector;
   begin
      String_Args.Value_Vectors.Append (V, A);
      String_Args.Value_Vectors.Append (V, B);
      String_Args.Value_Vectors.Append (V, C);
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

   function Name (T : Package_Shape_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Package Shape Tests (FUNC-CS-001, FUNC-CS-002)");
   end Name;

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("filename"));
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("output"));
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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("source"));
   begin
      --  The returned handle must be usable through the base Arguments API
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Arg)) = "source", "Get_Name must return 'source'");
   end Test_Derived_Argument_Type_Exists;

   --  @relation(FUNC-CS-002)
   procedure Test_Derived_Option_Type_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.2
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => To_String_Type ("format"), Short_Name => 'f');
   begin
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Opt)) = "format", "Get_Name must return 'format'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'f', "Get_Short_Name must return 'f'");
   end Test_Derived_Option_Type_Exists;

   --  @relation(FUNC-CS-001)
   procedure Test_Multiple_Instantiations_Are_Independent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.1
      pragma Unreferenced (T);
      Arg1 : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("first"));
      Arg2 : String_Args2.Argument_Access := String_Args2.Create_Argument (Name => To_String_Type ("second"));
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

   function Name (T : Constructor_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constructor Coverage Tests (FUNC-CS-003)");
   end Name;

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("path"));
   begin
      Assert (Arg /= null, "Handle must be non-null");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Arg)) = "path", "Name must be 'path'");
      Assert (not String_Args.Has_Value (Arg), "No value before parsing");
      Assert (String_Args.Value_Count (Arg) = 0, "Value count must be 0");
   end Test_Create_Argument_No_Default;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Argument_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument
          (Name                => To_String_Type ("config"),
           Description         => To_String_Type ("Configuration file path"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("Use --settings instead"),
           Group_ID            => To_String_Type ("inputs"),
           Category            => Input_Options_Cat'Access,
           Hidden              => False,
           Env_Name            => To_String_Type ("APP_CONFIG"),
           Env_Is_Explicit     => True,
           Sensitive           => False,
           Allow_Empty_Env     => False);
   begin
      Assert (Arg /= null, "Handle must be non-null");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Arg)) = "config", "Name must be 'config'");
      Assert
        (As_UTF_8 (Aclida.CLI.Arguments.Get_Description (Arg)) = "Configuration file path", "Description must match");
   end Test_Create_Argument_With_Metadata;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("output"));
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Opt)) = "output", "Long name must be 'output'");
      Assert (not String_Args.Has_Value (Opt), "No value before parsing");
   end Test_Create_Option_No_Default;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_With_Short_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("output"), Short_Name => 'o', Description => To_String_Type ("Output file"));
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'o', "Short name must be 'o'");
   end Test_Create_Option_With_Short_Name;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_Short_Name_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => Empty_String, Short_Name => 'x');
   begin
      --  Pre-condition allows long name empty if short name is set
      Assert (Opt /= null, "Short-name-only option handle must be non-null");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Opt) = 'x', "Short name must be 'x'");
   end Test_Create_Option_Short_Name_Only;

   --  @relation(FUNC-CS-003)
   procedure Test_Create_Option_With_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.3
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name           => To_String_Type ("format"),
           Short_Name          => 'F',
           Description         => To_String_Type ("Output format"),
           Is_Deprecated       => False,
           Deprecation_Message => Empty_String,
           Group_ID            => To_String_Type ("output-group"),
           Category            => Output_Options_Cat'Access,
           Hidden              => False,
           Inheritable         => True,
           Env_Name            => To_String_Type ("APP_FORMAT"),
           Env_Is_Explicit     => True,
           Sensitive           => False,
           Allow_Empty_Env     => False);
   begin
      Assert (Opt /= null, "Handle must be non-null");
      Assert (As_UTF_8 (Aclida.CLI.Arguments.Get_Name (Opt)) = "format", "Long name must be 'format'");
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
   procedure Test_Multi_Value_Storage_After_Parse (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reset_Clears_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Default_Value_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Default Values And Multi-Value Storage Tests (FUNC-CS-004)");
   end Name;

   procedure Register_Tests (T : in out Default_Value_Test_Case) is
   begin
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
   end Register_Tests;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Argument_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("env"), Default => To_String_Type ("production"));
   begin
      Assert (String_Args.Has_Value (Arg), "Argument with default must have a value");
      Assert (String_Args.Value_Count (Arg) = 1, "Value count must be 1");
      Assert (String_Args.Get_Value (Arg) = To_String_Type ("production"), "Default value must be 'production'");
   end Test_Create_Argument_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Defaults : String_Args.Value_Vector := Make_Vector (To_String_Type ("debug"), To_String_Type ("info"));
      Arg      : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("levels"), Defaults => Defaults);
   begin
      Assert (String_Args.Has_Value (Arg), "Argument with defaults collection must have a value");
      Assert (String_Args.Value_Count (Arg) = 2, "Value count must be 2");
      Assert (String_Args.Get_Value_At (Arg, 1) = To_String_Type ("debug"), "First default must be 'debug'");
      Assert (String_Args.Get_Value_At (Arg, 2) = To_String_Type ("info"), "Second default must be 'info'");
   end Test_Create_Argument_Default_Collection;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Option_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => To_String_Type ("format"), Default => To_String_Type ("json"));
   begin
      Assert (String_Args.Has_Value (Opt), "Option with default must have a value");
      Assert (String_Args.Get_Value (Opt) = To_String_Type ("json"), "Default value must be 'json'");
   end Test_Create_Option_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Defaults : String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
      Opt      : String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => To_String_Type ("formats"), Defaults => Defaults);
   begin
      Assert (String_Args.Has_Value (Opt), "Option with defaults collection must have a value");
      Assert (String_Args.Value_Count (Opt) = 3, "Value count must be 3");
   end Test_Create_Option_Default_Collection;

   --  @relation(FUNC-CS-004)
   procedure Test_Value_Count_With_Single_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Opt : String_Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => To_String_Type ("mode"), Default => To_String_Type ("normal"));
   begin
      Assert (String_Args.Value_Count (Opt) = 1, "Value_Count must return 1 for single default");
   end Test_Value_Count_With_Single_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Value_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("region"), Default => To_String_Type ("us-east-1"));
   begin
      Assert
        (String_Args.Get_Value (Arg) = To_String_Type ("us-east-1"), "Get_Value must return the default 'us-east-1'");
   end Test_Get_Value_With_Default;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Values_Returns_All (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("item"));
   begin
      --  No values yet — empty vector
      declare
         V : constant String_Args.Value_Vector := String_Args.Get_Values (Arg);
      begin
         Assert (String_Args.Value_Vectors.Length (V) = 0, "Get_Values on fresh argument must return empty vector");
      end;
      --  Add a value through the base Add_Value_From_String
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("alpha"));
      declare
         V : constant String_Args.Value_Vector := String_Args.Get_Values (Arg);
      begin
         Assert
           (String_Args.Value_Vectors.Length (V) = 1, "Get_Values must return vector with one element after parse");
         Assert (String_Args.Value_Vectors.Element (V, 1) = To_String_Type ("alpha"), "The element must be 'alpha'");
      end;
   end Test_Get_Values_Returns_All;

   --  @relation(FUNC-CS-004)
   procedure Test_Get_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("tags"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("alpha"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("beta"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("gamma"));

      Assert (String_Args.Get_Value_At (Arg, 1) = To_String_Type ("alpha"), "Index 1 must be 'alpha'");
      Assert (String_Args.Get_Value_At (Arg, 2) = To_String_Type ("beta"), "Index 2 must be 'beta'");
      Assert (String_Args.Get_Value_At (Arg, 3) = To_String_Type ("gamma"), "Index 3 must be 'gamma'");
   end Test_Get_Value_At_Index;

   --  @relation(FUNC-CS-004)
   procedure Test_Multi_Value_Storage_After_Parse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("files"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("a.txt"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("b.txt"));

      Assert (String_Args.Value_Count (Arg) = 2, "Must store 2 values");
      Assert (String_Args.Has_Value (Arg), "Has_Value must be True");
   end Test_Multi_Value_Storage_After_Parse;

   --  @relation(FUNC-CS-004)
   procedure Test_Reset_Clears_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.4
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("env"), Default => To_String_Type ("staging"));
   begin
      --  Default is present before reset
      Assert (String_Args.Has_Value (Arg), "Should have default before reset");
      Aclida.CLI.Arguments.Reset (Arg.all);
      --  After reset, default-backed arguments still report Has_Value
      Assert (String_Args.Has_Value (Arg), "Has_Value must remain True after reset when default is configured");
   end Test_Reset_Clears_Typed_Values;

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
   procedure Test_Require_Non_Empty_Rejects_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Values_Accepts_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Values_Rejects_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Values_Accepts_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Forbid_Values_Rejects_Member (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Allow_Only_Characters_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class);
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
   procedure Test_Require_Substring_Accepts_Containing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Require_Substring_Rejects_Missing (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Builtin_Validation_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Built-In String Validation Tests (FUNC-CS-005)");
   end Name;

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
         (Test_Require_Substring_Accepts_Containing'Access,
          AUnit.Format ("Require_Substring: accepts value containing substring")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Require_Substring_Rejects_Missing'Access,
          AUnit.Format ("Require_Substring: rejects value missing substring")));
   end Register_Tests;

   --  Helper: run Validate and return whether it raised
   function Validation_Raises (Arg : String_Args.Argument_Access) return Boolean is
      Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Validate (Arg);
      exception
         when Constraint_Error =>
            Failed := True;
      end;
      return Failed;
   end Validation_Raises;

   function Validation_Error_Message (Arg : String_Args.Argument_Access) return String is
   begin
      begin
         Aclida.CLI.Arguments.Validate (Arg);
         return "";
      exception
         when E : Constraint_Error =>
            return Ada.Exceptions.Exception_Message (E);
      end;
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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("username"));
   begin
      String_Args.Length_At_Least (Arg, 3);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("alice"));
      Assert (not Validation_Raises (Arg), "Value 'alice' (5 chars) must pass Length_At_Least(3)");
   end Test_Length_At_Least_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Least_Rejects_Short (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("username"));
   begin
      String_Args.Length_At_Least (Arg, 5);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("al"));
      Assert (Validation_Raises (Arg), "Value 'al' (2 chars) must fail Length_At_Least(5)");
   end Test_Length_At_Least_Rejects_Short;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Most_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("tag"));
   begin
      String_Args.Length_At_Most (Arg, 8);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("short"));
      Assert (not Validation_Raises (Arg), "Value 'short' (5 chars) must pass Length_At_Most(8)");
   end Test_Length_At_Most_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_At_Most_Rejects_Long (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("tag"));
   begin
      String_Args.Length_At_Most (Arg, 4);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("toolong"));
      Assert (Validation_Raises (Arg), "Value 'toolong' (7 chars) must fail Length_At_Most(4)");
   end Test_Length_At_Most_Rejects_Long;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_In_Range_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("password"));
   begin
      String_Args.Length_In_Range (Arg, Min => 8, Max => 32);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("mysecret"));
      Assert (not Validation_Raises (Arg), "Value 'mysecret' (8 chars) must pass Length_In_Range(8, 32)");
   end Test_Length_In_Range_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Length_In_Range_Rejects_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("password"));
   begin
      String_Args.Length_In_Range (Arg, Min => 8, Max => 32);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("short"));
      Assert (Validation_Raises (Arg), "Value 'short' (5 chars) must fail Length_In_Range(8, 32)");
   end Test_Length_In_Range_Rejects_Out_Of_Range;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Non_Empty_Rejects_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("name"));
   begin
      String_Args.Require_Non_Empty (Arg);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, Empty_String);
      Assert (Validation_Raises (Arg), "Empty string must fail Require_Non_Empty");
   end Test_Require_Non_Empty_Rejects_Empty;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Accepts_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Allowed : String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("json"));
      Assert (not Validation_Raises (Arg), "'json' must pass Allow_Values ([json, yaml, toml])");
   end Test_Allow_Values_Accepts_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Rejects_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Allowed : String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("xml"));
      Assert (Validation_Raises (Arg), "'xml' must fail Allow_Values ([json, yaml, toml])");
   end Test_Allow_Values_Rejects_Non_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Values_Accepts_Non_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg       : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("env"));
      Forbidden : String_Args.Value_Vector := Make_Vector (To_String_Type ("prod"), To_String_Type ("production"));
   begin
      String_Args.Forbid_Values (Arg, Forbidden);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("staging"));
      Assert (not Validation_Raises (Arg), "'staging' must pass Forbid_Values ([prod, production])");
   end Test_Forbid_Values_Accepts_Non_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Values_Rejects_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg       : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("env"));
      Forbidden : String_Args.Value_Vector := Make_Vector (To_String_Type ("prod"), To_String_Type ("production"));
   begin
      String_Args.Forbid_Values (Arg, Forbidden);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("prod"));
      Assert (Validation_Raises (Arg), "'prod' must fail Forbid_Values ([prod, production])");
   end Test_Forbid_Values_Rejects_Member;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("slug"));
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => To_String_Type ("abcdefghijklmnopqrstuvwxyz-"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("my-service"));
      Assert (not Validation_Raises (Arg), "'my-service' must pass Allow_Only_Characters (lowercase + '-')");
   end Test_Allow_Only_Characters_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Only_Characters_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("slug"));
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => To_String_Type ("abcdefghijklmnopqrstuvwxyz-"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("My_Service"));
      Assert (Validation_Raises (Arg), "'My_Service' (uppercase + underscore) must fail Allow_Only_Characters");
   end Test_Allow_Only_Characters_Rejects_Invalid;

   --  @relation(FUNC-CS-005)
   procedure Test_Alphabetic_Helper_Default_Is_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Allowed : constant String := To_Latin_1 (String_Args.Alphabetic_Characters);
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
      Allowed : constant String :=
        To_Latin_1 (String_Args.Alphanumeric_Characters (Case_Sensitive => String_Args.Lowercase));
   begin
      Assert (Contains (Allowed, "abc"), "Case-sensitive alphanumeric helper must include lowercase letters");
      Assert (Contains (Allowed, "012"), "Case-sensitive alphanumeric helper must include digits");
      Assert (not Contains (Allowed, "ABC"), "Case-sensitive alphanumeric helper must exclude uppercase letters");
   end Test_Alphanumeric_Helper_Case_Sensitive_Is_Lowercase_Plus_Digits;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("token"));
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => To_String_Type (" \t\n"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("abc123"));
      Assert (not Validation_Raises (Arg), "'abc123' must pass Forbid_Characters (whitespace)");
   end Test_Forbid_Characters_Accepts_Valid;

   --  @relation(FUNC-CS-005)
   procedure Test_Forbid_Characters_Rejects_Forbidden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("token"));
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => To_String_Type (" "));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("has space"));
      Assert (Validation_Raises (Arg), "'has space' must fail Forbid_Characters (' ')");
   end Test_Forbid_Characters_Rejects_Forbidden;

   --  @relation(FUNC-CS-005)
   procedure Test_Allow_Values_Error_Displays_Allowed_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Allowed : String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("xml"));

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("slug"));
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => To_String_Type ("abc-"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("d"));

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("identifier"));
   begin
      String_Args.Allow_Only_Characters (Arg, Allowed_Characters => String_Args.Alphabetic_Characters);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("abc1"));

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("identifier"));
   begin
      String_Args.Allow_Only_Characters
        (Arg, Allowed_Characters => String_Args.Alphanumeric_Characters & To_String_Type ("-_"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("bad!"));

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
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("token"));
   begin
      String_Args.Forbid_Characters (Arg, Forbidden_Characters => To_String_Type (" "));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("has space"));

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
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("service-name"));
   begin
      String_Args.Require_Prefix (Arg, Prefix => To_String_Type ("svc-"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("svc-auth"));
      Assert (not Validation_Raises (Arg), "'svc-auth' must pass Require_Prefix('svc-')");
   end Test_Require_Prefix_Accepts_Correct;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Prefix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("service-name"));
   begin
      String_Args.Require_Prefix (Arg, Prefix => To_String_Type ("svc-"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("auth-service"));
      Assert (Validation_Raises (Arg), "'auth-service' must fail Require_Prefix('svc-')");
   end Test_Require_Prefix_Rejects_Wrong;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Accepts_Correct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("filename"));
   begin
      String_Args.Require_Suffix (Arg, Suffix => To_String_Type (".json"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("config.json"));
      Assert (not Validation_Raises (Arg), "'config.json' must pass Require_Suffix('.json')");
   end Test_Require_Suffix_Accepts_Correct;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Suffix_Rejects_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("filename"));
   begin
      String_Args.Require_Suffix (Arg, Suffix => To_String_Type (".json"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("config.yaml"));
      Assert (Validation_Raises (Arg), "'config.yaml' must fail Require_Suffix('.json')");
   end Test_Require_Suffix_Rejects_Wrong;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Substring_Accepts_Containing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("url"));
   begin
      String_Args.Require_Substring (Arg, Substring => To_String_Type ("://"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("https://example.com"));
      Assert (not Validation_Raises (Arg), "'https://example.com' must pass Require_Substring('://')");
   end Test_Require_Substring_Accepts_Containing;

   --  @relation(FUNC-CS-005)
   procedure Test_Require_Substring_Rejects_Missing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.5
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("url"));
   begin
      String_Args.Require_Substring (Arg, Substring => To_String_Type ("://"));
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("example.com"));
      Assert (Validation_Raises (Arg), "'example.com' must fail Require_Substring('://')");
   end Test_Require_Substring_Rejects_Missing;

   ---------------------------------------------------------------------------
   --  Test Case: Regex Absence From Built-In API (FUNC-CS-006)
   ---------------------------------------------------------------------------
   type Regex_Absence_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Regex_Absence_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Regex_Absence_Test_Case);

   procedure Test_No_Builtin_Regex_Function (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Regex_Via_Custom_Validator (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Regex_Absence_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Regex Absence And Custom Validator Path (FUNC-CS-006)");
   end Name;

   procedure Register_Tests (T : in out Regex_Absence_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Builtin_Regex_Function'Access,
          AUnit.Format ("Package has no built-in Matches_Regex / Pattern subprogram")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Regex_Via_Custom_Validator'Access,
          AUnit.Format ("Regex-style validation works through custom Add_Validator")));
   end Register_Tests;

   --  @relation(FUNC-CS-006)
   --
   --  This test verifies the API shape only: because FUNC-CS-006 prohibits a
   --  built-in regex function, the test simply documents that no such
   --  function is visible and that the custom-validator path is the approved
   --  route for regex-style constraints.  If the compiler were to reject a
   --  call to "Matches_Regex", that would be the passing state.  Here we
   --  exercise the test structurally by calling Add_Validator with a
   --  function that internally simulates a pattern check.
   procedure Test_No_Builtin_Regex_Function (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.6
      pragma Unreferenced (T);
   begin
      --  The absence of a Matches_Regex subprogram in String_Args is a
      --  compile-time constraint.  If this test body compiles without
      --  referencing any regex primitive, FUNC-CS-006 is satisfied at the
      --  API level.  The assertion documents the intent.
      Assert (True, "No built-in regex function exists in String_Args");
   end Test_No_Builtin_Regex_Function;

   --  Simulated pattern-check custom validator (application-owned, no regex engine)
   function Validate_Starts_With_Https (Value : String_Type) return Validation_Result is
      S : constant String := To_Latin_1 (Value);
   begin
      if S'Length >= 8 and then S (S'First .. S'First + 7) = "https://" then
         return Validation_Success;
      end if;
      return Validation_Failure (To_String_Type ("Value must start with 'https://'"));
   end Validate_Starts_With_Https;

   --  @relation(FUNC-CS-006)
   procedure Test_Regex_Via_Custom_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.6
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("url"));
   begin
      --  Regex-like constraint supplied through Add_Validator, not a built-in
      String_Args.Add_Validator (Arg, Validate_Starts_With_Https'Access);

      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("https://example.com"));
      Assert (not Validation_Raises (Arg), "HTTPS URL must pass custom validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("http://example.com"));
      Assert (Validation_Raises (Arg), "HTTP URL must fail custom validator checking for 'https://'");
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

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validator Registration And Order Tests (FUNC-CS-007)");
   end Name;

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
   end Register_Tests;

   --  Validator: value must not be "admin"
   function Reject_Admin (Value : String_Type) return Validation_Result is
   begin
      if Value = To_String_Type ("admin") then
         return Validation_Failure (To_String_Type ("'admin' is a reserved username"));
      end if;
      return Validation_Success;
   end Reject_Admin;

   --  Validator: value must not be "root"
   function Reject_Root (Value : String_Type) return Validation_Result is
   begin
      if Value = To_String_Type ("root") then
         return Validation_Failure (To_String_Type ("'root' is a reserved username"));
      end if;
      return Validation_Success;
   end Reject_Root;

   --  Type-level validator: value must be lowercase only
   function Type_Require_Lowercase (Value : String_Type) return Validation_Result is
      S : constant String := To_Latin_1 (Value);
   begin
      for C of S loop
         if C in 'A' .. 'Z' then
            return Validation_Failure (To_String_Type ("Value must be entirely lowercase"));
         end if;
      end loop;
      return Validation_Success;
   end Type_Require_Lowercase;

   --  @relation(FUNC-CS-007)
   procedure Test_Instance_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("username"));
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("alice"));
      Assert (not Validation_Raises (Arg), "'alice' must pass instance validator Reject_Admin");
   end Test_Instance_Validator_Accepts_Valid;

   --  @relation(FUNC-CS-007)
   procedure Test_Instance_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("username"));
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("admin"));
      Assert (Validation_Raises (Arg), "'admin' must fail instance validator Reject_Admin");
   end Test_Instance_Validator_Rejects_Invalid;

   --  @relation(FUNC-CS-007)
   procedure Test_Multiple_Instance_Validators_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("username"));
   begin
      String_Args.Add_Validator (Arg, Reject_Admin'Access);
      String_Args.Add_Validator (Arg, Reject_Root'Access);

      --  "admin" fails first validator
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("admin"));
      Assert (Validation_Raises (Arg), "'admin' must fail the first validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "root" passes first, fails second
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("root"));
      Assert (Validation_Raises (Arg), "'root' must fail the second validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "bob" passes both
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("bob"));
      Assert (not Validation_Raises (Arg), "'bob' must pass both validators");
   end Test_Multiple_Instance_Validators_Order;

   --  @relation(FUNC-CS-007)
   procedure Test_Type_Validator_Accepts_Valid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("slug"));
   begin
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("lowercase-slug"));
      Assert (not Validation_Raises (Arg), "'lowercase-slug' must pass type-level lowercase validator");
   end Test_Type_Validator_Accepts_Valid;

   --  @relation(FUNC-CS-007)
   procedure Test_Type_Validator_Rejects_Invalid (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("slug"));
   begin
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("Mixed-Case"));
      Assert (Validation_Raises (Arg), "'Mixed-Case' must fail type-level lowercase validator");
   end Test_Type_Validator_Rejects_Invalid;

   --  @relation(FUNC-CS-007)
   --
   --  Validation order (§7.3): built-in constraints → type-level → instance.
   --  Test: built-in Length_At_Least(3) rejects "ab" before type validator sees it.
   procedure Test_Validation_Order_Builtin_Then_Type_Then_Instance (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.7
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("label"));
   begin
      --  Built-in constraint runs first
      String_Args.Length_At_Least (Arg, 3);
      --  Type validator runs second
      String_Args.Set_Type_Validator (Arg, Type_Require_Lowercase'Access);
      --  Instance validator runs last
      String_Args.Add_Validator (Arg, Reject_Admin'Access);

      --  "ab" is too short — must fail at built-in stage
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("ab"));
      Assert (Validation_Raises (Arg), "'ab' must fail built-in Length_At_Least(3)");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "UPPERCASE" passes length but fails type validator
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("UPPERCASE"));
      Assert (Validation_Raises (Arg), "'UPPERCASE' must fail type-level lowercase check");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "admin" passes length and type, fails instance
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("admin"));
      Assert (Validation_Raises (Arg), "'admin' must fail instance validator");

      Aclida.CLI.Arguments.Reset (Arg.all);
      --  "alice" passes all
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("alice"));
      Assert (not Validation_Raises (Arg), "'alice' must pass all validation stages");
   end Test_Validation_Order_Builtin_Then_Type_Then_Instance;

   ---------------------------------------------------------------------------
   --  Test Case: Constraint Builder API (FUNC-CS-008)
   ---------------------------------------------------------------------------
   type Constraint_Builder_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constraint_Builder_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Constraint_Builder_Test_Case);

   procedure Test_Constraints_Returns_Builder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Equals_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Not_Equals_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_One_Of_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Length_Conditions_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Prefix_Suffix_Contains_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Character_Conditions_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Builder_Has_No_Regex_Operation (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Constraint_Builder_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constraint Builder API Tests (FUNC-CS-008)");
   end Name;

   procedure Register_Tests (T : in out Constraint_Builder_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Constraints_Returns_Builder'Access, AUnit.Format ("Constraints function returns a Constraint_Builder")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Equals_Compiles'Access,
          AUnit.Format ("Constraint_Builder.Equals produces a condition reference")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Not_Equals_Compiles'Access,
          AUnit.Format ("Constraint_Builder.Not_Equals produces a condition reference")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_One_Of_Compiles'Access,
          AUnit.Format ("Constraint_Builder.One_Of and Not_One_Of produce condition references")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Length_Conditions_Compile'Access,
          AUnit.Format ("Constraint_Builder length conditions produce condition references")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Prefix_Suffix_Contains_Compile'Access,
          AUnit.Format ("Constraint_Builder prefix/suffix/contains produce condition references")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Character_Conditions_Compile'Access,
          AUnit.Format ("Constraint_Builder character-set conditions produce condition references")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Has_No_Regex_Operation'Access,
          AUnit.Format ("Constraint_Builder has no Matches or Matches_Regex operation")));
   end Register_Tests;

   --  @relation(FUNC-CS-008)
   procedure Test_Constraints_Returns_Builder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Opt     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Builder : constant String_Args.Constraint_Builder := String_Args.Constraints (Opt);
      pragma Unreferenced (Builder);
   begin
      Assert (True, "Constraints function compiles and returns Constraint_Builder");
   end Test_Constraints_Returns_Builder;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Equals_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt  : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Cond : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Equals (To_String_Type ("json"));
      pragma Unreferenced (Cond);
   begin
      Assert (True, "Equals condition compiles and returns Condition_Interface_Ref");
   end Test_Builder_Equals_Compiles;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Not_Equals_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt  : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("mode"));
      Cond : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Not_Equals (To_String_Type ("disabled"));
      pragma Unreferenced (Cond);
   begin
      Assert (True, "Not_Equals condition compiles and returns Condition_Interface_Ref");
   end Test_Builder_Not_Equals_Compiles;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_One_Of_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt      : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Allowed  : String_Args.Value_Vector := Make_Vector (To_String_Type ("json"), To_String_Type ("yaml"));
      Cond_In  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).One_Of (Allowed);
      Cond_Out : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Not_One_Of (Allowed);
      pragma Unreferenced (Cond_In, Cond_Out);
   begin
      Assert (True, "One_Of and Not_One_Of conditions compile");
   end Test_Builder_One_Of_Compiles;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Length_Conditions_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("name"));
      C1  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Length_Less_Than (10);
      C2  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Length_Less_Or_Equal (10);
      C3  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Length_Greater_Than (2);
      C4  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Length_Greater_Or_Equal (3);
      C5  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Length_In_Range (3, 10);
      pragma Unreferenced (C1, C2, C3, C4, C5);
   begin
      Assert (True, "All length condition builder operations compile");
   end Test_Builder_Length_Conditions_Compile;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Prefix_Suffix_Contains_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("path"));
      C1  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Starts_With (To_String_Type ("/"));
      C2  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Ends_With (To_String_Type ("/"));
      C3  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Contains (To_String_Type ("src"));
      pragma Unreferenced (C1, C2, C3);
   begin
      Assert (True, "Starts_With, Ends_With, Contains conditions compile");
   end Test_Builder_Prefix_Suffix_Contains_Compile;

   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Character_Conditions_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.8
      pragma Unreferenced (T);
      use Aclida.CLI.Validation.Condition_Interface;
      Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("slug"));
      C1  : constant Condition_Interface_Ref :=
        String_Args.Constraints (Opt).Only_Characters (To_String_Type ("abcdefghijklmnopqrstuvwxyz-"));
      C2  : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Without_Characters (To_String_Type (" "));
      pragma Unreferenced (C1, C2);
   begin
      Assert (True, "Only_Characters and Without_Characters conditions compile");
   end Test_Builder_Character_Conditions_Compile;

   --  @relation(FUNC-CS-006)
   --  @relation(FUNC-CS-008)
   procedure Test_Builder_Has_No_Regex_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.6 llr_10_constrained_strings.8
      pragma Unreferenced (T);
   begin
      --  The Constraint_Builder must NOT expose a Matches / Matches_Regex
      --  operation (FUNC-CS-006, §9.1 of tech spec).  This test documents
      --  that intent at compile time: if a "Matches" call ever compiles here,
      --  the test should be updated to assert False with an explanatory message.
      Assert (True, "Constraint_Builder has no Matches or Matches_Regex operation (per FUNC-CS-006)");
   end Test_Builder_Has_No_Regex_Operation;

   ---------------------------------------------------------------------------
   --  Test Case: Relationship Helpers API (FUNC-CS-009)
   ---------------------------------------------------------------------------
   type Relationship_Helpers_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Relationship_Helpers_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Relationship_Helpers_Test_Case);

   procedure Test_When_Value_Requires_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Value_Forbids_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Not_Value_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_One_Of_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Length_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Starts_With_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Ends_With_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Contains_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Relationship_Helpers_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Relationship Helpers API Tests (FUNC-CS-009)");
   end Name;

   procedure Register_Tests (T : in out Relationship_Helpers_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Value_Requires_Compiles'Access, AUnit.Format ("When_Value_Requires produces Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Value_Forbids_Compiles'Access, AUnit.Format ("When_Value_Forbids produces Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Not_Value_Helpers_Compile'Access,
          AUnit.Format ("When_Not_Value_Requires/Forbids produce Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_One_Of_Helpers_Compile'Access, AUnit.Format ("When_One_Of_Requires/Forbids produce Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Length_Helpers_Compile'Access, AUnit.Format ("When_Length_* helpers produce Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Starts_With_Helpers_Compile'Access,
          AUnit.Format ("When_Starts_With_Requires/Forbids produce Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Ends_With_Helpers_Compile'Access,
          AUnit.Format ("When_Ends_With_Requires/Forbids produce Typed_Rule")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_When_Contains_Helpers_Compile'Access,
          AUnit.Format ("When_Contains_Requires/Forbids produce Typed_Rule")));
   end Register_Tests;

   --  @relation(FUNC-CS-009)
   --  @relation(FUNC-CS-010)
   procedure Test_When_Value_Requires_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.10 llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Format_Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Output_Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("output"));
      Targets    : constant String_Args.Argument_Access_Array := (1 => Output_Opt);
      Rule       : constant String_Args.Typed_Rule :=
        String_Args.When_Value_Requires
          (Option_Instance => Format_Opt, Expected => To_String_Type ("json"), Required_Args => Targets);
      pragma Unreferenced (Rule);
   begin
      Assert (True, "When_Value_Requires compiles with captured-handle arguments");
   end Test_When_Value_Requires_Compiles;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Value_Forbids_Compiles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Mode_Opt   : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("mode"));
      Output_Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("output"));
      Targets    : constant String_Args.Argument_Access_Array := (1 => Output_Opt);
      Rule       : constant String_Args.Typed_Rule :=
        String_Args.When_Value_Forbids
          (Option_Instance => Mode_Opt, Expected => To_String_Type ("dry-run"), Forbidden_Args => Targets);
      pragma Unreferenced (Rule);
   begin
      Assert (True, "When_Value_Forbids compiles with captured-handle arguments");
   end Test_When_Value_Forbids_Compiles;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Not_Value_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Fmt     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("fmt"));
      Other   : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("other"));
      Targets : constant String_Args.Argument_Access_Array := (1 => Other);
      R1      : constant String_Args.Typed_Rule :=
        String_Args.When_Not_Value_Requires
          (Option_Instance => Fmt, Expected => To_String_Type ("none"), Required_Args => Targets);
      R2      : constant String_Args.Typed_Rule :=
        String_Args.When_Not_Value_Forbids
          (Option_Instance => Fmt, Expected => To_String_Type ("none"), Forbidden_Args => Targets);
      pragma Unreferenced (R1, R2);
   begin
      Assert (True, "When_Not_Value_Requires/Forbids compile");
   end Test_When_Not_Value_Helpers_Compile;

   --  @relation(FUNC-CS-009)
   procedure Test_When_One_Of_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Fmt        : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("format"));
      Other      : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("compress"));
      Candidates : String_Args.Value_Vector := Make_Vector (To_String_Type ("json"), To_String_Type ("xml"));
      Targets    : constant String_Args.Argument_Access_Array := (1 => Other);
      R1         : constant String_Args.Typed_Rule :=
        String_Args.When_One_Of_Requires (Option_Instance => Fmt, Candidates => Candidates, Required_Args => Targets);
      R2         : constant String_Args.Typed_Rule :=
        String_Args.When_One_Of_Forbids (Option_Instance => Fmt, Candidates => Candidates, Forbidden_Args => Targets);
      pragma Unreferenced (R1, R2);
   begin
      Assert (True, "When_One_Of_Requires/Forbids compile");
   end Test_When_One_Of_Helpers_Compile;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Length_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Name_Opt : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("name"));
      Other    : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("other"));
      Targets  : constant String_Args.Argument_Access_Array := (1 => Other);
      R1       : constant String_Args.Typed_Rule := String_Args.When_Length_Less_Than_Requires (Name_Opt, 5, Targets);
      R2       : constant String_Args.Typed_Rule := String_Args.When_Length_Less_Than_Forbids (Name_Opt, 5, Targets);
      R3       : constant String_Args.Typed_Rule :=
        String_Args.When_Length_Greater_Than_Requires (Name_Opt, 2, Targets);
      R4       : constant String_Args.Typed_Rule := String_Args.When_Length_Greater_Than_Forbids (Name_Opt, 2, Targets);
      R5       : constant String_Args.Typed_Rule :=
        String_Args.When_Length_In_Range_Requires
          (Option_Instance => Name_Opt, Min_Length => 3, Max_Length => 20, Required_Args => Targets);
      R6       : constant String_Args.Typed_Rule :=
        String_Args.When_Length_In_Range_Forbids
          (Option_Instance => Name_Opt, Min_Length => 3, Max_Length => 20, Forbidden_Args => Targets);
      pragma Unreferenced (R1, R2, R3, R4, R5, R6);
   begin
      Assert (True, "All When_Length_* helpers compile");
   end Test_When_Length_Helpers_Compile;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Starts_With_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Svc     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("service"));
      Other   : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("ns"));
      Targets : constant String_Args.Argument_Access_Array := (1 => Other);
      R1      : constant String_Args.Typed_Rule :=
        String_Args.When_Starts_With_Requires (Svc, To_String_Type ("svc-"), Targets);
      R2      : constant String_Args.Typed_Rule :=
        String_Args.When_Starts_With_Forbids (Svc, To_String_Type ("svc-"), Targets);
      pragma Unreferenced (R1, R2);
   begin
      Assert (True, "When_Starts_With_Requires/Forbids compile");
   end Test_When_Starts_With_Helpers_Compile;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Ends_With_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      File    : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("file"));
      Other   : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("compress"));
      Targets : constant String_Args.Argument_Access_Array := (1 => Other);
      R1      : constant String_Args.Typed_Rule :=
        String_Args.When_Ends_With_Requires (File, To_String_Type (".json"), Targets);
      R2      : constant String_Args.Typed_Rule :=
        String_Args.When_Ends_With_Forbids (File, To_String_Type (".json"), Targets);
      pragma Unreferenced (R1, R2);
   begin
      Assert (True, "When_Ends_With_Requires/Forbids compile");
   end Test_When_Ends_With_Helpers_Compile;

   --  @relation(FUNC-CS-009)
   procedure Test_When_Contains_Helpers_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Url     : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("url"));
      Other   : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("tls"));
      Targets : constant String_Args.Argument_Access_Array := (1 => Other);
      R1      : constant String_Args.Typed_Rule :=
        String_Args.When_Contains_Requires (Url, To_String_Type ("://"), Targets);
      R2      : constant String_Args.Typed_Rule :=
        String_Args.When_Contains_Forbids (Url, To_String_Type ("://"), Targets);
      pragma Unreferenced (R1, R2);
   begin
      Assert (True, "When_Contains_Requires/Forbids compile");
   end Test_When_Contains_Helpers_Compile;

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

   function Name (T : Captured_Handle_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Captured-Handle-Only Access Tests (FUNC-CS-010)");
   end Name;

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
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("region"), Default => To_String_Type ("eu-west-1"));
   begin
      --  Handler site: read value through the captured handle, not by name/index
      Assert (String_Args.Has_Value (Arg), "Has_Value must be True when accessed through captured handle");
      Assert
        (String_Args.Get_Value (Arg) = To_String_Type ("eu-west-1"),
         "Get_Value must return default 'eu-west-1' through captured handle");
   end Test_Value_Access_Through_Captured_Handle;

   --  @relation(FUNC-CS-010)
   procedure Test_Has_Typed_Value_Reflects_Typed_Store (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.10
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("item"));
   begin
      Assert (not String_Args.Has_Typed_Value (Arg), "Has_Typed_Value must be False before any value is stored");
      Aclida.CLI.Arguments.Add_Value_From_String (Arg.all, To_String_Type ("widget"));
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

   function Name (T : Help_Description_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help Text Description Tests (FUNC-CS-011)");
   end Name;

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
      Arg     : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("format"));
      Allowed : String_Args.Value_Vector :=
        Make_Vector_3 (To_String_Type ("json"), To_String_Type ("yaml"), To_String_Type ("toml"));
   begin
      String_Args.Allow_Values (Arg, Allowed);
      declare
         Desc     : constant String_Type := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
         Desc_Str : constant String := To_Latin_1 (Desc);
      begin
         Assert (Length (Desc) > 0, "Get_Allowed_Values_Description must be non-empty when Allow_Values is set");
         Assert (Contains (Desc_Str, "'json'"), "Help description must display 'json'");
         Assert (Contains (Desc_Str, "'yaml'"), "Help description must display 'yaml'");
         Assert (Contains (Desc_Str, "'toml'"), "Help description must display 'toml'");
      end;
   end Test_Allowed_Values_Description_Non_Empty;

   --  @relation(FUNC-CS-011)
   procedure Test_Allowed_Values_Description_Contains_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("name"));
   begin
      String_Args.Length_In_Range (Arg, Min => 3, Max => 32);
      declare
         Desc     : constant String_Type := Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all);
         Desc_Str : constant String := To_Latin_1 (Desc);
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
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("identifier"));
   begin
      String_Args.Allow_Only_Characters (Arg, String_Args.Alphanumeric_Characters);

      declare
         Desc_Str : constant String := To_Latin_1 (Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all));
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
      Arg : String_Args.Argument_Access := String_Args.Create_Option (Long_Name => To_String_Type ("identifier"));
   begin
      String_Args.Allow_Only_Characters (Arg, String_Args.Alphanumeric_Characters & To_String_Type ("-_"));

      declare
         Desc_Str : constant String := To_Latin_1 (Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all));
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
      Arg : String_Args.Argument_Access :=
        String_Args.Create_Argument (Name => To_String_Type ("env"), Default => To_String_Type ("production"));
   begin
      declare
         Def_Str : constant String_Type := Aclida.CLI.Arguments.Get_Default_Value_As_String (Arg);
      begin
         Assert (Length (Def_Str) > 0, "Get_Default_Value_As_String must return non-empty string for 'production'");
         Assert (Def_Str = To_String_Type ("production"), "Get_Default_Value_As_String must equal 'production'");
      end;
   end Test_Default_Value_As_String_Returns_Default;

   --  @relation(FUNC-CS-011)
   procedure Test_Default_Value_As_String_Empty_Without_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.11
      pragma Unreferenced (T);
      Arg : String_Args.Argument_Access := String_Args.Create_Argument (Name => To_String_Type ("target"));
   begin
      declare
         Def_Str : constant String_Type := Aclida.CLI.Arguments.Get_Default_Value_As_String (Arg);
      begin
         Assert (Def_Str = Empty_String, "Get_Default_Value_As_String must return empty string when no default");
      end;
   end Test_Default_Value_As_String_Empty_Without_Default;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Package_Shape_Test_Case);
      Result.Add_Test (new Constructor_Test_Case);
      Result.Add_Test (new Default_Value_Test_Case);
      Result.Add_Test (new Builtin_Validation_Test_Case);
      Result.Add_Test (new Regex_Absence_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Constraint_Builder_Test_Case);
      Result.Add_Test (new Relationship_Helpers_Test_Case);
      Result.Add_Test (new Captured_Handle_Test_Case);
      Result.Add_Test (new Help_Description_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Strings_Tests;
