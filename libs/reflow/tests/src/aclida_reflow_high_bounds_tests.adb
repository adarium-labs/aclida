-------------------------------------------------------------------------------
--  Aclida.Reflow High-Bounds Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.Reflow;
with Aclida.UTF_8;

package body Aclida_Reflow_High_Bounds_Tests is

   package Reflow renames Aclida.Reflow;

   subtype UTF8 is Aclida.UTF_8.UTF_8_String;

   type High_Test is new AUnit.Test_Cases.Test_Case with null record;
   type High_Test_Access is access all High_Test;

   overriding
   function Name (T : High_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out High_Test);

   --  One octet at the top of Positive.
   High : constant UTF8 (Positive'Last .. Positive'Last) := "a";

   procedure Test_Wrap_And_Fill (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Wrapped : constant UTF8 := Reflow.Wrap (High);
      Filled  : constant UTF8 := Reflow.Fill (High);
   begin
      Assert (Wrapped'First = 1, "the wrapped text has a lower bound of 1");
      Assert (Wrapped = "a", "the wrapped text is the octet");
      Assert (Filled'First = 1, "the filled text has a lower bound of 1");
      Assert (Filled = "a", "the filled text is the octet");
   end Test_Wrap_And_Fill;

   procedure Test_Wrap_With_High_Indents (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Options : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Initial_Indent => High, Subsequent_Indent => High);
      Wrapped : constant UTF8 := Reflow.Wrap ("b", Options);
   begin
      Assert (Reflow.Initial_Indent (Options)'First = 1, "the initial indent has a lower bound of 1");
      Assert (Reflow.Initial_Indent (Options) = "a", "the initial indent is the octet");
      Assert (Reflow.Subsequent_Indent (Options)'First = 1, "the subsequent indent has a lower bound of 1");
      Assert (Wrapped'First = 1, "the wrapped text has a lower bound of 1");
      Assert (Wrapped = "ab", "the initial indent precedes the text");
   end Test_Wrap_With_High_Indents;

   procedure Test_Indent_And_Dedent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Indented  : constant UTF8 := Reflow.Indent (High, "  ");
      Prefixed  : constant UTF8 := Reflow.Indent ("b", High);
      Dedented  : constant UTF8 := Reflow.Dedent (High);
      Unchanged : constant UTF8 := Reflow.Indent ("", High);
   begin
      Assert (Indented'First = 1, "the indented text has a lower bound of 1");
      Assert (Indented = "  a", "the text is indented");
      Assert (Prefixed'First = 1, "the text indented by a high-bounds prefix has a lower bound of 1");
      Assert (Prefixed = "ab", "the prefix precedes the text");
      Assert (Dedented'First = 1, "the dedented text has a lower bound of 1");
      Assert (Dedented = "a", "the text has no common indent");
      Assert (Unchanged'First = 1, "the empty indented text has a lower bound of 1");
   end Test_Indent_And_Dedent;

   procedure Test_Truncate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Fits      : constant UTF8 := Reflow.Truncate (High, 5);
      Cut       : constant UTF8 := Reflow.Truncate ("abcdef", 4, High);
      Too_Short : constant UTF8 := Reflow.Truncate ("abcdef", 1, High);
   begin
      Assert (Fits'First = 1, "the text that fits has a lower bound of 1");
      Assert (Fits = "a", "the text that fits is returned");
      Assert (Cut'First = 1, "the truncated text has a lower bound of 1");
      Assert (Cut = "abca", "the high-bounds ellipsis ends the truncated text");
      Assert (Too_Short'First = 1, "the result in a narrow width has a lower bound of 1");
   end Test_Truncate;

   overriding
   function Name (T : High_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow High-Bounds Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out High_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Wrap_And_Fill'Access, AUnit.Format ("High bounds: Wrap and Fill")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_With_High_Indents'Access, AUnit.Format ("High bounds: Wrap options indents")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Indent_And_Dedent'Access, AUnit.Format ("High bounds: Indent and Dedent")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Truncate'Access, AUnit.Format ("High bounds: Truncate")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant High_Test_Access := new High_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_High_Bounds_Tests;
