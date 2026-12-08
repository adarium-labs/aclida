-------------------------------------------------------------------------------
--  Aclida.Reflow Indent/Dedent Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-025) @relation(FUNC-REFLOW-026) @relation(FUNC-REFLOW-027)
--    @relation(FUNC-REFLOW-028) @relation(FUNC-REFLOW-029)

with AUnit.Test_Cases;

with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Indent_Dedent_Tests is

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Indent_Dedent_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Indent_Dedent_Test_Access is access all Indent_Dedent_Test;

   overriding
   function Name (T : Indent_Dedent_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Indent_Dedent_Test);

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Empty_Lines_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Prefix_Applied_To_Non_Empty_Lines (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Composition_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Empty_Prefix_Returns_Input (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-026)
   procedure Test_Dedent_Common_Prefix_Stripped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-027)
   procedure Test_Dedent_Empty_Lines_Ignored_For_Common_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-028)
   procedure Test_Dedent_No_Common_Prefix_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-028)
   procedure Test_Dedent_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-029)
   procedure Test_Indent_Ansi_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-029)
   procedure Test_Dedent_Ansi_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Non_ASCII_Octets_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Indent_Dedent_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Indent/Dedent Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Indent_Dedent_Test) is
   begin
      --  FUNC-REFLOW-025
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Indent_Empty_Lines_Pass_Through'Access, AUnit.Format ("Indent: empty lines pass through unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Prefix_Applied_To_Non_Empty_Lines'Access,
          AUnit.Format ("Indent: prefix prepended to every non-empty line")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Composition_Idempotent'Access, AUnit.Format ("Indent: Indent(Indent(T,P),P) = Indent(T, P&P)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Empty_Prefix_Returns_Input'Access,
          AUnit.Format ("Indent: empty prefix returns input unchanged")));

      --  FUNC-REFLOW-026
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dedent_Common_Prefix_Stripped'Access,
          AUnit.Format ("Dedent: common leading whitespace stripped from all lines")));

      --  FUNC-REFLOW-027
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dedent_Empty_Lines_Ignored_For_Common_Prefix'Access,
          AUnit.Format ("Dedent: empty lines ignored when computing common prefix")));

      --  FUNC-REFLOW-028
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dedent_No_Common_Prefix_Returns_Unchanged'Access,
          AUnit.Format ("Dedent: no common prefix leaves input unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Dedent_Idempotent'Access, AUnit.Format ("Dedent: Dedent(Dedent(T)) = Dedent(T)")));

      --  FUNC-REFLOW-029
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Ansi_Pass_Through'Access,
          AUnit.Format ("Indent: ANSI bytes in line content pass through unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dedent_Ansi_Pass_Through'Access,
          AUnit.Format ("Dedent: ANSI bytes in line content pass through unchanged")));
      --  U4 regression: the octets of U+00E9 and U+2192 are fed to umwi unchanged.
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Non_ASCII_Octets_Pass_Through'Access,
          AUnit.Format ("Indent: U+00E9 and U+2192 octets pass through unchanged")));
   end Register_Tests;

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Non_ASCII_Octets_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.1
      pragma Unreferenced (T);
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Arrow   : constant String := [Character'Val (16#E2#), Character'Val (16#86#), Character'Val (16#92#)];
   begin
      Assert_Equal
        (Reflow.Indent (E_Acute & LF & Arrow, "> "),
         "> " & E_Acute & LF & "> " & Arrow,
         "Indent: non-ASCII octets must pass through unchanged");
   end Test_Indent_Non_ASCII_Octets_Pass_Through;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Empty_Lines_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.1
      pragma Unreferenced (T);
      --  A line with content, followed by an empty line, followed by a line with content.
      --  The empty line must pass through without the prefix applied.
      Input    : constant String := ("Hello") & LF & "" & LF & ("World");
      Prefix   : constant String := ("  ");
      Result   : constant String := Reflow.Indent (Input, Prefix);
      Expected : constant String := ("  Hello") & LF & "" & LF & ("  World");
   begin
      Assert_Equal (Result, Expected, "Indent: empty lines must pass through without prefix");
   end Test_Indent_Empty_Lines_Pass_Through;

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Prefix_Applied_To_Non_Empty_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.1
      pragma Unreferenced (T);
      Input    : constant String := ("line1") & LF & ("line2");
      Prefix   : constant String := ("> ");
      Result   : constant String := Reflow.Indent (Input, Prefix);
      Expected : constant String := ("> line1") & LF & ("> line2");
   begin
      Assert_Equal (Result, Expected, "Indent: '> ' must be prepended to every non-empty line");
   end Test_Indent_Prefix_Applied_To_Non_Empty_Lines;

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Composition_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.1
      pragma Unreferenced (T);
      --  Indent(Indent(T, P), P) must equal Indent(T, P & P)
      Input    : constant String := ("line");
      Prefix   : constant String := ("  ");
      Double_P : constant String := Prefix & Prefix;
      Once     : constant String := Reflow.Indent (Input, Prefix);
      Twice    : constant String := Reflow.Indent (Once, Prefix);
      Direct   : constant String := Reflow.Indent (Input, Double_P);
   begin
      Assert_Equal (Twice, Direct, "Indent(Indent(T,P),P) must equal Indent(T, P&P)");
   end Test_Indent_Composition_Idempotent;

   --  @relation(FUNC-REFLOW-025)
   procedure Test_Indent_Empty_Prefix_Returns_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.1
      pragma Unreferenced (T);
      Input  : constant String := ("Hello") & LF & ("World");
      Result : constant String := Reflow.Indent (Input, "");
   begin
      Assert_Equal (Result, Input, "Indent with empty prefix must return input unchanged");
   end Test_Indent_Empty_Prefix_Returns_Input;

   --  @relation(FUNC-REFLOW-026)
   procedure Test_Dedent_Common_Prefix_Stripped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.2
      pragma Unreferenced (T);
      --  Both lines share two leading spaces.
      Input    : constant String := ("  line1") & LF & ("  line2");
      Result   : constant String := Reflow.Dedent (Input);
      Expected : constant String := ("line1") & LF & ("line2");
   begin
      Assert_Equal (Result, Expected, "Dedent: common two-space prefix must be stripped from all lines");
   end Test_Dedent_Common_Prefix_Stripped;

   --  @relation(FUNC-REFLOW-027)
   procedure Test_Dedent_Empty_Lines_Ignored_For_Common_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.2
      pragma Unreferenced (T);
      --  Non-empty lines share "  " prefix; the blank line in between is ignored
      --  for prefix computation and passes through unchanged.
      Input    : constant String := ("  line1") & LF & "" & LF & ("  line2");
      Result   : constant String := Reflow.Dedent (Input);
      Expected : constant String := ("line1") & LF & "" & LF & ("line2");
   begin
      Assert_Equal
        (Result, Expected, "Dedent: blank lines must be ignored for prefix computation and pass through unchanged");
   end Test_Dedent_Empty_Lines_Ignored_For_Common_Prefix;

   --  @relation(FUNC-REFLOW-028)
   procedure Test_Dedent_No_Common_Prefix_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.3
      pragma Unreferenced (T);
      --  Lines have no shared whitespace prefix.
      Input  : constant String := ("line1") & LF & ("  line2");
      Result : constant String := Reflow.Dedent (Input);
   begin
      Assert_Equal (Result, Input, "Dedent: when no common prefix exists, input must be returned unchanged");
   end Test_Dedent_No_Common_Prefix_Returns_Unchanged;

   --  @relation(FUNC-REFLOW-028)
   procedure Test_Dedent_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.3
      pragma Unreferenced (T);
      Input : constant String := ("  line1") & LF & ("  line2");
      Once  : constant String := Reflow.Dedent (Input);
      Twice : constant String := Reflow.Dedent (Once);
   begin
      Assert_Equal (Twice, Once, "Dedent(Dedent(T)) must equal Dedent(T)");
   end Test_Dedent_Idempotent;

   --  @relation(FUNC-REFLOW-029)
   procedure Test_Indent_Ansi_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.4
      pragma Unreferenced (T);
      --  Line content contains ESC [ 3 1 m ... ESC [ 0 m — pass through as-is.
      Sgr_Red  : constant String := ESC & ("[31m") & ("red") & RESET_SEQ;
      Input    : constant String := Sgr_Red;
      Prefix   : constant String := ("  ");
      Result   : constant String := Reflow.Indent (Input, Prefix);
      Expected : constant String := Prefix & Sgr_Red;
   begin
      Assert_Equal (Result, Expected, "Indent: ANSI bytes must pass through unchanged in line content");
   end Test_Indent_Ansi_Pass_Through;

   --  @relation(FUNC-REFLOW-029)
   procedure Test_Dedent_Ansi_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.4
      pragma Unreferenced (T);
      --  Lines with leading spaces AND ANSI content: Dedent strips only spaces.
      Sgr_Red  : constant String := ESC & ("[31m") & ("text") & RESET_SEQ;
      Input    : constant String := ("  ") & Sgr_Red & LF & ("  ") & Sgr_Red;
      Result   : constant String := Reflow.Dedent (Input);
      Expected : constant String := Sgr_Red & LF & Sgr_Red;
   begin
      Assert_Equal (Result, Expected, "Dedent: ANSI bytes must pass through unchanged after prefix stripping");
   end Test_Dedent_Ansi_Pass_Through;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Indent_Dedent_Test_Access := new Indent_Dedent_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Indent_Dedent_Tests;
