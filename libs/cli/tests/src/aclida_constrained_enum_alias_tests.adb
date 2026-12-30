-------------------------------------------------------------------------------
--  Aclida_Constrained_Enum_Alias_Tests - Unit Tests for Enumeration Aliases (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CE-001)

with Ada.Assertions;
with AUnit.Test_Cases;
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Arguments;
with Ada.Strings.Fixed;

with Aclida_Value_Support;

package body Aclida_Constrained_Enum_Alias_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Booleans renames Aclida.CLI.Types.Constrained.Booleans;
   package Bool_Enums renames Aclida.CLI.Types.Constrained.Booleans.Bool_Enums;

   ---------------------------------------------------------------------------
   --  Generic instantiations — two separate instantiations of same enum type
   --  to verify per-instantiation alias isolation (FUNC-CE-001).
   ---------------------------------------------------------------------------

   type Test_Level is (Trace, Debug, Info, Warn, Err, Fatal);

   package Enum_A is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);
   package Enum_B is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);

   type Shade is (Red, Green, Blue);
   package Shade_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Shade);

   --  One instantiation per capacity test: alias storage is per instantiation and has no reset.
   package Full_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);
   package Conflict_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);
   package Case_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Test_Level);

   ---------------------------------------------------------------------------
   --  Test Case: Alias_Resolution_Test (FUNC-CE-001)
   ---------------------------------------------------------------------------

   type Alias_Resolution_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Alias_Resolution_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Alias_Resolution_Test);

   --  @relation(FUNC-CE-001)
   procedure Test_Add_Alias_For_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Single_Alias_Resolved_In_Parse (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Multiple_Aliases_For_Same_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Lookup_Is_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alias_Lookup_Non_ASCII_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alias_Lookup_Simple_Folding_Keeps_Sharp_S (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Canonical_Image_Still_Resolves_With_Alias_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Does_Not_Leak_Into_Other_Instantiation (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-001)
   procedure Test_Non_ASCII_Alias_Is_Registered_Exactly (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Var_Entity_Participates_In_Alias_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Compatible_Redeclaration_Keeps_Count (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflicting_Alias_Refused_By_Precondition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alias_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Alias_Case_Folding_Count (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Register_Catalog_Aliases_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Alias_Resolution_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Alias Resolution Tests (FUNC-CE-001)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Alias_Resolution_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Alias_For_Does_Not_Raise'Access,
          AUnit.Format ("Alias: Add_Alias_For completes without raising"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Single_Alias_Resolved_In_Parse'Access,
          AUnit.Format ("Alias: registered alias resolves to correct enum value"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Aliases_For_Same_Value'Access,
          AUnit.Format ("Alias: multiple aliases for same value all resolve correctly"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alias_Lookup_Is_Case_Insensitive'Access,
          AUnit.Format ("Alias: alias lookup is case-insensitive"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alias_Lookup_Non_ASCII_Case_Insensitive'Access,
          AUnit.Format ("Alias: non-ASCII alias lookup is case-insensitive")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alias_Lookup_Simple_Folding_Keeps_Sharp_S'Access,
          AUnit.Format ("Alias: sharp s folds simply, so STRASSE does not match the sharp-s alias")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Canonical_Image_Still_Resolves_With_Alias_Present'Access,
          AUnit.Format ("Alias: canonical Ada image still resolves after alias is registered")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alias_Does_Not_Leak_Into_Other_Instantiation'Access,
          AUnit.Format ("Alias: alias registered in Enum_A does not affect Enum_B"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums'Access,
          AUnit.Format ("Alias: custom alias on Bool_Enums resolves to Boolean"))); --  @relation(FUNC-CE-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Var_Entity_Participates_In_Alias_Resolution'Access,
          AUnit.Format ("Alias: alias registered via env var entity resolves in Add_Value_From_String")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Alias_Is_Registered_Exactly'Access,
          AUnit.Format ("Alias: non-ASCII alias is registered with its exact UTF-8 text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Compatible_Redeclaration_Keeps_Count'Access,
          AUnit.Format ("Alias: a compatible redeclaration is accepted and keeps the count")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Conflicting_Alias_Refused_By_Precondition'Access,
          AUnit.Format ("Alias: an alias held for another value is outside the precondition")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Alias_Capacity'Access, AUnit.Format ("Alias: the 64th alias is accepted, the 65th refused")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Alias_Case_Folding_Count'Access, AUnit.Format ("Alias: aliases differing only in case are one alias")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Register_Catalog_Aliases_Idempotent'Access,
          AUnit.Format ("Alias: Register_Catalog_Aliases twice leaves the count unchanged")));
   end Register_Tests;

   procedure Test_Non_ASCII_Alias_Is_Registered_Exactly (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: exact UTF-8 text of a non-ASCII alias; its LLR is llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Vert_Acute : constant Aclida.UTF_8.UTF_8_String := "vert" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Entity     : constant Args.Argument_Access := Shade_Enums.Create_Environment_Variable (Name => "SHADE_NON_ASCII");
   begin
      Shade_Enums.Add_Alias_For (Entity, Green, Vert_Acute);
      declare
         Accepted : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Accepted_Values (Entity.all);
      begin
         Assert
           (Natural (Aclida.Containers.String_Vectors.Length (Accepted)) = 4,
            "the three canonical values and the one registered alias must be accepted");
         Assert
           (Aclida.Containers.String_Vectors.Element (Accepted, 2) = "green", "the canonical Green must be second");
         Assert
           (Aclida.Containers.String_Vectors.Element (Accepted, 4) = Vert_Acute,
            "the registered alias must be the exact non-ASCII text");
      end;
      Aclida_Value_Support.Add_Accepted (Entity.all, Vert_Acute);
      Assert (Shade_Enums.Has_Value (Entity), "the non-ASCII alias must bind a value");
   end Test_Non_ASCII_Alias_Is_Registered_Exactly;

   procedure Test_Add_Alias_For_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_NOOP");
      Raised : Boolean := False;
   begin
      begin
         Enum_A.Add_Alias_For (Entity, Debug, "dbg");
      exception
         when others =>
            Raised := True;
      end;
      Assert (not Raised, "Add_Alias_For must not raise any exception");
   end Test_Add_Alias_For_Does_Not_Raise;

   procedure Test_Single_Alias_Resolved_In_Parse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_SINGLE");
   begin
      Enum_A.Add_Alias_For (Entity, Info, "information");
      Aclida_Value_Support.Add_Accepted (Entity.all, "information");
      Assert (Enum_A.Has_Value (Entity), "Has_Value must be True after binding a registered alias");
      Assert (Enum_A.Get_Value (Entity) = Info, "Get_Value must return Info when alias 'information' is bound");
   end Test_Single_Alias_Resolved_In_Parse;

   procedure Test_Multiple_Aliases_For_Same_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      Entity_1 : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_MULTI_1");
      Entity_2 : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_MULTI_2");
   begin
      Enum_A.Add_Alias_For (Entity_1, Warn, "warning");
      Enum_A.Add_Alias_For (Entity_2, Warn, "w");

      Aclida_Value_Support.Add_Accepted (Entity_1.all, "warning");
      Aclida_Value_Support.Add_Accepted (Entity_2.all, "w");

      Assert
        (Enum_A.Has_Value (Entity_1) and then Enum_A.Get_Value (Entity_1) = Warn,
         "Alias 'warning' must resolve to Warn");
      Assert
        (Enum_A.Has_Value (Entity_2) and then Enum_A.Get_Value (Entity_2) = Warn,
         "Alias 'w' must also resolve to Warn");
   end Test_Multiple_Aliases_For_Same_Value;

   procedure Test_Alias_Lookup_Is_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_CASE");
   begin
      Enum_A.Add_Alias_For (Entity, Err, "error");
      Aclida_Value_Support.Add_Accepted (Entity.all, "ERROR");
      Assert (Enum_A.Has_Value (Entity), "Has_Value must be True when alias is bound in different case");
      Assert
        (Enum_A.Get_Value (Entity) = Err,
         "Get_Value must return Err when 'ERROR' matches alias 'error' case-insensitively");
   end Test_Alias_Lookup_Is_Case_Insensitive;

   --  Simple case folding of a non-ASCII alias: the capitals of the input find the alias "été"
   --  ("ÉTÉ"), on every back end.
   procedure Test_Alias_Lookup_Non_ASCII_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      E_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      C_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#C9#);
      Entity  : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_NON_ASCII_CASE");
   begin
      Enum_A.Add_Alias_For (Entity, Err, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'(E_Acute & "t" & E_Acute))));
      Aclida_Value_Support.Add_Accepted
        (Entity.all, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'(C_Acute & "T" & C_Acute))));
      Assert (Enum_A.Has_Value (Entity), "the capitals of a non-ASCII alias shall resolve to it");
      Assert (Enum_A.Get_Value (Entity) = Err, "the non-ASCII alias shall resolve to its value");
   end Test_Alias_Lookup_Non_ASCII_Case_Insensitive;

   --  Simple case folding keeps the sharp s: it lowers to itself, so the capital spelling "STRASSE" (two S)
   --  does not find the alias "straße", while "STRAßE" (sharp s kept) does, on every back end.
   procedure Test_Alias_Lookup_Simple_Folding_Keeps_Sharp_S (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.1
      pragma Unreferenced (T);
      Sharp_S : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#DF#);
      Kept    : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_SHARP_S_KEPT");
      Doubled : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_SHARP_S_DOUBLED");
      Mixed   : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_SHARP_S_MIXED");
   begin
      Enum_A.Add_Alias_For (Kept, Err, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'("stra" & Sharp_S & "e"))));
      Enum_A.Add_Alias_For (Doubled, Err, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'("stra" & Sharp_S & "e"))));
      Enum_A.Add_Alias_For (Mixed, Err, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'("stra" & Sharp_S & "e"))));
      Aclida_Value_Support.Add_Accepted
        (Kept.all, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'("STRA" & Sharp_S & "E"))));
      Assert (Enum_A.Get_Value (Kept) = Err, "the capitals with the sharp s kept shall resolve to the alias");
      Aclida_Value_Support.Add_Accepted
        (Mixed.all, To_UTF_8 (From_Wide_Wide_String (Wide_Wide_String'("S" & "tra" & Sharp_S & "e"))));
      Assert
        (Enum_A.Get_Value (Mixed) = Err, "the mixed-case spelling with the sharp s kept shall resolve to the alias");
      Assert
        (Aclida_Value_Support.Rejection_Message (Doubled.all'Access, "STRASSE") /= "",
         "STRASSE shall not match the sharp-s alias: simple folding is length-preserving");
   end Test_Alias_Lookup_Simple_Folding_Keeps_Sharp_S;

   procedure Test_Canonical_Image_Still_Resolves_With_Alias_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_CANONICAL");
   begin
      Enum_A.Add_Alias_For (Entity, Fatal, "crit");
      Aclida_Value_Support.Add_Accepted (Entity.all, "fatal");
      Assert
        (Enum_A.Has_Value (Entity), "Has_Value must be True when binding canonical image 'fatal' alongside an alias");
      Assert (Enum_A.Get_Value (Entity) = Fatal, "Get_Value must return Fatal when canonical image 'fatal' is bound");
   end Test_Canonical_Image_Still_Resolves_With_Alias_Present;

   procedure Test_Alias_Does_Not_Leak_Into_Other_Instantiation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Entity_A : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "LEAK_A");
      Entity_B : constant Args.Argument_Access := Enum_B.Create_Environment_Variable (Name => "LEAK_B");
   begin
      Enum_A.Add_Alias_For (Entity_A, Trace, "trc");

      Assert
        (Aclida_Value_Support.Rejection_Message (Entity_B.all'Access, "trc")
         = "value 'trc' is not one of the allowed values: 'trace', 'debug', 'info', 'warn', 'err', 'fatal'"
         and then not Enum_B.Has_Value (Entity_B),
         "Alias 'trc' registered in Enum_A must not be resolved by Enum_B");
   end Test_Alias_Does_Not_Leak_Into_Other_Instantiation;

   procedure Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.4 llr_17_env.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Booleans.Create_Environment_Variable (Name => "BOOL_CUSTOM_ALIAS");
   begin
      Bool_Enums.Add_Alias_For (Entity, True, "enabled");
      Aclida_Value_Support.Add_Accepted (Entity.all, "enabled");
      Assert
        (Bool_Enums.Has_Value (Entity), "Has_Value must be True after binding custom alias 'enabled' on Bool_Enums");
      Assert (Bool_Enums.Get_Value (Entity) = True, "Get_Value must return True when 'enabled' is aliased to True");
   end Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums;

   procedure Test_Env_Var_Entity_Participates_In_Alias_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.4
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Enum_A.Create_Environment_Variable (Name => "ALIAS_ENV_ENTITY");
   begin
      Enum_A.Add_Alias_For (Entity, Debug, "verbose-debug");
      Aclida_Value_Support.Add_Accepted (Entity.all, "verbose-debug");
      Assert
        (Enum_A.Has_Value (Entity), "Env var entity must participate in alias resolution like other argument types");
      Assert
        (Enum_A.Get_Value (Entity) = Debug,
         "Get_Value must return Debug when alias 'verbose-debug' is bound via env var entity");
   end Test_Env_Var_Entity_Participates_In_Alias_Resolution;

   function Numbered_Alias (Index : Positive) return Aclida.UTF_8.UTF_8_String
   is ("alias_" & Ada.Strings.Fixed.Trim (Natural'Image (Index), Ada.Strings.Left));

   procedure Test_Compatible_Redeclaration_Keeps_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.12
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Case_Enums.Create_Environment_Variable (Name => "ALIAS_REDECLARE");
      Before : Natural;
   begin
      Case_Enums.Add_Alias_For (Entity, Info, "inf");
      Before := Case_Enums.Alias_Count;
      Assert (Case_Enums.Is_Alias_Compatible ("inf", Info), "the alias is held for Info");
      Case_Enums.Add_Alias_For (Entity, Info, "inf");
      Assert (Case_Enums.Alias_Count = Before, "a redeclaration for the same value keeps the count");
      Assert (Case_Enums.Alias_Count ("inf") = 1, "the alias is still held once");
   end Test_Compatible_Redeclaration_Keeps_Count;

   --  Add_Alias_For of Spelling for Err, while "attention" is held for Warn: the call fails its precondition and
   --  leaves the total count, the count of the alias and its bound value unchanged.
   procedure Refuse_Conflict (Entity : Args.Argument_Access; Spelling : Aclida.UTF_8.UTF_8_String) is
   begin
      begin
         Conflict_Enums.Add_Alias_For (Entity, Err, Spelling);
         Assert (False, "an alias held for another value must fail the precondition: " & Spelling);
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Conflict_Enums.Alias_Count = 1, "the refused alias leaves the total count unchanged: " & Spelling);
      Assert (Conflict_Enums.Alias_Count ("attention") = 1, "the refused alias is still held once: " & Spelling);
      Assert (Conflict_Enums.Is_Alias_Compatible ("attention", Warn), "the alias is still bound to Warn: " & Spelling);
      Assert (not Conflict_Enums.Is_Alias_Compatible ("attention", Err), "the alias is not bound to Err: " & Spelling);
   end Refuse_Conflict;

   procedure Test_Conflicting_Alias_Refused_By_Precondition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.11
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Conflict_Enums.Create_Environment_Variable (Name => "ALIAS_CONFLICT");
   begin
      Conflict_Enums.Add_Alias_For (Entity, Warn, "attention");
      --  The precondition of Add_Alias_For reads: compatible, or new with room.  An alias held for Warn
      --  and asked for Err is neither, so the call is refused and the count does not move.
      Assert
        (not (Conflict_Enums.Is_Alias_Compatible ("attention", Err)
              or else (Conflict_Enums.Alias_Count ("attention") = 0
                       and then Conflict_Enums.Alias_Count < Conflict_Enums.Max_Aliases)),
         "the precondition is false for an alias held for another value");
      Refuse_Conflict (Entity, "attention");
      Refuse_Conflict (Entity, "ATTENTION");
   end Test_Conflicting_Alias_Refused_By_Precondition;

   --  Add_Alias_For of a new Alias on a full table: the call fails its precondition and leaves the total count,
   --  the absence of the alias and the binding of the first alias unchanged.
   procedure Refuse_At_Capacity (Entity : Args.Argument_Access; Value : Test_Level; Alias : Aclida.UTF_8.UTF_8_String)
   is
   begin
      Assert (Full_Enums.Alias_Count = Full_Enums.Max_Aliases, "the table is full before the call: " & Alias);
      Assert (Full_Enums.Alias_Count (Alias) = 0, "the alias is new before the call: " & Alias);
      begin
         Full_Enums.Add_Alias_For (Entity, Value, Alias);
         Assert (False, "a new alias on a full table must fail the precondition: " & Alias);
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Full_Enums.Alias_Count = Full_Enums.Max_Aliases, "the refusal leaves the total unchanged: " & Alias);
      Assert (Full_Enums.Alias_Count (Alias) = 0, "the refused alias is still absent: " & Alias);
      Assert (not Full_Enums.Is_Alias_Compatible (Alias, Value), "the refused alias is bound to nothing: " & Alias);
      Assert (Full_Enums.Is_Alias_Compatible (Numbered_Alias (1), Trace), "the first alias is still bound to Trace");
   end Refuse_At_Capacity;

   procedure Test_Alias_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.9, llr_11_constrained_enumerations.12
      --@covers llr_11_constrained_enumerations.13
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Full_Enums.Create_Environment_Variable (Name => "ALIAS_CAPACITY");
   begin
      for Index in 1 .. Full_Enums.Max_Aliases loop
         Full_Enums.Add_Alias_For (Entity, Trace, Numbered_Alias (Index));
         Assert (Full_Enums.Alias_Count = Index, "each new alias adds one to the count");
      end loop;
      Assert (Full_Enums.Alias_Count = Full_Enums.Max_Aliases, "the 64th alias is accepted");
      Assert
        (not (Full_Enums.Is_Alias_Compatible (Numbered_Alias (65), Trace)
              or else (Full_Enums.Alias_Count (Numbered_Alias (65)) = 0
                       and then Full_Enums.Alias_Count < Full_Enums.Max_Aliases)),
         "the 65th alias is outside the precondition");
      Refuse_At_Capacity (Entity, Trace, Numbered_Alias (65));
      Refuse_At_Capacity (Entity, Debug, "another new alias");
      Full_Enums.Add_Alias_For (Entity, Trace, Numbered_Alias (1));
      Assert (Full_Enums.Alias_Count = Full_Enums.Max_Aliases, "a redeclaration is accepted at capacity");
   end Test_Alias_Capacity;

   procedure Test_Alias_Case_Folding_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.12
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access := Shade_Enums.Create_Environment_Variable (Name => "ALIAS_FOLD_COUNT");
      Before : Natural;
   begin
      Shade_Enums.Add_Alias_For (Entity, Red, "Y");
      Before := Shade_Enums.Alias_Count;
      Assert
        (Shade_Enums.Alias_Count ("y") = 1 and then Shade_Enums.Alias_Count ("Y") = 1, "both cases find the alias");
      Assert (Shade_Enums.Is_Alias_Compatible ("y", Red), "the lower-case spelling is compatible");
      Shade_Enums.Add_Alias_For (Entity, Red, "y");
      Assert (Shade_Enums.Alias_Count = Before, "an alias differing only in case is not a new alias");
   end Test_Alias_Case_Folding_Count;

   procedure Test_Register_Catalog_Aliases_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.10
      pragma Unreferenced (T);
      package Shell_Args renames Aclida.CLI.Completion.Shells.Arguments;
      Entity : constant Args.Argument_Access := Shell_Args.Shell_Enums.Create_Argument ("shell_alias_count");
      Before : Natural;
   begin
      Shell_Args.Register_Catalog_Aliases (Entity);
      Before := Shell_Args.Shell_Enums.Alias_Count;
      Assert
        (Shell_Args.Shell_Enums.Is_Alias_Compatible ("PWSH", Aclida.CLI.Completion.Shells.Powershell),
         "the catalog alias is held for its shell");
      for Kind in Aclida.CLI.Completion.Shells.Shell_Kind loop
         declare
            Aliases : constant Aclida.CLI.Completion.Shells.Shell_Name_Array :=
              Aclida.CLI.Completion.Shells.Kind_Aliases (Kind);
         begin
            for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Aliases)) loop
               Assert
                 (Shell_Args.Shell_Enums.Is_Alias_Compatible
                    (Aclida.Containers.String_Vectors.Element (Aliases, Position), Kind),
                  "every catalog alias is held for its shell: "
                  & Aclida.Containers.String_Vectors.Element (Aliases, Position));
            end loop;
         end;
      end loop;
      Shell_Args.Register_Catalog_Aliases (Entity);
      Assert (Shell_Args.Shell_Enums.Alias_Count = Before, "registering the catalog twice keeps the count");
   end Test_Register_Catalog_Aliases_Idempotent;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Alias_Resolution_Test));
      return Result;
   end Suite;

end Aclida_Constrained_Enum_Alias_Tests;
