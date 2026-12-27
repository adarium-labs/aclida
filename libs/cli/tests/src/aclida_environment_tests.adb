-------------------------------------------------------------------------------
--  Aclida_Environment_Tests - Unit Tests for Aclida.CLI.Environment (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-SHELL-002)
--    @relation(FUNC-SHELL-002-A)
--    @relation(FUNC-SHELL-002-B)
--    @relation(FUNC-SHELL-002-F)
--    @relation(FUNC-SHELL-002-H)

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with Ada.Containers;
with Ada.Environment_Variables;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Environment;

package body Aclida_Environment_Tests is

   package Env renames Aclida.CLI.Environment;
   use type Ada.Containers.Count_Type;
   use type Env.Env_Source;

   --  Convenience rename
   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Test Case: Env_Source / Read (FUNC-SHELL-002-F)
   ---------------------------------------------------------------------------

   type Env_Source_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Source_Test) return AUnit.Message_String;

   --  Test seams: the effective names through the UTF-8 API, returned as String_Type.
   function Derive_Name (Long_Name, Prefix : String) return String_Type
   is (To_String_Type (Env.Derive_Env_Name (Long_Name, Prefix)));

   function Resolve_Name (Long_Name, Prefix, Env_Name : String; Env_Is_Explicit : Boolean) return String_Type
   is (To_String_Type (Env.Resolve_Effective_Name (Long_Name, Prefix, Env_Name, Env_Is_Explicit)));

   overriding
   procedure Register_Tests (T : in out Env_Source_Test);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Read_Returns_Unset_When_Variable_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F) @relation(FUNC-SHELL-002-A)
   procedure Test_Read_Returns_Present_With_Value_When_Variable_Set (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Read_Present_Value_Matches_Set_Content (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Source_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env_Source / Read Tests (FUNC-SHELL-002-F)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Source_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Read_Returns_Unset_When_Variable_Absent'Access,
          AUnit.Format ("Read: absent variable yields Source = Unset"))); --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String'Access,
          AUnit.Format ("Read: empty-string variable yields Source = Empty"))); --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Read_Returns_Present_With_Value_When_Variable_Set'Access,
          AUnit.Format ("Read: non-empty variable yields Source = Present"))); --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Read_Present_Value_Matches_Set_Content'Access,
          AUnit.Format ("Read: Present value field matches environment content"))); --  @relation(FUNC-SHELL-002-F)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Read_Returns_Unset_When_Variable_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.3
      pragma Unreferenced (T);
      --  Arrange: ensure the variable is absent
      Var_Name : constant String := "ACLIDA_TEST_ABSENT_VAR_12345";
   begin
      if Ada.Environment_Variables.Exists (Var_Name) then
         Ada.Environment_Variables.Clear (Var_Name);
      end if;
      --  Act
      declare
         Reading : constant Env.Env_Reading := Env.Read (Var_Name);
      begin
         --  Assert
         Assert (Reading.Source = Env.Unset, "Source must be Unset when variable is absent from environment");
      end;
   end Test_Read_Returns_Unset_When_Variable_Absent;

   --  -------------------------------------------------------------------------

   procedure Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.3
      pragma Unreferenced (T);
      Var_Name : constant String := "ACLIDA_TEST_EMPTY_VAR_12345";
   begin
      --  Arrange
      Ada.Environment_Variables.Set (Var_Name, "");
      --  Act
      declare
         Reading : constant Env.Env_Reading := Env.Read (Var_Name);
      begin
         --  Assert
         Assert (Reading.Source = Env.Empty, "Source must be Empty when variable is set to empty string");
      end;
      --  Cleanup
      Ada.Environment_Variables.Clear (Var_Name);
   end Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String;

   --  -------------------------------------------------------------------------

   procedure Test_Read_Returns_Present_With_Value_When_Variable_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.3
      pragma Unreferenced (T);
      Var_Name  : constant String := "ACLIDA_TEST_PRESENT_VAR_12345";
      Var_Value : constant String := "hello";
   begin
      --  Arrange
      Ada.Environment_Variables.Set (Var_Name, Var_Value);
      --  Act
      declare
         Reading : constant Env.Env_Reading := Env.Read (Var_Name);
      begin
         --  Assert
         Assert (Reading.Source = Env.Present, "Source must be Present when variable is set to non-empty value");
      end;
      --  Cleanup
      Ada.Environment_Variables.Clear (Var_Name);
   end Test_Read_Returns_Present_With_Value_When_Variable_Set;

   --  -------------------------------------------------------------------------

   procedure Test_Read_Present_Value_Matches_Set_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.3
      pragma Unreferenced (T);
      Var_Name  : constant String := "ACLIDA_TEST_VALUE_VAR_12345";
      Var_Value : constant String := "my-secret-value";
   begin
      --  Arrange
      Ada.Environment_Variables.Set (Var_Name, Var_Value);
      --  Act
      declare
         Reading : constant Env.Env_Reading := Env.Read (Var_Name);
      begin
         --  Assert
         Assert
           (To_Latin_1 (To_String_Type (Reading.Value)) = Var_Value,
            "Value field must equal the environment variable content");
      end;
      --  Cleanup
      Ada.Environment_Variables.Clear (Var_Name);
   end Test_Read_Present_Value_Matches_Set_Content;

   ---------------------------------------------------------------------------
   --  Test Case: Derive_Env_Name (FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   type Derive_Name_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Derive_Name_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Derive_Name_Test);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Uppercases_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Prepends_Prefix_With_Separator (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Empty_Prefix_No_Separator (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Full_Upper_Sharp_S (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Folds_Accented_Letters (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Non_ASCII_Prefix_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derived_Name_Fits_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Derive_Name_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Derive_Env_Name Tests (FUNC-SHELL-002-B)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Derive_Name_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Uppercases_Long_Name'Access,
          AUnit.Format ("Derive_Env_Name: upper-cases the long name"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores'Access,
          AUnit.Format ("Derive_Env_Name: replaces hyphens with underscores"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Prepends_Prefix_With_Separator'Access,
          AUnit.Format ("Derive_Env_Name: prepends prefix with underscore separator"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Empty_Prefix_No_Separator'Access,
          AUnit.Format ("Derive_Env_Name: no prefix means no leading separator"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Full_Upper_Sharp_S'Access,
          AUnit.Format ("Derive_Env_Name: full upper-casing maps sharp s to SS"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Folds_Accented_Letters'Access,
          AUnit.Format ("Derive_Env_Name: upper-cases accented letters by code point")));
      --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Non_ASCII_Prefix_Octets'Access,
          AUnit.Format ("Derive_Env_Name: a non-ASCII prefix and name derive the exact octets")));
      --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derived_Name_Fits_Bound'Access,
          AUnit.Format ("Derived_Name_Fits: exact at (Natural'Last - 2) / 3 with a prefix of 1")));
      --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty'Access,
          AUnit.Format ("Derive_Env_Name: empty long name returns Empty_String"))); --  @relation(FUNC-SHELL-002-B)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Derive_Env_Name_Uppercases_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type := Derive_Name (Long_Name => "port", Prefix => "");
   begin
      Assert (To_Latin_1 (Result) = "PORT", "Long name 'port' should become 'PORT'");
   end Test_Derive_Env_Name_Uppercases_Long_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type := Derive_Name (Long_Name => "database-url", Prefix => "");
   begin
      Assert
        (To_Latin_1 (Result) = "DATABASE_URL",
         String'("Hyphens in 'database-url' must become underscores: got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores;

   --  -------------------------------------------------------------------------

   procedure Test_Derive_Env_Name_Prepends_Prefix_With_Separator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type := Derive_Name (Long_Name => "database-url", Prefix => "MYAPP");
   begin
      Assert
        (To_Latin_1 (Result) = "MYAPP_DATABASE_URL",
         "With prefix 'MYAPP' and long name 'database-url' expected 'MYAPP_DATABASE_URL', got '"
         & To_Latin_1 (Result)
         & String'("'"));
   end Test_Derive_Env_Name_Prepends_Prefix_With_Separator;

   --  -------------------------------------------------------------------------

   --  Names are built from code points, never from UTF-8 literals (see Test_Alias_Lookup_Non_ASCII_*).
   --  Full upper-casing: the sharp s becomes "SS", so "straße-ß" under prefix APP gives APP_STRASSE_SS.
   procedure Test_Derive_Env_Name_Full_Upper_Sharp_S (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Sharp_S  : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#DF#);
      Long     : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'("stra" & Sharp_S & "e-" & Sharp_S));
      Expected : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'("APP_STRASSE_SS"));
      Result   : constant String_Type := Derive_Name (Long_Name => String_Types.To_UTF_8 (Long), Prefix => "APP");
   begin
      Assert (Result = Expected, "sharp-s name under prefix APP shall derive APP_STRASSE_SS (full upper-casing)");
   end Test_Derive_Env_Name_Full_Upper_Sharp_S;

   --  -------------------------------------------------------------------------

   --  Accented letters upper-case by code point: "été-x" derives "ÉTÉ_X".
   procedure Test_Derive_Env_Name_Folds_Accented_Letters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      E_Acute  : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      C_Acute  : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#C9#);
      Long     : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'(E_Acute & "t" & E_Acute & "-x"));
      Expected : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'(C_Acute & "T" & C_Acute & "_X"));
      Result   : constant String_Type := Derive_Name (Long_Name => String_Types.To_UTF_8 (Long), Prefix => "");
   begin
      Assert
        (Result = Expected, "accented name shall derive the code-point upper-case spelling of 'e-acute t e-acute _X'");
   end Test_Derive_Env_Name_Folds_Accented_Letters;

   --  -------------------------------------------------------------------------

   --  The octets of the result are compared: prefix "PR" & U+00C9 & "FIXE" and name "stra" & U+00DF & "e" give
   --  "PR" & U+00C9 & "FIXE_STRASSE" (full upper-casing, separator, prefix kept as given).
   procedure Test_Derive_Env_Name_Non_ASCII_Prefix_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      E_Acute_Upper : constant String := [Character'Val (16#C3#), Character'Val (16#89#)];
      Sharp_S       : constant String := [Character'Val (16#C3#), Character'Val (16#9F#)];
      Prefix        : constant String := "PR" & E_Acute_Upper & "FIXE";
      Long          : constant String := "stra" & Sharp_S & "e";
      Expected      : constant String := Prefix & "_STRASSE";
      Result        : constant String := Env.Derive_Env_Name (Long, Prefix);
   begin
      Assert (Result = Expected, "sharp-s name under a non-ASCII prefix shall derive the octets of PREFIXE_STRASSE");
   end Test_Derive_Env_Name_Non_ASCII_Prefix_Octets;

   --  -------------------------------------------------------------------------

   --  The precondition bound of Derive_Env_Name, on sizes: with a prefix of length 1, a mapped name of
   --  (Natural'Last - 2) / 3 octets is accepted (3 * L + 1 + 1 <= Natural'Last) and one octet more is rejected.
   --  No string of that size is built.
   procedure Test_Derived_Name_Fits_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Limit : constant Long_Long_Integer := (Long_Long_Integer (Natural'Last) - 2) / 3;
   begin
      Assert (Env.Derived_Name_Fits (Limit, 1), "a mapped size of (Natural'Last - 2) / 3 with a prefix of 1 fits");
      Assert (not Env.Derived_Name_Fits (Limit + 1, 1), "one octet more than the bound does not fit");
      Assert (Env.Derived_Name_Fits (0, 0), "an empty name and prefix fits");
   end Test_Derived_Name_Fits_Bound;

   --  -------------------------------------------------------------------------

   procedure Test_Derive_Env_Name_Empty_Prefix_No_Separator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Derive_Env_Name helper output without a prefix; llr_18_env_prefix_binding.4 disables derivation
      --  for an empty prefix, so this helper case is not a stated behaviour
      pragma Unreferenced (T);
      Result : constant String_Type := Derive_Name (Long_Name => "foo-bar", Prefix => "");
   begin
      Assert
        (To_Latin_1 (Result) = "FOO_BAR",
         String'("No prefix: expected 'FOO_BAR', got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Derive_Env_Name_Empty_Prefix_No_Separator;

   --  -------------------------------------------------------------------------

   procedure Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type := Derive_Name (Long_Name => "", Prefix => "MYAPP");
   begin
      Assert (Length (Result) = 0, "Empty long name must yield Empty_String regardless of prefix");
   end Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty;

   ---------------------------------------------------------------------------
   --  Test Case: Resolve_Effective_Name (FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   type Resolve_Name_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Resolve_Name_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Resolve_Name_Test);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Derives_Name_When_Not_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Explicit_Name_Overrides_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Resolve_Name_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Resolve_Effective_Name Tests (FUNC-SHELL-002-B)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Resolve_Name_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit'Access,
          AUnit.Format
            ("Resolve: explicit name returned unchanged when Env_Is_Explicit=True"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Derives_Name_When_Not_Explicit'Access,
          AUnit.Format
            ("Resolve: derives name from long name + prefix when not explicit"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit'Access,
          AUnit.Format
            ("Resolve: returns empty when prefix is empty and not explicit"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit'Access,
          AUnit.Format
            ("Resolve: returns empty when long name is empty and not explicit"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Explicit_Name_Overrides_Derivation'Access,
          AUnit.Format ("Resolve: explicit name wins over derived name"))); --  @relation(FUNC-SHELL-002-B)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Explicit : constant String_Type := +"MY_CUSTOM_VAR";
      Result   : constant String_Type :=
        Resolve_Name
          (Long_Name       => "port",
           Prefix          => "MYAPP",
           Env_Name        => String_Types.To_UTF_8 (Explicit),
           Env_Is_Explicit => True);
   begin
      Assert
        (To_Latin_1 (Result) = "MY_CUSTOM_VAR",
         String'("Explicit env name should be returned unchanged; got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Derives_Name_When_Not_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type :=
        Resolve_Name (Long_Name => "database-url", Prefix => "MYAPP", Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert
        (To_Latin_1 (Result) = "MYAPP_DATABASE_URL",
         String'("Should derive 'MYAPP_DATABASE_URL'; got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Resolve_Derives_Name_When_Not_Explicit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type :=
        Resolve_Name (Long_Name => "port", Prefix => "", Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert (Length (Result) = 0, "Without explicit name and without prefix, result must be Empty_String");
   end Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant String_Type :=
        Resolve_Name (Long_Name => "", Prefix => "MYAPP", Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert (Length (Result) = 0, "Without explicit name and without long name, result must be Empty_String");
   end Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Explicit_Name_Overrides_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      --  Both prefix and long name are set, but Env_Is_Explicit wins
      Result : constant String_Type :=
        Resolve_Name
          (Long_Name => "database-url", Prefix => "MYAPP", Env_Name => "OVERRIDE_VAR", Env_Is_Explicit => True);
   begin
      Assert
        (To_Latin_1 (Result) = "OVERRIDE_VAR",
         String'("Explicit flag must prevent derivation; got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Resolve_Explicit_Name_Overrides_Derivation;

   ---------------------------------------------------------------------------
   --  Test Case: Decode_Multi_Value (FUNC-SHELL-002-H)
   ---------------------------------------------------------------------------

   type Multi_Value_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Multi_Value_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Multi_Value_Test);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_Single_Element_No_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_Splits_On_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decode_Multi_Value_Multi_Octet_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_Preserves_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Decode_Multi_Value_High_Index_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Multi_Value_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Decode_Multi_Value Tests (FUNC-SHELL-002-H)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Multi_Value_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Single_Element_No_Delimiter'Access,
          AUnit.Format ("Decode_Multi_Value: no delimiter yields single element"))); --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Splits_On_Delimiter'Access,
          AUnit.Format
            ("Decode_Multi_Value: splits on every occurrence of delimiter"))); --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Multi_Octet_Delimiter'Access,
          AUnit.Format ("Decode_Multi_Value: a two-octet delimiter splits on the whole sequence")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Preserves_Order'Access,
          AUnit.Format ("Decode_Multi_Value: preserves appearance order of values"))); --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element'Access,
          AUnit.Format
            ("Decode_Multi_Value: empty raw string yields one empty element"))); --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments'Access,
          AUnit.Format
            ("Decode_Multi_Value: adjacent delimiters produce empty segments"))); --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Decode_Multi_Value_High_Index_Bounds'Access,
          AUnit.Format ("Decode_Multi_Value: index bounds ending at Positive'Last")));
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_Single_Element_No_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => "hello", Delimiter => ':');
   begin
      Assert (Natural (Length (Result)) = 1, "Single value without delimiter should give 1 element");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 1))) = "hello",
         "Element must equal 'hello'");
   end Test_Decode_Multi_Value_Single_Element_No_Delimiter;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_Splits_On_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => "a:b:c", Delimiter => ':');
   begin
      Assert (Natural (Length (Result)) = 3, "':'-delimited 'a:b:c' should yield 3 elements");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 1))) = "a",
         "First element must be 'a'");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 2))) = "b",
         "Second element must be 'b'");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 3))) = "c",
         "Third element must be 'c'");
   end Test_Decode_Multi_Value_Splits_On_Delimiter;

   procedure Test_Decode_Multi_Value_Multi_Octet_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      --  "a", U+00E9 (octets C3 A9), "b": the delimiter is matched as its whole UTF-8 sequence.
      Raw    : constant Aclida.UTF_8.UTF_8_String := "a" & Character'Val (16#C3#) & Character'Val (16#A9#) & "b";
      Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => Raw, Delimiter => Character'Val (16#E9#));
   begin
      Assert (Natural (Length (Result)) = 2, "the delimiter e-acute must split 'a(e-acute)b' into 2 elements");
      Assert (Get_String (Result, 1) = "a", "First element must be 'a'");
      Assert (Get_String (Result, 2) = "b", "Second element must be 'b'");
   end Test_Decode_Multi_Value_Multi_Octet_Delimiter;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_Preserves_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.17
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => "one,two,three", Delimiter => ',');
   begin
      Assert (Natural (Length (Result)) = 3, "Three elements expected");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 1))) = "one",
         "First must be 'one'");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 2))) = "two",
         "Second must be 'two'");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 3))) = "three",
         "Third must be 'three'");
   end Test_Decode_Multi_Value_Preserves_Order;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Result : constant Aclida.Containers.String_Vectors.Vector := Env.Decode_Multi_Value (Raw => "", Delimiter => ':');
   begin
      Assert (Natural (Length (Result)) = 1, "Empty raw string should yield vector of length 1 (one empty element)");
      Assert (Aclida.Containers.String_Vectors.Get_String (Result, 1) = "", "The single element must be empty");
   end Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      --  "a::b" split on ':' should give ["a", "", "b"]
      Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => "a::b", Delimiter => ':');
   begin
      Assert (Natural (Length (Result)) = 3, "'a::b' split on ':' must yield 3 elements");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 1))) = "a",
         "First must be 'a'");
      Assert
        (Aclida.Containers.String_Vectors.Get_String (Result, 2) = "", "Second must be empty (adjacent delimiters)");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.Containers.String_Vectors.Get_String (Result, 3))) = "b",
         "Third must be 'b'");
   end Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments;

   --  -------------------------------------------------------------------------

   procedure Test_Decode_Multi_Value_High_Index_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      --  The last index is Positive'Last: the decoder must neither step past it nor overflow.
      subtype High_Text is Aclida.UTF_8.UTF_8_String (Positive'Last - 2 .. Positive'Last);
      Mid_Cut      : constant High_Text := ['a', ':', 'b'];
      Final_Cut    : constant High_Text := ['a', 'b', ':'];
      Two_Octet    : constant High_Text := ['a', Character'Val (16#C3#), Character'Val (16#A9#)];
      Mid_Result   : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => Mid_Cut, Delimiter => ':');
      Final_Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => Final_Cut, Delimiter => ':');
      Octet_Result : constant Aclida.Containers.String_Vectors.Vector :=
        Env.Decode_Multi_Value (Raw => Two_Octet, Delimiter => Character'Val (16#E9#));
   begin
      Assert (Natural (Length (Mid_Result)) = 2, "a non-final delimiter at Positive'Last - 1 must split in two");
      Assert (Get_String (Mid_Result, 1) = "a", "First element must be 'a'");
      Assert (Get_String (Mid_Result, 2) = "b", "Second element must be 'b'");
      Assert (Natural (Length (Final_Result)) = 2, "a final delimiter at Positive'Last must end with an empty element");
      Assert (Get_String (Final_Result, 1) = "ab", "First element must be 'ab'");
      Assert (Get_String (Final_Result, 2) = "", "Trailing element must be empty");
      Assert (Natural (Length (Octet_Result)) = 2, "a two-octet final delimiter must end with an empty element");
      Assert (Get_String (Octet_Result, 1) = "a", "First element must be 'a'");
      Assert (Get_String (Octet_Result, 2) = "", "Trailing element must be empty");
   end Test_Decode_Multi_Value_High_Index_Bounds;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Source_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Derive_Name_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Resolve_Name_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Multi_Value_Test));
      return Result;
   end Suite;

end Aclida_Environment_Tests;
