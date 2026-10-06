-------------------------------------------------------------------------------
--  Aclida.Reflow Options Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-005) @relation(FUNC-REFLOW-006) @relation(FUNC-REFLOW-007)
--    @relation(FUNC-REFLOW-008) @relation(FUNC-REFLOW-009)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.Reflow;

package body Aclida_Reflow_Options_Tests is

   use type String_Types.String_Type;
   use type Aclida.Reflow.Long_Word_Mode;

   --  Disambiguate "=" for String_Type from Ada.Strings.Unbounded."=".
   function "=" (L, R : String_Types.String_Type) return Boolean renames String_Types."=";

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Options_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Options_Test_Access is access all Options_Test;

   overriding
   function Name (T : Options_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Long_Word_Mode_Overflow_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Long_Word_Mode_Break_Anywhere_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-006)
   procedure Test_Default_Width_Is_80 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-006)
   procedure Test_Default_Initial_Indent_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-007)
   procedure Test_Default_Subsequent_Indent_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-008)
   procedure Test_Default_Tab_Width_Is_8 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Break_On_Hyphens_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Preserve_Ansi_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Ambiguous_Wide_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Default_Long_Word_Policy_Is_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Default_Wrap_Options_Constant_Matches_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Options_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Options Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Options_Test) is
   begin
      --  FUNC-REFLOW-005
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Word_Mode_Overflow_Literal'Access,
          AUnit.Format ("Long_Word_Mode: Overflow literal is first enum value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Word_Mode_Break_Anywhere_Literal'Access,
          AUnit.Format ("Long_Word_Mode: Break_Anywhere literal is second enum value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Long_Word_Policy_Is_Overflow'Access,
          AUnit.Format ("Default_Wrap_Options.Long_Word_Policy = Overflow")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Wrap_Options_Constant_Matches_Default'Access,
          AUnit.Format ("Default_Wrap_Options equals aggregate (others => <>)")));

      --  FUNC-REFLOW-006
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Default_Width_Is_80'Access, AUnit.Format ("Default_Wrap_Options.Width = 80")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Initial_Indent_Is_Empty'Access,
          AUnit.Format ("Default_Wrap_Options.Initial_Indent = empty String_Type")));

      --  FUNC-REFLOW-007
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Subsequent_Indent_Is_Empty'Access,
          AUnit.Format ("Default_Wrap_Options.Subsequent_Indent = empty String_Type")));

      --  FUNC-REFLOW-008
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Default_Tab_Width_Is_8'Access, AUnit.Format ("Default_Wrap_Options.Tab_Width = 8")));

      --  FUNC-REFLOW-009
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Break_On_Hyphens_Is_True'Access, AUnit.Format ("Default_Wrap_Options.Break_On_Hyphens = True")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Default_Preserve_Ansi_Is_True'Access, AUnit.Format ("Default_Wrap_Options.Preserve_Ansi = True")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Ambiguous_Wide_Is_False'Access, AUnit.Format ("Default_Wrap_Options.Ambiguous_Wide = False")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Long_Word_Mode_Overflow_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.1
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Long_Word_Mode'First = Reflow.Overflow, "Long_Word_Mode first literal must be Overflow");
   end Test_Long_Word_Mode_Overflow_Literal;

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Long_Word_Mode_Break_Anywhere_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.1
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Long_Word_Mode'Last = Reflow.Break_Anywhere, "Long_Word_Mode last literal must be Break_Anywhere");
   end Test_Long_Word_Mode_Break_Anywhere_Literal;

   --  @relation(FUNC-REFLOW-006)
   procedure Test_Default_Width_Is_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.2
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Default_Wrap_Options.Width = 80, "Default_Wrap_Options.Width must be 80");
   end Test_Default_Width_Is_80;

   --  @relation(FUNC-REFLOW-006)
   procedure Test_Default_Initial_Indent_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.2
      pragma Unreferenced (T);
   begin
      Assert
        (Reflow.Default_Wrap_Options.Initial_Indent = Empty_String,
         "Default_Wrap_Options.Initial_Indent must be empty String_Type");
   end Test_Default_Initial_Indent_Is_Empty;

   --  @relation(FUNC-REFLOW-007)
   procedure Test_Default_Subsequent_Indent_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.3
      pragma Unreferenced (T);
   begin
      Assert
        (Reflow.Default_Wrap_Options.Subsequent_Indent = Empty_String,
         "Default_Wrap_Options.Subsequent_Indent must be empty String_Type");
   end Test_Default_Subsequent_Indent_Is_Empty;

   --  @relation(FUNC-REFLOW-008)
   procedure Test_Default_Tab_Width_Is_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.4
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Default_Wrap_Options.Tab_Width = 8, "Default_Wrap_Options.Tab_Width must be 8");
   end Test_Default_Tab_Width_Is_8;

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Break_On_Hyphens_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.5
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Default_Wrap_Options.Break_On_Hyphens, "Default_Wrap_Options.Break_On_Hyphens must be True");
   end Test_Default_Break_On_Hyphens_Is_True;

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Preserve_Ansi_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.5
      pragma Unreferenced (T);
   begin
      Assert (Reflow.Default_Wrap_Options.Preserve_Ansi, "Default_Wrap_Options.Preserve_Ansi must be True");
   end Test_Default_Preserve_Ansi_Is_True;

   --  @relation(FUNC-REFLOW-009)
   procedure Test_Default_Ambiguous_Wide_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.5
      pragma Unreferenced (T);
   begin
      Assert (not Reflow.Default_Wrap_Options.Ambiguous_Wide, "Default_Wrap_Options.Ambiguous_Wide must be False");
   end Test_Default_Ambiguous_Wide_Is_False;

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Default_Long_Word_Policy_Is_Overflow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.1
      pragma Unreferenced (T);
   begin
      Assert
        (Reflow.Default_Wrap_Options.Long_Word_Policy = Reflow.Overflow,
         "Default_Wrap_Options.Long_Word_Policy must be Overflow");
   end Test_Default_Long_Word_Policy_Is_Overflow;

   --  @relation(FUNC-REFLOW-005)
   procedure Test_Default_Wrap_Options_Constant_Matches_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_31_reflow_options.1
      pragma Unreferenced (T);
      --  Construct an options record with explicit defaults; compare field-by-field.
      Opts : constant Reflow.Wrap_Options := (others => <>);
   begin
      Assert
        (Reflow.Default_Wrap_Options.Width = Opts.Width, "Default_Wrap_Options.Width must match aggregate default");
      Assert
        (Reflow.Default_Wrap_Options.Tab_Width = Opts.Tab_Width,
         "Default_Wrap_Options.Tab_Width must match aggregate default");
      Assert
        (Reflow.Default_Wrap_Options.Preserve_Ansi = Opts.Preserve_Ansi,
         "Default_Wrap_Options.Preserve_Ansi must match aggregate default");
      Assert
        (Reflow.Default_Wrap_Options.Ambiguous_Wide = Opts.Ambiguous_Wide,
         "Default_Wrap_Options.Ambiguous_Wide must match aggregate default");
      Assert
        (Reflow.Default_Wrap_Options.Long_Word_Policy = Opts.Long_Word_Policy,
         "Default_Wrap_Options.Long_Word_Policy must match aggregate default");
   end Test_Default_Wrap_Options_Constant_Matches_Default;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Options_Test_Access := new Options_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Options_Tests;
