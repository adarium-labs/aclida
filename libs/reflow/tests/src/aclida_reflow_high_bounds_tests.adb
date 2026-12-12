-------------------------------------------------------------------------------
--  Aclida.Reflow High-Bounds Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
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

   LF : constant Character := Ada.Characters.Latin_1.LF;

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

   --  Nine-space indents: the indent buffers are sized by the exact indent,
   --  not by the text length.
   procedure Test_Wrap_Fill_Nine_Space_Indents (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Nine : constant UTF8 (1 .. 9) := [others => ' '];

      Initial_Options : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 10, Initial_Indent => Nine);
      Subsequent_Options : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 4, Subsequent_Indent => Nine);
   begin
      Assert
        (Reflow.Wrap ("aa bb", Initial_Options) = Nine & "aa" & LF & "bb",
         "a 9-space initial indent precedes the first line without an exception");
      Assert
        (Reflow.Fill ("aa bb", Initial_Options) = Nine & "aa" & LF & "bb",
         "a 9-space initial indent is accepted by Fill");
      Assert
        (Reflow.Wrap ("aa bb cc", Subsequent_Options) = "aa" & LF & Nine & "bb" & LF & Nine & "cc",
         "a 9-space subsequent indent precedes every later line without an exception");
      Assert
        (Reflow.Fill ("aa bb cc", Subsequent_Options) = "aa" & LF & Nine & "bb" & LF & Nine & "cc",
         "a 9-space subsequent indent is accepted by Fill");
   end Test_Wrap_Fill_Nine_Space_Indents;

   --  A tab width close to Positive'Last on text without tabs: the expanded
   --  length is the text length and no intermediate overflows.
   procedure Test_Tab_Width_Near_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Options : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Tab_Width => Positive'Last - 2);
   begin
      Assert (Reflow.Wrap_Bytes ("x", Options) = 1, "Wrap_Bytes of x with a huge tab width is 1");
      Assert (Reflow.Wrap ("x", Options) = "x", "Wrap of x with a huge tab width is x");
      Assert (Reflow.Fill ("x", Options) = "x", "Fill of x with a huge tab width is x");
   end Test_Tab_Width_Near_Positive_Last;

   procedure Check_Measures (Label : String; Text : UTF8; Options : Reflow.Wrap_Options) is
   begin
      Assert
        (Reflow.Wrap_Bytes (Text, Options) = Reflow.Wrap (Text, Options)'Length,
         "Wrap_Bytes equals the length of Wrap: " & Label);
      Assert
        (Reflow.Fill_Bytes (Text, Options) = Reflow.Fill (Text, Options)'Length,
         "Fill_Bytes equals the length of Fill: " & Label);
   end Check_Measures;

   --  The measured lengths agree with the emitted results on a panel: tabs,
   --  multi-octet text, styles, indents, empty input, blank lines and LF endings.
   procedure Test_Measures_Match_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      E_Acute : constant UTF8 := Character'Val (16#C3#) & Character'Val (16#A9#);
      E_Euro  : constant UTF8 := Character'Val (16#E2#) & Character'Val (16#82#) & Character'Val (16#AC#);
      ESC     : constant Character := Ada.Characters.Latin_1.ESC;
      Red     : constant UTF8 := ESC & "[31m" & "red" & ESC & "[0m";
      Blank_Lines : constant UTF8 := "p1 a" & LF & LF & LF & "p2 b" & LF;
      Indents  : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 8, Initial_Indent => "> ", Subsequent_Indent => "  ");
      Tabbed   : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 6, Tab_Width => 4);
      Wide     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 5, Ambiguous_Wide => True);
      Styled   : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 5, Preserve_Ansi => True);
      Default  : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options;
   begin
      Check_Measures ("tabs", "a" & Character'Val (9) & "bb" & Character'Val (9) & "ccc d", Tabbed);
      Check_Measures ("multi-octet", E_Acute & E_Euro & " ok " & E_Acute & E_Acute, Wide);
      Check_Measures ("styles", Red & " words here and more", Styled);
      Check_Measures ("indents", "one two three four five six", Indents);
      Check_Measures ("empty", "", Default);
      Check_Measures ("fill blank lines", Blank_Lines, Indents);
      Check_Measures ("fill CRLF blank", "x" & Character'Val (13) & LF & "   " & LF & "y", Indents);
   end Test_Measures_Match_Output;

   --  Wrap_Fits is False when the result would exceed Natural'Last, and it is
   --  decided without allocating that result: 16 000 lines, each carrying a
   --  150 000-space indent, come to about 2.4 * 10**9 octets.
   procedure Test_Wrap_Fits_Rejects_Overlong_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Words   : constant := 16_000;
      Text    : UTF8 (1 .. 2 * Words - 1) := [others => ' '];
      Indent  : constant UTF8 (1 .. 150_000) := [others => ' '];
      Options : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 1, Subsequent_Indent => Indent);
   begin
      for I in 1 .. Words loop
         Text (2 * I - 1) := 'w';
      end loop;
      Assert (not Reflow.Wrap_Fits (Text, Options), "Wrap_Fits is False when the output exceeds Natural'Last");
      Assert (not Reflow.Fill_Fits (Text, Options), "Fill_Fits is False when the output exceeds Natural'Last");
      Assert (Reflow.Wrap_Fits ("w", Options), "Wrap_Fits is True for a short text");
   end Test_Wrap_Fits_Rejects_Overlong_Output;

   --  Nonblank_Count and the Indent postcondition length.
   procedure Test_Indent_Length_And_Nonblank_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_34_reflow_indent_dedent.5
      pragma Unreferenced (T);
      Text     : constant UTF8 := "a" & LF & "  " & LF & " b" & LF & Character'Val (9) & Character'Val (13) & LF;
      Expected : constant UTF8 :=
        "> a" & LF & "  " & LF & ">  b" & LF & Character'Val (9) & Character'Val (13) & LF;
      Indented : constant UTF8 := Reflow.Indent (Text, "> ");
   begin
      Assert (Reflow.Nonblank_Count (Text) = 2, "two lines hold a character other than space, tab or CR");
      Assert (Reflow.Nonblank_Count ("") = 0, "the empty text has no nonblank line");
      Assert (Indented'Length = Text'Length + 2 * 2, "Indent adds the prefix to each nonblank line");
      Assert (Indented = Expected, "Indent prefixes the nonblank lines only");
   end Test_Indent_Length_And_Nonblank_Count;

   --  Two tabs of Positive'Last - 2 columns: the pads are counted, not written, so
   --  the second word does not fit and the line breaks before "b".  The result is
   --  "a" LF "b", 3 octets, for Wrap and for Fill.
   procedure Test_Huge_Tab_Pads_Break_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Text    : constant UTF8 := "a" & Ada.Characters.Latin_1.HT & Ada.Characters.Latin_1.HT & "b";
      Options : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Tab_Width => Positive'Last - 2);
   begin
      Assert (Reflow.Wrap_Fits (Text, Options), "Wrap_Fits is True when the tab pads only force a break");
      Assert (Reflow.Wrap_Bytes (Text, Options) = 3, "Wrap_Bytes is 3 for a, LF and b");
      Assert (Reflow.Wrap (Text, Options) = "a" & LF & "b", "Wrap breaks before b and drops the pads");
      Assert (Reflow.Fill_Fits (Text, Options), "Fill_Fits is True when the tab pads only force a break");
      Assert (Reflow.Fill_Bytes (Text, Options) = 3, "Fill_Bytes is 3 for a, LF and b");
      Assert (Reflow.Fill (Text, Options) = "a" & LF & "b", "Fill breaks before b and drops the pads");
   end Test_Huge_Tab_Pads_Break_Line;

   --  A tab whose pad fits on the line is written: its spaces are the exact
   --  expansion, for a moderate tab width (8) and for a large one (1000).
   procedure Test_Tab_Pads_Written_Exact_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Moderate_Pad : constant UTF8 (1 .. 7) := [others => ' '];
      Large_Pad    : constant UTF8 (1 .. 999) := [others => ' '];
      Text         : constant UTF8 := "a" & Ada.Characters.Latin_1.HT & "b";
      Moderate     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 20, Tab_Width => 8);
      Large        : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 1_500, Tab_Width => 1_000);
   begin
      Assert (Reflow.Wrap (Text, Moderate) = "a" & Moderate_Pad & "b", "Wrap writes the 7-space pad of tab width 8");
      Assert (Reflow.Wrap_Bytes (Text, Moderate) = 9, "Wrap_Bytes of the moderate case is 9");
      Assert (Reflow.Fill (Text, Moderate) = "a" & Moderate_Pad & "b", "Fill writes the 7-space pad of tab width 8");
      Assert (Reflow.Fill_Bytes (Text, Moderate) = 9, "Fill_Bytes of the moderate case is 9");
      Assert (Reflow.Wrap (Text, Large) = "a" & Large_Pad & "b", "Wrap writes the 999-space pad of tab width 1000");
      Assert (Reflow.Wrap_Bytes (Text, Large) = 1_001, "Wrap_Bytes of the large case is 1001");
      Assert (Reflow.Fill (Text, Large) = "a" & Large_Pad & "b", "Fill writes the 999-space pad of tab width 1000");
      Assert (Reflow.Fill_Bytes (Text, Large) = 1_001, "Fill_Bytes of the large case is 1001");
   end Test_Tab_Pads_Written_Exact_Length;

   --  Leading tabs of Positive'Last - 2 columns: their pads alone exceed
   --  Natural'Last octets, so both measures answer False without an exception.
   procedure Test_Head_Tab_Pads_Overflow_Not_Fit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Text    : constant UTF8 := Ada.Characters.Latin_1.HT & Ada.Characters.Latin_1.HT & "a";
      Options : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Tab_Width => Positive'Last - 2);
   begin
      Assert (not Reflow.Wrap_Fits (Text, Options), "Wrap_Fits is False when the leading pads overflow Natural'Last");
      Assert (not Reflow.Fill_Fits (Text, Options), "Fill_Fits is False when the leading pads overflow Natural'Last");
   end Test_Head_Tab_Pads_Overflow_Not_Fit;

   --  Leading tabs whose pads fit.  The 1 000 000-octet pad is only counted: the
   --  materialised outputs are checked at 16 and 1 000 octets, because
   --  Stored_String.Append takes time quadratic in the length of its buffer.
   procedure Test_Head_Tab_Pads_Fit_Exact_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Pad_16    : constant UTF8 (1 .. 16) := [others => ' '];
      Pad_1000  : constant UTF8 (1 .. 1_000) := [others => ' '];
      Moderate  : constant UTF8 := Ada.Characters.Latin_1.HT & Ada.Characters.Latin_1.HT & "a";
      Large     : constant UTF8 := Ada.Characters.Latin_1.HT & "a";
      Mod_Opts  : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Tab_Width => 8);
      Kilo_Opts : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Tab_Width => 1_000);
      Mega_Opts : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Tab_Width => 1_000_000);
   begin
      Assert (Reflow.Wrap_Fits (Moderate, Mod_Opts), "Wrap_Fits is True for two leading tabs of width 8");
      Assert (Reflow.Wrap_Bytes (Moderate, Mod_Opts) = 17, "Wrap_Bytes of two leading tabs of width 8 is 17");
      Assert (Reflow.Wrap (Moderate, Mod_Opts) = Pad_16 & "a", "Wrap writes the two leading pads");
      Assert (Reflow.Fill_Fits (Moderate, Mod_Opts), "Fill_Fits is True for two leading tabs of width 8");
      Assert (Reflow.Fill_Bytes (Moderate, Mod_Opts) = 17, "Fill_Bytes of two leading tabs of width 8 is 17");
      Assert (Reflow.Fill (Moderate, Mod_Opts) = Pad_16 & "a", "Fill writes the two leading pads");

      Assert (Reflow.Wrap_Fits (Large, Mega_Opts), "Wrap_Fits is True for a leading pad under Natural'Last");
      Assert (Reflow.Wrap_Bytes (Large, Mega_Opts) = 1_000_001, "Wrap_Bytes of the 1 000 000 leading pad is 1000001");
      Assert (Reflow.Fill_Fits (Large, Mega_Opts), "Fill_Fits is True for a leading pad under Natural'Last");
      Assert (Reflow.Fill_Bytes (Large, Mega_Opts) = 1_000_001, "Fill_Bytes of the 1 000 000 leading pad is 1000001");

      Assert (Reflow.Wrap (Large, Kilo_Opts) = Pad_1000 & "a", "Wrap writes the 1 000 leading pad");
      Assert (Reflow.Fill (Large, Kilo_Opts) = Pad_1000 & "a", "Fill writes the 1 000 leading pad");
   end Test_Head_Tab_Pads_Fit_Exact_Length;

   --  One million and forty-eight thousand line feeds: the N + 1 lines are all
   --  blank and each emits one LF.  Counted only, so the run is never built.
   procedure Test_Fill_Blank_Run_Counted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Count   : constant := 1_048_576;
      Text    : constant UTF8 (1 .. Count) := [others => LF];
      Options : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options;
   begin
      Assert (Reflow.Fill_Fits (Text, Options), "Fill_Fits is True for 1 048 576 line feeds");
      Assert (Reflow.Fill_Bytes (Text, Options) = Count + 1, "Fill_Bytes is one LF per blank line");
   end Test_Fill_Blank_Run_Counted;

   --  A run of 1 000 line feeds is built, and the built Fill is the run of 1 001 LF.
   procedure Test_Fill_Blank_Run_Built (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Text     : constant UTF8 (1 .. 1_000) := [others => LF];
      Expected : constant UTF8 (1 .. 1_001) := [others => LF];
      Options  : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options;
   begin
      Assert (Reflow.Fill_Bytes (Text, Options) = 1_001, "Fill_Bytes of 1 000 line feeds is 1001");
      Assert (Reflow.Fill (Text, Options) = Expected, "Fill builds the 1 001 line feeds");
   end Test_Fill_Blank_Run_Built;

   --  Blank lines and a terminal LF: the paragraph separators are unchanged.
   procedure Test_Fill_Blank_Lines_Semantics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      Text    : constant UTF8 := "p1 a" & LF & LF & LF & "p2 b" & LF;
      Options : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options;
   begin
      Assert
        (Reflow.Fill (Text, Options) = "p1 a" & LF & LF & LF & "p2 b" & LF & LF,
         "Fill keeps the separators of blank lines and a terminal LF");
      Assert (Reflow.Fill_Bytes (Text, Options) = 13, "Fill_Bytes of the blank-line panel is 13");
   end Test_Fill_Blank_Lines_Semantics;

   procedure Check_Degenerate
     (Label : String; Text : UTF8; Options : Reflow.Wrap_Options; Wrapped : UTF8; Filled : UTF8) is
   begin
      Assert (Reflow.Wrap_Fits (Text, Options), "Wrap_Fits is True: " & Label);
      Assert (Reflow.Fill_Fits (Text, Options), "Fill_Fits is True: " & Label);
      Assert (Reflow.Wrap_Bytes (Text, Options) = Wrapped'Length, "Wrap_Bytes: " & Label);
      Assert (Reflow.Fill_Bytes (Text, Options) = Filled'Length, "Fill_Bytes: " & Label);
      Assert (Reflow.Wrap (Text, Options) = Wrapped, "Wrap result: " & Label);
      Assert (Reflow.Fill (Text, Options) = Filled, "Fill result: " & Label);
   end Check_Degenerate;

   --  Degenerate inputs: an isolated ESC is dropped by the tokenizer, which leaves no token.
   --  Wrap_Fits, Fill_Fits, Wrap and Fill are total on them.  Expected values are the output
   --  of main d81296ab, which raised Constraint_Error on an input reduced to ESC characters,
   --  and on Fill of ESC LF; the values for those inputs follow the same rules as the others.
   procedure Test_Degenerate_Inputs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.9
      --@covers llr_33_reflow_fill.6
      pragma Unreferenced (T);
      ESC  : constant Character := Ada.Characters.Latin_1.ESC;
      HT   : constant Character := Ada.Characters.Latin_1.HT;
      Dflt : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options;
      Brk  : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 3, Long_Word_Policy => Reflow.Break_Anywhere);
      Ind  : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Initial_Indent => "> ", Subsequent_Indent => "  ");
   begin
      Check_Degenerate ("ESC", "" & ESC, Dflt, "", "");
      Check_Degenerate ("ESC ESC ESC", ESC & ESC & ESC, Dflt, "", "");
      Check_Degenerate ("ESC with indents", "" & ESC, Ind, "", "");
      Check_Degenerate ("ESC ESC with Break_Anywhere", ESC & ESC, Brk, "", "");
      Check_Degenerate ("ESC LF", ESC & LF, Dflt, " ", "" & LF);
      Check_Degenerate ("unterminated CSI", ESC & "[", Dflt, "[", "[");
      Check_Degenerate
        ("two unterminated CSI", ESC & "[" & ESC & "[", Dflt, ESC & "[" & ESC & "[", ESC & "[" & ESC & "[");
      Check_Degenerate ("unterminated OSC", ESC & "]8;;", Dflt, "]8;;", "]8;;");
      Check_Degenerate ("ESC and blank", ESC & " ", Dflt, " ", " ");
      Check_Degenerate ("blank and ESC", " " & ESC, Dflt, " ", " ");
      Check_Degenerate ("ESC and a word", ESC & "x", Dflt, "x", "x");
      Check_Degenerate ("a word and ESC", "x" & ESC, Dflt, "x", "x");
      Check_Degenerate ("ESC and a long word", ESC & "abcdefg", Brk, "abcdefg", "abcdefg");
      Check_Degenerate ("empty", "", Ind, "", "");
      Check_Degenerate ("LF", "" & LF, Dflt, " ", LF & LF);
      Check_Degenerate ("two LF", LF & LF, Dflt, "  ", LF & LF & LF);
      Check_Degenerate ("blanks", "   ", Dflt, "   ", "" & LF);
      Check_Degenerate ("tab", "" & HT, Dflt, [1 .. 8 => ' '], "" & LF);
      Check_Degenerate ("blanks with indents", "   ", Ind, "> " & "   ", "" & LF);
      Check_Degenerate ("LF with indents", "" & LF, Ind, ">  ", LF & LF);
   end Test_Degenerate_Inputs;

   overriding
   function Name (T : High_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow High-Bounds Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out High_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Degenerate_Inputs'Access, AUnit.Format ("Capacity: degenerate inputs are total")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Wrap_And_Fill'Access, AUnit.Format ("High bounds: Wrap and Fill")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_With_High_Indents'Access, AUnit.Format ("High bounds: Wrap options indents")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Indent_And_Dedent'Access, AUnit.Format ("High bounds: Indent and Dedent")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Truncate'Access, AUnit.Format ("High bounds: Truncate")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Fill_Nine_Space_Indents'Access, AUnit.Format ("Capacity: 9-space Wrap and Fill indents")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Tab_Width_Near_Positive_Last'Access, AUnit.Format ("Capacity: tab width near Positive'Last")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Measures_Match_Output'Access, AUnit.Format ("Capacity: Wrap_Bytes and Fill_Bytes match output")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Fits_Rejects_Overlong_Output'Access, AUnit.Format ("Capacity: Wrap_Fits False when overlong")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Indent_Length_And_Nonblank_Count'Access,
          AUnit.Format ("Capacity: Indent length and Nonblank_Count")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Huge_Tab_Pads_Break_Line'Access, AUnit.Format ("Capacity: huge tab pads break the line")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Pads_Written_Exact_Length'Access,
          AUnit.Format ("Capacity: written tab pads have the exact length")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Head_Tab_Pads_Overflow_Not_Fit'Access,
          AUnit.Format ("Capacity: leading tab pads overflow gives Fits False")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Head_Tab_Pads_Fit_Exact_Length'Access,
          AUnit.Format ("Capacity: leading tab pads that fit have the exact length")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fill_Blank_Run_Counted'Access,
          AUnit.Format ("Capacity: Fill_Bytes over 1 048 576 line feeds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fill_Blank_Run_Built'Access, AUnit.Format ("Capacity: Fill builds a blank-line run")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fill_Blank_Lines_Semantics'Access, AUnit.Format ("Capacity: Fill blank lines keep separators")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant High_Test_Access := new High_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_High_Bounds_Tests;
