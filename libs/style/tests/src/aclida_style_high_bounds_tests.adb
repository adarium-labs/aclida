-------------------------------------------------------------------------------
--  Aclida.Style High-Bounds Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Hyperlinks;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_High_Bounds_Tests is

   package Style renames Aclida.Style;

   subtype UTF8 is Aclida.UTF_8.UTF_8_String;

   type High_Test is new AUnit.Test_Cases.Test_Case with null record;
   type High_Test_Access is access all High_Test;

   overriding
   function Name (T : High_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out High_Test);

   --  One octet at the top of Positive.
   High : constant UTF8 (Positive'Last .. Positive'Last) := "a";

   --  One control octet (LF) at the top of Positive: an invalid URL.
   High_Url : constant UTF8 (Positive'Last .. Positive'Last) := [Character'Val (10)];

   ESC : constant Character := Character'Val (16#1B#);

   --  OSC 8 sequence of the label "a" and the URL "http://x".
   OSC_8_Of_A : constant String := [ESC, ']'] & "8;;http://x" & [ESC, '\'] & "a" & [ESC, ']'] & "8;;" & [ESC, '\'];

   function Supported_Caps return Termicap.Capabilities.Terminal_Capabilities
   is (Aclida_Style_Test_Support.Make_Caps
         (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Supported));

   function Unsupported_Caps return Termicap.Capabilities.Terminal_Capabilities
   is (Aclida_Style_Test_Support.Make_Caps
         (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Unsupported));

   procedure Test_Render_Style_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Output : constant UTF8 := Style.Render (Style.New_Style.With_Bold, High, Supported_Caps);
   begin
      Assert (Output'First = 1, "the rendered text has a lower bound of 1");
      Assert (Output = [ESC, '[', '1', 'm', 'a', ESC, '[', '0', 'm'], "the text is wrapped in the SGR open and reset");
   end Test_Render_Style_Non_Empty;

   procedure Test_Render_Style_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Output : constant UTF8 := Style.Render (Style.New_Style, High, Supported_Caps);
   begin
      Assert (Output'First = 1, "the pass-through text has a lower bound of 1");
      Assert (Output = "a", "an empty style returns the text");
   end Test_Render_Style_Empty;

   procedure Test_Hyperlink_Plain_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Output : constant UTF8 := Style.Hyperlink ("", High, Unsupported_Caps, Style.Plain_Text);
   begin
      Assert (Output'First = 1, "the label fallback has a lower bound of 1");
      Assert (Output = "a", "the label is returned");
   end Test_Hyperlink_Plain_Text;

   procedure Test_Hyperlink_Text_Then_URL (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Empty_Url : constant UTF8 := Style.Hyperlink ("", High, Unsupported_Caps, Style.Text_Then_URL);
      With_Url  : constant UTF8 := Style.Hyperlink ("http://x", High, Unsupported_Caps, Style.Text_Then_URL);
   begin
      Assert (Empty_Url'First = 1, "the label and URL form has a lower bound of 1");
      Assert (Empty_Url = "a ()", "an empty URL gives the label and empty parentheses");
      Assert (With_Url'First = 1, "the label and URL form has a lower bound of 1");
      Assert (With_Url = "a (http://x)", "the label is followed by the URL in parentheses");
   end Test_Hyperlink_Text_Then_URL;

   procedure Test_Hyperlink_OSC8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Output : constant UTF8 := Style.Hyperlink ("http://x", High, Supported_Caps);
   begin
      Assert (Output'First = 1, "the OSC 8 sequence has a lower bound of 1");
      Assert (Output = OSC_8_Of_A, "the label sits between the OSC 8 open and close");
   end Test_Hyperlink_OSC8;

   procedure Test_Try_Hyperlink_Plain_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      R : constant Style.Hyperlink_Result := Style.Try_Hyperlink ("", High, Unsupported_Caps, Style.Plain_Text);
   begin
      Assert (Style.Is_Ok (R), "an empty URL is valid");
      Assert (Style.Get_Value (R)'First = 1, "the label fallback has a lower bound of 1");
      Assert (Style.Get_Value (R) = "a", "the label is returned");
   end Test_Try_Hyperlink_Plain_Text;

   procedure Test_Try_Hyperlink_Text_Then_URL (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      R : constant Style.Hyperlink_Result :=
        Style.Try_Hyperlink ("http://x", High, Unsupported_Caps, Style.Text_Then_URL);
   begin
      Assert (Style.Is_Ok (R), "the URL is valid");
      Assert (Style.Get_Value (R)'First = 1, "the label and URL form has a lower bound of 1");
      Assert (Style.Get_Value (R) = "a (http://x)", "the label is followed by the URL in parentheses");
   end Test_Try_Hyperlink_Text_Then_URL;

   procedure Test_Try_Hyperlink_OSC8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      R : constant Style.Hyperlink_Result := Style.Try_Hyperlink ("http://x", High, Supported_Caps);
   begin
      Assert (Style.Is_Ok (R), "the URL is valid");
      Assert (Style.Get_Value (R)'First = 1, "the OSC 8 sequence has a lower bound of 1");
      Assert (Style.Get_Value (R) = OSC_8_Of_A, "the label sits between the OSC 8 open and close");
   end Test_Try_Hyperlink_OSC8;

   procedure Test_Strip_Ansi_And_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      Stripped : constant UTF8 := Style.Strip_Ansi (High);
   begin
      Assert (Stripped'First = 1, "the stripped text has a lower bound of 1");
      Assert (Stripped = "a", "the text is returned");
      Assert (Style.Visible_Width (High) = 1, "the width of one octet is one column");
   end Test_Strip_Ansi_And_Width;

   procedure Test_Strip_Ansi_Width_Multibyte_High (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      --  Two-octet and three-octet scalars (e-acute, kanji) between an SGR open and reset, at the top of Positive.
      Accented : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Kanji    : constant String := [Character'Val (16#E6#), Character'Val (16#BC#), Character'Val (16#A2#)];
      Raw      : constant String := [ESC, '[', '3', '1', 'm'] & Accented & Kanji & [ESC, '[', '0', 'm'];
      Multi    : constant UTF8 (Positive'Last - 13 .. Positive'Last) := Raw;
      Stripped : constant UTF8 := Style.Strip_Ansi (Multi);
   begin
      Assert (Stripped'First = 1, "the stripped text has a lower bound of 1");
      Assert (Stripped = Accented & Kanji, "the SGR sequences are removed and the multi-octet text is kept");
      Assert (Style.Visible_Width (Multi) = 3, "the two-octet scalar is one column, the kanji is two");
   end Test_Strip_Ansi_Width_Multibyte_High;

   procedure Test_Try_Hyperlink_High_Url (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the lower bound of a result is stated by ADR-0045, not by an LLR
      pragma Unreferenced (T);
      R : constant Style.Hyperlink_Result := Style.Try_Hyperlink (High_Url, "a", Supported_Caps);
   begin
      Assert (not Style.Is_Ok (R), "a control octet in the URL is rejected");
      Assert (Style.Get_Error (R).Offending_Index = 1, "the offending index is relative to the first octet");
   end Test_Try_Hyperlink_High_Url;

   overriding
   function Name (T : High_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style High-Bounds Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out High_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Render_Style_Non_Empty'Access, AUnit.Format ("High bounds: Render with a non-empty style")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Render_Style_Empty'Access, AUnit.Format ("High bounds: Render with an empty style")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hyperlink_Plain_Text'Access, AUnit.Format ("High bounds: Hyperlink Plain_Text fallback")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hyperlink_Text_Then_URL'Access, AUnit.Format ("High bounds: Hyperlink Text_Then_URL fallback")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Hyperlink_OSC8'Access, AUnit.Format ("High bounds: Hyperlink OSC 8")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Try_Hyperlink_Plain_Text'Access, AUnit.Format ("High bounds: Try_Hyperlink Plain_Text fallback")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Text_Then_URL'Access, AUnit.Format ("High bounds: Try_Hyperlink Text_Then_URL fallback")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Try_Hyperlink_OSC8'Access, AUnit.Format ("High bounds: Try_Hyperlink OSC 8")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Try_Hyperlink_High_Url'Access, AUnit.Format ("High bounds: Try_Hyperlink with a high-bounds URL")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_Ansi_And_Width'Access, AUnit.Format ("High bounds: Strip_Ansi and Visible_Width")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_Ansi_Width_Multibyte_High'Access,
          AUnit.Format ("High bounds: Strip_Ansi and Visible_Width with multi-octet text")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant High_Test_Access := new High_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_High_Bounds_Tests;
