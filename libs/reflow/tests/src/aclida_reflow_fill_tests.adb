-------------------------------------------------------------------------------
--  Aclida.Reflow Fill Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-020) @relation(FUNC-REFLOW-021) @relation(FUNC-REFLOW-022)
--    @relation(FUNC-REFLOW-023) @relation(FUNC-REFLOW-024)

with AUnit.Test_Cases;
with String_Types;               use String_Types;
with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Fill_Tests is

   use type String_Types.String_Type;

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.
   function "&" (L, R : String_Types.String_Type) return String_Types.String_Type renames String_Types."&";

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Fill_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Fill_Test_Access is access all Fill_Test;

   overriding
   function Name (T : Fill_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Fill_Test);

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-024)
   procedure Test_Fill_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-020)
   procedure Test_Fill_Single_Paragraph_Equals_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-021)
   procedure Test_Fill_Two_Paragraphs_One_Blank_Line (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-021)
   procedure Test_Fill_Three_Paragraphs_Varying_Blank_Runs (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-022)
   procedure Test_Fill_Initial_Indent_First_Paragraph_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-023)
   procedure Test_Fill_Embedded_Newlines_Within_Paragraph_Normalised (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Fill_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Fill Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Fill_Test) is
   begin
      --  FUNC-REFLOW-024
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fill_Empty_Input'Access, AUnit.Format ("Fill: empty input returns empty output")));

      --  FUNC-REFLOW-020
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Single_Paragraph_Equals_Wrap'Access,
          AUnit.Format ("Fill: single paragraph produces same output as Wrap")));

      --  FUNC-REFLOW-021
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Two_Paragraphs_One_Blank_Line'Access,
          AUnit.Format ("Fill: two paragraphs separated by one blank line")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Three_Paragraphs_Varying_Blank_Runs'Access,
          AUnit.Format ("Fill: three paragraphs preserve exact blank-line run count")));

      --  FUNC-REFLOW-022
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Initial_Indent_First_Paragraph_Only'Access,
          AUnit.Format ("Fill: Initial_Indent applies only to first paragraph's first line")));

      --  FUNC-REFLOW-023
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Embedded_Newlines_Within_Paragraph_Normalised'Access,
          AUnit.Format ("Fill: embedded newlines within paragraph normalised as in Wrap")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-024)
   procedure Test_Fill_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.5
      pragma Unreferenced (T);
      Result : constant String_Type := Reflow.Fill (Empty_String);
   begin
      Assert_Equal (Result, Empty_String, "Fill of empty input must return empty String_Type");
   end Test_Fill_Empty_Input;

   --  @relation(FUNC-REFLOW-020)
   procedure Test_Fill_Single_Paragraph_Equals_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.1
      pragma Unreferenced (T);
      --  A single paragraph (no blank lines) must produce the same output as Wrap.
      Opts        : constant Reflow.Wrap_Options := (Width => 10, others => <>);
      Input       : constant String_Type := Make_String ("Hello World foo");
      Fill_Result : constant String_Type := Reflow.Fill (Input, Opts);
      Wrap_Result : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      Assert_Equal (Fill_Result, Wrap_Result, "Fill on a single paragraph must produce same output as Wrap");
   end Test_Fill_Single_Paragraph_Equals_Wrap;

   --  @relation(FUNC-REFLOW-021)
   procedure Test_Fill_Two_Paragraphs_One_Blank_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.2
      pragma Unreferenced (T);
      --  Two paragraphs separated by exactly one blank line.
      --  Input:  "Para one" LF LF "Para two"
      --  With Width=80 both paragraphs fit on one line each.
      --  Expected: "Para one" LF LF "Para two"
      Input    : constant String_Type := Make_String ("Para one") & LF & LF & Make_String ("Para two");
      Result   : constant String_Type := Reflow.Fill (Input, (Width => 80, others => <>));
      Expected : constant String_Type := Make_String ("Para one") & LF & LF & Make_String ("Para two");
   begin
      Assert_Equal (Result, Expected, "Fill: two paragraphs separated by one blank line must preserve one blank line");
   end Test_Fill_Two_Paragraphs_One_Blank_Line;

   --  @relation(FUNC-REFLOW-021)
   procedure Test_Fill_Three_Paragraphs_Varying_Blank_Runs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.2
      pragma Unreferenced (T);
      --  Three paragraphs: P1 and P2 separated by 1 blank line, P2 and P3 by 2.
      --  Input:  "P1" LF LF "P2" LF LF LF "P3"
      --  Expected output preserves 1-blank and 2-blank runs exactly.
      Input    : constant String_Type :=
        Make_String ("P1") & LF & LF & Make_String ("P2") & LF & LF & LF & Make_String ("P3");
      Result   : constant String_Type := Reflow.Fill (Input, (Width => 80, others => <>));
      Expected : constant String_Type :=
        Make_String ("P1") & LF & LF & Make_String ("P2") & LF & LF & LF & Make_String ("P3");
   begin
      Assert_Equal (Result, Expected, "Fill: blank-line run counts between paragraphs must be preserved exactly");
   end Test_Fill_Three_Paragraphs_Varying_Blank_Runs;

   --  @relation(FUNC-REFLOW-022)
   procedure Test_Fill_Initial_Indent_First_Paragraph_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.3
      pragma Unreferenced (T);
      --  Initial_Indent applies only to first paragraph's first line.
      --  Subsequent paragraphs use Subsequent_Indent for their first line.
      Opts     : constant Reflow.Wrap_Options :=
        (Width => 80, Initial_Indent => Make_String (">> "), Subsequent_Indent => Empty_String, others => <>);
      Input    : constant String_Type := Make_String ("Para one") & LF & LF & Make_String ("Para two");
      Result   : constant String_Type := Reflow.Fill (Input, Opts);
      --  ">> Para one" LF LF "Para two"
      Expected : constant String_Type := Make_String (">> Para one") & LF & LF & Make_String ("Para two");
   begin
      Assert_Equal (Result, Expected, "Fill: Initial_Indent must apply only to first paragraph's first line");
   end Test_Fill_Initial_Indent_First_Paragraph_Only;

   --  @relation(FUNC-REFLOW-023)
   procedure Test_Fill_Embedded_Newlines_Within_Paragraph_Normalised (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.4
      pragma Unreferenced (T);
      --  A paragraph with internal LF (not a blank line) must have its LF
      --  collapsed as in Wrap step 1.
      --  Input:  "Hello" LF "World" (one paragraph — one LF, not a blank line)
      Input    : constant String_Type := Make_String ("Hello") & LF & Make_String ("World");
      Result   : constant String_Type := Reflow.Fill (Input, (Width => 80, others => <>));
      Expected : constant String_Type := Make_String ("Hello World");
   begin
      Assert_Equal (Result, Expected, "Fill: single LF within a paragraph must be normalised to space");
   end Test_Fill_Embedded_Newlines_Within_Paragraph_Normalised;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Fill_Test_Access := new Fill_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Fill_Tests;
