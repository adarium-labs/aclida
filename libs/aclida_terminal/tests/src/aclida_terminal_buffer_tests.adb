-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  Aclida.Terminal Buffer Tests — Implementation
--
--  Exercises the pure constructors and combinators of Aclida.Terminal:
--  Plain, Styled, Concat, Append_Newline, Indent, Repeat_Plain, and
--  Display_Width. The invariant that user-composed text never carries ANSI
--  escape bytes is preserved by construction here -- we only check
--  structural properties (text content, span counts, span offsets in code
--  points, code-point width).
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Ada.Characters.Latin_1;

with Termicap.Capabilities;
with Termicap.Color;

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with Aclida_Terminal_Test_Support;

package body Aclida_Terminal_Buffer_Tests is

   LF : constant Character := Ada.Characters.Latin_1.LF;

   --  U+00E9 (two octets) and U+2192 (three octets), spelled as octets so
   --  that the test sources stay ASCII.
   E_ACUTE : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
   ARROW   : constant Aclida.UTF_8.UTF_8_String :=
     Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#);

   type Buffer_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Buffer_Test_Access is access all Buffer_Test;

   overriding
   function Name (Self : Buffer_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Buffer_Test);

   --  Test prototypes

   procedure Test_Plain_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Plain_NonEmpty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Styled_Empty_Drops_Span (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Styled_NonEmpty_Has_One_Span (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concat_Empty_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concat_Shifts_Right_Spans (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concat_Multi_Octet_Shifts_In_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append_Newline (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Zero_Is_Identity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Single_Line (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Multi_Line_Shifts_Spans (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Multi_Octet_Shifts_In_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Cuts_Span_At_LF (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Cuts_Span_At_LF_Multi_Octet (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Span_Over_Two_LFs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Span_After_LF (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Repeat_Plain_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Repeat_Plain_N (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Display_Width_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Display_Width_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Display_Width_Buffer (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Buffer_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal Buffer Tests");
   end Name;

   overriding
   procedure Register_Tests (Self : in out Buffer_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (Self, (Test_Plain_Empty'Access, AUnit.Format ("Plain ("""")")));
      AUnit.Test_Cases.Add_Routine (Self, (Test_Plain_NonEmpty'Access, AUnit.Format ("Plain non-empty")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Styled_Empty_Drops_Span'Access, AUnit.Format ("Styled with empty Text yields no span")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Styled_NonEmpty_Has_One_Span'Access, AUnit.Format ("Styled with text yields one span covering all")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Concat_Empty_Empty'Access, AUnit.Format ("Concat (Empty, Empty) preserves emptiness")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Concat_Shifts_Right_Spans'Access, AUnit.Format ("Concat shifts right operand spans by Length (L)")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Concat_Multi_Octet_Shifts_In_Code_Points'Access,
          AUnit.Format ("Concat shifts spans in code points across a multi-octet left operand")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Append_Newline'Access, AUnit.Format ("Append_Newline appends one LF, spans unchanged")));
      AUnit.Test_Cases.Add_Routine (Self, (Test_Indent_Zero_Is_Identity'Access, AUnit.Format ("Indent (B, 0) = B")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Indent_Single_Line'Access, AUnit.Format ("Indent prepends N spaces on a single-line buffer")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Multi_Line_Shifts_Spans'Access,
          AUnit.Format ("Indent inserts N spaces after every internal LF and shifts spans")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Multi_Octet_Shifts_In_Code_Points'Access,
          AUnit.Format ("Indent shifts spans in code points around a multi-octet text and an LF")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Cuts_Span_At_LF'Access,
          AUnit.Format ("Indent cuts a span at its LF: the inserted indent is not styled (ASCII)")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Cuts_Span_At_LF_Multi_Octet'Access,
          AUnit.Format ("Indent cuts a span at its LF, multi-octet text, colored render exact")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Span_Over_Two_LFs'Access,
          AUnit.Format ("Indent cuts a span crossing two LFs into three styled pieces")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Span_After_LF'Access, AUnit.Format ("Indent keeps a span starting just after an LF whole")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Repeat_Plain_Zero'Access, AUnit.Format ("Repeat_Plain (C, 0) = Empty_Buffer")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Repeat_Plain_N'Access, AUnit.Format ("Repeat_Plain (C, N) produces N copies, no spans")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Display_Width_String'Access,
          AUnit.Format ("Display_Width (S) = code-point count of S (v1 code-point approximation)")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Display_Width_Code_Points'Access, AUnit.Format ("KI-046 H: Display_Width counts code points")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Display_Width_Buffer'Access,
          AUnit.Format ("Display_Width (B) = code-point count of Text (B) (v1 code-point approximation)")));
   end Register_Tests;

   ----------------------------------------------------------------------------
   --  Test implementations
   ----------------------------------------------------------------------------

   procedure Test_Plain_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Plain of empty text has no text and no span (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain ("");
   begin
      Assert (Aclida.Terminal.Text (B)'Length = 0, "Plain ("""").Text should be empty");
      Assert (Aclida.Terminal.Span_Count (B) = 0, "Plain ("""").Spans should be empty");
   end Test_Plain_Empty;

   procedure Test_Plain_NonEmpty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Plain keeps its text and has no span (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Input : constant Aclida.UTF_8.UTF_8_String := "hello";
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (Input);
   begin
      Assert (Aclida.Terminal.Text (B) = Input, "Plain.Text should equal the input");
      Assert (Aclida.Terminal.Span_Count (B) = 0, "Plain.Spans should be empty");
   end Test_Plain_NonEmpty;

   procedure Test_Styled_Empty_Drops_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Styled of empty text drops its span (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "");
   begin
      Assert (Aclida.Terminal.Text (B)'Length = 0, "Styled empty Text should remain empty");
      Assert (Aclida.Terminal.Span_Count (B) = 0, "Styled (empty) should drop the span");
   end Test_Styled_Empty_Drops_Span;

   procedure Test_Styled_NonEmpty_Has_One_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Styled of text yields one span over the text (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      Input : constant Aclida.UTF_8.UTF_8_String := "ERROR";
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, Input);
   begin
      Assert (Aclida.Terminal.Text (B) = Input, "Styled.Text should equal the input");
      Assert (Aclida.Terminal.Span_Count (B) = 1, "Styled non-empty should produce exactly one span");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Span_At (B, 1);
      begin
         Assert (Span.Start_Offset = 1, "Span Start_Offset should be 1");
         Assert (Span.Length = Input'Length, "Span Length should cover the full text");
      end;
   end Test_Styled_NonEmpty_Has_One_Span;

   procedure Test_Concat_Empty_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Concat of two empty buffers stays empty (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      C : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat (Aclida.Terminal.Empty_Buffer, Aclida.Terminal.Empty_Buffer);
   begin
      Assert (Aclida.Terminal.Text (C)'Length = 0, "Empty & Empty stays empty");
      Assert (Aclida.Terminal.Span_Count (C) = 0, "Empty & Empty has no spans");
   end Test_Concat_Empty_Empty;

   procedure Test_Concat_Shifts_Right_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Concat span shift by left length (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Cyan);
      L     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain ("hello ");
      R     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "world");
      C     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Concat (L, R);
   begin
      Assert (Aclida.Terminal.Text (C) = "hello world", "Concatenated text should be 'hello world'");
      Assert (Aclida.Terminal.Span_Count (C) = 1, "L has no spans + R has one span -> one span in result");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Span_At (C, 1);
      begin
         Assert (Span.Start_Offset = 7, "Span should be shifted by Length (L.Text) = 6 -> Start_Offset 7");
         Assert (Span.Length = 5, "Span length should be 'world' = 5");
      end;
   end Test_Concat_Shifts_Right_Spans;

   --  Regression (O-U4-2): the offsets are code points, not octets. E_ACUTE is
   --  two octets and one code point; ARROW is three octets and one code point.
   procedure Test_Concat_Multi_Octet_Shifts_In_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Concat code-point spans (ADR-0019 O-U4-2; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Cyan);
      L     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (E_ACUTE & LF);
      R     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, ARROW & " ok");
      C     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Concat (L, R);
   begin
      Assert
        (Aclida.Terminal.Text (C) = E_ACUTE & LF & ARROW & " ok", "Concatenated text should keep the UTF-8 octets");
      Assert (Aclida.Terminal.Display_Width (C) = 6, "e-acute, LF, arrow, space, o, k are 6 code points");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Span_At (C, 1);
      begin
         Assert (Span.Start_Offset = 3, "Span starts after e-acute and LF: code point 3, not octet 4");
         Assert (Span.Length = 4, "Span covers arrow and ok = 4 code points, not 6 octets");
      end;
   end Test_Concat_Multi_Octet_Shifts_In_Code_Points;

   procedure Test_Append_Newline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.2
      pragma Unreferenced (T);
      B0     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain ("hi");
      B1     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Append_Newline (B0);
      Text_1 : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Text (B1);
   begin
      Assert (Text_1'Length = 3, "Length should grow by 1 (LF)");
      Assert (Text_1 (Text_1'Last) = LF, "Last octet should be LF");
   end Test_Append_Newline;

   procedure Test_Indent_Zero_Is_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent by zero keeps the text (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B0 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain ("abc");
      B1 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 0);
   begin
      Assert (Aclida.Terminal.Text (B1) = Aclida.Terminal.Text (B0), "Indent (B, 0).Text should equal B.Text");
   end Test_Indent_Zero_Is_Identity;

   procedure Test_Indent_Single_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent prefixes the line with spaces (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B0 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain ("abc");
      B1 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 4);
   begin
      Assert (Aclida.Terminal.Text (B1) = "    abc", "Indent prepends 4 spaces");
   end Test_Indent_Single_Line;

   procedure Test_Indent_Multi_Line_Shifts_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent after each LF and span shift (ADR-0019; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      --  Two-line buffer with a styled span on the second line.
      B0    : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat (Aclida.Terminal.Plain ("one" & LF), Aclida.Terminal.Styled (Style, "two"));
      B1    : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 2);
   begin
      --  Expected text: "  one\n  two"
      Assert
        (Aclida.Terminal.Text (B1) = "  one" & LF & "  two", "Indent should insert 2 spaces at start of each line");
      Assert (Aclida.Terminal.Span_Count (B1) = 1, "Span count preserved");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Span_At (B1, 1);
      begin
         --  Original span on "two" was at Start_Offset 5 in B0
         --  ("one\ntwo" -> "two" begins at offset 5).
         --  After indent: 2 spaces inserted before "one", plus 2 more
         --  after the LF -> total shift = 4 -> new Start_Offset 9.
         Assert (Span.Start_Offset = 9, "Indent should shift second-line span by 2 (initial) + 2 (post-LF) = 4");
         Assert (Span.Length = 3, "Span length should remain 3");
      end;
   end Test_Indent_Multi_Line_Shifts_Spans;

   --  Regression (O-U4-2): the LF follows a two-octet code point, so the
   --  shift is counted in code points.
   procedure Test_Indent_Multi_Octet_Shifts_In_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent code-point span shift (ADR-0019 O-U4-2; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      B0    : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat (Aclida.Terminal.Plain (E_ACUTE & LF), Aclida.Terminal.Styled (Style, ARROW & " ok"));
      B1    : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 2);
   begin
      Assert
        (Aclida.Terminal.Text (B1) = "  " & E_ACUTE & LF & "  " & ARROW & " ok",
         "Indent should insert 2 spaces at start and after the LF");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Span_At (B1, 1);
      begin
         --  Code point 3 in B0 (e-acute, LF, then arrow). Shift = 2 (leading) +
         --  2 (after the one LF before it) = 4 -> code point 7 in B1.
         Assert (Span.Start_Offset = 7, "Span should start at code point 7 after indenting");
         Assert (Span.Length = 4, "Span length should remain 4 code points");
      end;
   end Test_Indent_Multi_Octet_Shifts_In_Code_Points;

   --  Colored render of a buffer, with no background-dependent style.
   function Colored (B : Aclida.Terminal.Terminal_Buffer) return Aclida.UTF_8.UTF_8_String is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.True_Color);
   begin
      return Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Unknown);
   end Colored;

   function Bold_Of (S : Aclida.UTF_8.UTF_8_String) return Aclida.Terminal.Terminal_Buffer
   is (Aclida.Terminal.Styled (Aclida.Style.New_Style.With_Bold, S));

   procedure Test_Indent_Cuts_Span_At_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent cuts a span at LF (ADR-0019; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (Bold_Of ("a" & LF & "b"), 2);
   begin
      Assert (Aclida.Terminal.Text (B) = "  a" & LF & "  b", "indent text");
      Assert (Aclida.Terminal.Span_Count (B) = 2, "the span is cut at its LF into two pieces");
      Assert (Aclida.Terminal.Span_At (B, 1).Start_Offset = 3, "first piece starts at 'a'");
      Assert (Aclida.Terminal.Span_At (B, 1).Length = 2, "first piece is 'a' and LF only");
      Assert (Aclida.Terminal.Span_At (B, 2).Start_Offset = 7, "second piece starts at 'b' (code point 7)");
      Assert (Aclida.Terminal.Span_At (B, 2).Length = 1, "second piece is 'b'");
      Assert
        (Colored (B) = "  " & Colored (Bold_Of ("a" & LF)) & "  " & Colored (Bold_Of ("b")),
         "colored render: the indents are not styled");
   end Test_Indent_Cuts_Span_At_LF;

   procedure Test_Indent_Cuts_Span_At_LF_Multi_Octet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent cuts multi-octet span at LF (ADR-0019; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (Bold_Of (E_ACUTE & LF & ARROW), 2);
   begin
      Assert (Aclida.Terminal.Text (B) = "  " & E_ACUTE & LF & "  " & ARROW, "indent text, octets preserved");
      Assert (Aclida.Terminal.Span_Count (B) = 2, "two pieces");
      Assert (Aclida.Terminal.Span_At (B, 2).Start_Offset = 7, "arrow starts at code point 7");
      Assert
        (Colored (B) = "  " & Colored (Bold_Of (E_ACUTE & LF)) & "  " & Colored (Bold_Of (ARROW)),
         "colored render, multi-octet: the indents are not styled");
   end Test_Indent_Cuts_Span_At_LF_Multi_Octet;

   procedure Test_Indent_Span_Over_Two_LFs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, span cut at two LFs by Indent (ADR-0019; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (Bold_Of ("a" & LF & "b" & LF & "c"), 1);
   begin
      Assert (Aclida.Terminal.Text (B) = " a" & LF & " b" & LF & " c", "indent text");
      Assert (Aclida.Terminal.Span_Count (B) = 3, "three pieces, one per line");
      Assert
        (Colored (B)
         = " " & Colored (Bold_Of ("a" & LF)) & " " & Colored (Bold_Of ("b" & LF)) & " " & Colored (Bold_Of ("c")),
         "colored render: each line indent is unstyled");
   end Test_Indent_Span_Over_Two_LFs;

   procedure Test_Indent_Span_After_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Indent keeps span after LF whole (ADR-0019; hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      B     : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Indent
          (Aclida.Terminal.Concat (Aclida.Terminal.Plain ("x" & LF), Aclida.Terminal.Styled (Style, "yz")), 2);
   begin
      Assert (Aclida.Terminal.Span_Count (B) = 1, "the span after the LF is not cut");
      Assert (Aclida.Terminal.Span_At (B, 1).Start_Offset = 7, "span starts at 'y' after the indent");
      Assert
        (Colored (B) = "  x" & LF & "  " & Colored (Bold_Of ("yz")),
         "colored render: the indent before the styled span is unstyled");
   end Test_Indent_Span_After_LF;

   procedure Test_Repeat_Plain_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.4
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Repeat_Plain ("-", 0);
   begin
      Assert (Aclida.Terminal.Text (B)'Length = 0, "Repeat_Plain (_, 0) should be empty");
   end Test_Repeat_Plain_Zero;

   procedure Test_Repeat_Plain_N (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: composition, Repeat_Plain repeats the text without spans (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Repeat_Plain ("-", 5);
   begin
      Assert (Aclida.Terminal.Text (B) = "-----", "Repeat_Plain ('-', 5) should produce '-----'");
      Assert (Aclida.Terminal.Span_Count (B) = 0, "Repeat_Plain has no spans");
   end Test_Repeat_Plain_N;

   procedure Test_Display_Width_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Display_Width is the code-point count, v1 approximation (KI-046 H); no LLR covers width
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Terminal.Display_Width ("hello") = 5, "Display_Width (""hello"") should be 5");
   end Test_Display_Width_String;

   --  v1 width is the code-point count (KI-046 H, 2026-11-18): U+00E9 is 2
   --  octets, U+1F600 is 4 octets, each one code point.
   procedure Test_Display_Width_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Display_Width counts code points, not octets (KI-046 H); no LLR covers width
      pragma Unreferenced (T);
      S : constant Aclida.UTF_8.UTF_8_String :=
        "a"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (S);
   begin
      Assert (S'Length = 7, "fixture: 1 + 2 + 4 octets");
      Assert (Aclida.Terminal.Display_Width (S) = 3, "'a', U+00E9, U+1F600 are 3 code points");
      Assert (Aclida.Terminal.Display_Width (B) = 3, "the buffer holding them is 3 code points wide");
   end Test_Display_Width_Code_Points;

   procedure Test_Display_Width_Buffer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Display_Width of a buffer is that of its text, v1 approximation (KI-046 H); no LLR covers width
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Green);
      B     : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat (Aclida.Terminal.Plain ("hello "), Aclida.Terminal.Styled (Style, "world"));
   begin
      Assert
        (Aclida.Terminal.Display_Width (B) = Aclida.Terminal.Display_Width (Aclida.Terminal.Text (B)),
         "Display_Width (B) should equal the code-point count of Text (B) under v1");
      Assert (Aclida.Terminal.Display_Width (B) = 11, "Display_Width should be 11 for 'hello world'");
   end Test_Display_Width_Buffer;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Buffer_Test_Access := new Buffer_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_Buffer_Tests;
