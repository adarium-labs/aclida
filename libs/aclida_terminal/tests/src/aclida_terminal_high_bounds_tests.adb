-------------------------------------------------------------------------------
--  Aclida.Terminal High-Bounds Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;

package body Aclida_Terminal_High_Bounds_Tests is

   package Term renames Aclida.Terminal;

   subtype UTF8 is Aclida.UTF_8.UTF_8_String;

   type High_Test is new AUnit.Test_Cases.Test_Case with null record;
   type High_Test_Access is access all High_Test;

   overriding
   function Name (T : High_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out High_Test);

   --  One octet at the top of Positive.
   High : constant UTF8 (Positive'Last .. Positive'Last) := "a";

   procedure Test_Plain_And_Styled (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Text'First = 1 and text of Plain, Styled; no LLR states Plain or Styled
      pragma Unreferenced (T);
      Plain_Text  : constant UTF8 := Term.Text (Term.Plain (High));
      Styled_Text : constant UTF8 := Term.Text (Term.Styled (Aclida.Style.New_Style.With_Bold, High));
   begin
      Assert (Plain_Text'First = 1, "the text of a plain buffer has a lower bound of 1");
      Assert (Plain_Text = "a", "the text of a plain buffer is the octet");
      Assert (Styled_Text'First = 1, "the text of a styled buffer has a lower bound of 1");
      Assert (Styled_Text = "a", "the text of a styled buffer is the octet");
   end Test_Plain_And_Styled;

   procedure Test_Repeat_And_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts 'First = 1, text and width, no Byte_Length/'Length check (llr_41_terminal_capacity.4)
      pragma Unreferenced (T);
      Repeated : constant UTF8 := Term.Text (Term.Repeat_Plain (High, 2));
   begin
      Assert (Repeated'First = 1, "the repeated text has a lower bound of 1");
      Assert (Repeated = "aa", "the octet is repeated");
      Assert (Term.Display_Width (High) = 1, "the width of one octet is one column");
   end Test_Repeat_And_Width;

   procedure Test_Combinators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts 'First = 1, Concat, Indent text; no Byte_Length/'Length (llr_41_terminal_capacity.1, .3)
      pragma Unreferenced (T);
      Joined   : constant UTF8 := Term.Text (Term.Concat (Term.Plain (High), Term.Plain (High)));
      Indented : constant UTF8 := Term.Text (Term.Indent (Term.Plain (High), 2));
   begin
      Assert (Joined'First = 1, "the concatenated text has a lower bound of 1");
      Assert (Joined = "aa", "the texts are concatenated");
      Assert (Indented'First = 1, "the indented text has a lower bound of 1");
      Assert (Indented = "  a", "the text is indented");
   end Test_Combinators;

   procedure Test_Emit_And_Render (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the in-memory capture clause of llr_39_nfr.4, whose verification is review, not test
      pragma Unreferenced (T);
      Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   begin
      Term.Emit (Sink, Term.Plain (High));
      declare
         Captured : constant UTF8 := Term.Captured (Sink);
      begin
         Assert (Captured'First = 1, "the captured text has a lower bound of 1");
         Assert (Captured = "a", "the octet is captured");
      end;
   end Test_Emit_And_Render;

   overriding
   function Name (T : High_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Terminal High-Bounds Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out High_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Plain_And_Styled'Access, AUnit.Format ("High bounds: Plain and Styled buffers")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Repeat_And_Width'Access, AUnit.Format ("High bounds: Repeat_Plain and Display_Width")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Combinators'Access, AUnit.Format ("High bounds: Concat and Indent")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Emit_And_Render'Access, AUnit.Format ("High bounds: Emit and Captured")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant High_Test_Access := new High_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_High_Bounds_Tests;
