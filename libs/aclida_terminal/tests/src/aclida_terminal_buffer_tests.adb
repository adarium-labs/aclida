-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  Aclida.Terminal Buffer Tests — Implementation
--
--  Exercises the pure constructors and combinators of Aclida.Terminal:
--  Plain, Styled, Concat, Append_Newline, Indent, Repeat_Plain, and
--  Display_Width. The invariant that user-composed String_Type values
--  never carry ANSI escape bytes is preserved by construction here -- we
--  only check structural properties (text content, span counts, span
--  offsets, code-point width).
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;

with Aclida.Style;
with Aclida.Terminal;

package body Aclida_Terminal_Buffer_Tests is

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
   procedure Test_Append_Newline (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Zero_Is_Identity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Single_Line (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Multi_Line_Shifts_Spans (T : in out AUnit.Test_Cases.Test_Case'Class);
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
      AUnit.Test_Cases.Add_Routine (Self, (Test_Plain_Empty'Access, AUnit.Format ("Plain (Empty_String)")));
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
        (Self, (Test_Append_Newline'Access, AUnit.Format ("Append_Newline appends one LF, spans unchanged")));
      AUnit.Test_Cases.Add_Routine (Self, (Test_Indent_Zero_Is_Identity'Access, AUnit.Format ("Indent (B, 0) = B")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Indent_Single_Line'Access, AUnit.Format ("Indent prepends N spaces on a single-line buffer")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Indent_Multi_Line_Shifts_Spans'Access,
          AUnit.Format ("Indent inserts N spaces after every internal LF and shifts spans")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Repeat_Plain_Zero'Access, AUnit.Format ("Repeat_Plain (C, 0) = Empty_Buffer")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Repeat_Plain_N'Access, AUnit.Format ("Repeat_Plain (C, N) produces N copies, no spans")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Display_Width_String'Access,
          AUnit.Format ("Display_Width (S) = Code_Point_Length (S) (v1 code-point approximation)")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Display_Width_Code_Points'Access, AUnit.Format ("KI-046 H: Display_Width counts code points")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Display_Width_Buffer'Access,
          AUnit.Format ("Display_Width (B) = Code_Point_Length (B.Text) (v1 code-point approximation)")));
   end Register_Tests;

   ----------------------------------------------------------------------------
   --  Test implementations
   ----------------------------------------------------------------------------

   procedure Test_Plain_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (Empty_String);
   begin
      Assert (Length (B.Text) = 0, "Plain (Empty_String).Text should be empty");
      Assert
        (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B.Spans)) = 0,
         "Plain (Empty_String).Spans should be empty");
   end Test_Plain_Empty;

   procedure Test_Plain_NonEmpty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Input : constant String_Type := To_String_Type ("hello");
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (Input);
   begin
      Assert (B.Text = Input, "Plain.Text should equal the input");
      Assert (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B.Spans)) = 0, "Plain.Spans should be empty");
   end Test_Plain_NonEmpty;

   procedure Test_Styled_Empty_Drops_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, Empty_String);
   begin
      Assert (Length (B.Text) = 0, "Styled empty Text should remain empty");
      Assert (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B.Spans)) = 0, "Styled (empty) should drop the span");
   end Test_Styled_Empty_Drops_Span;

   procedure Test_Styled_NonEmpty_Has_One_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      Input : constant String_Type := To_String_Type ("ERROR");
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, Input);
   begin
      Assert (B.Text = Input, "Styled.Text should equal the input");
      Assert
        (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B.Spans)) = 1,
         "Styled non-empty should produce exactly one span");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Style_Span_Vectors.Element (B.Spans, 1);
      begin
         Assert (Span.Start_Offset = 1, "Span Start_Offset should be 1");
         Assert (Span.Length = Length (Input), "Span Length should cover the full text");
      end;
   end Test_Styled_NonEmpty_Has_One_Span;

   procedure Test_Concat_Empty_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      C : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat (Aclida.Terminal.Empty_Buffer, Aclida.Terminal.Empty_Buffer);
   begin
      Assert (Length (C.Text) = 0, "Empty & Empty stays empty");
      Assert (Natural (Aclida.Terminal.Style_Span_Vectors.Length (C.Spans)) = 0, "Empty & Empty has no spans");
   end Test_Concat_Empty_Empty;

   procedure Test_Concat_Shifts_Right_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Cyan);
      L     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (To_String_Type ("hello "));
      R     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, To_String_Type ("world"));
      C     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Concat (L, R);
   begin
      Assert (C.Text = To_String_Type ("hello world"), "Concatenated text should be 'hello world'");
      Assert
        (Natural (Aclida.Terminal.Style_Span_Vectors.Length (C.Spans)) = 1,
         "L has no spans + R has one span -> one span in result");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Style_Span_Vectors.Element (C.Spans, 1);
      begin
         Assert (Span.Start_Offset = 7, "Span should be shifted by Length (L.Text) = 6 -> Start_Offset 7");
         Assert (Span.Length = 5, "Span length should be 'world' = 5");
      end;
   end Test_Concat_Shifts_Right_Spans;

   procedure Test_Append_Newline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B0 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (To_String_Type ("hi"));
      B1 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Append_Newline (B0);
   begin
      Assert (Length (B1.Text) = 3, "Length should grow by 1 (LF)");
      declare
         Last : constant Character_Type := Element (B1.Text, Length (B1.Text));
      begin
         Assert (Last = Character_Type'Val (Character'Pos (ASCII.LF)), "Last code point should be LF");
      end;
   end Test_Append_Newline;

   procedure Test_Indent_Zero_Is_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B0 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (To_String_Type ("abc"));
      B1 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 0);
   begin
      Assert (B1.Text = B0.Text, "Indent (B, 0).Text should equal B.Text");
   end Test_Indent_Zero_Is_Identity;

   procedure Test_Indent_Single_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B0 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (To_String_Type ("abc"));
      B1 : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 4);
   begin
      Assert (B1.Text = To_String_Type ("    abc"), "Indent prepends 4 spaces");
   end Test_Indent_Single_Line;

   procedure Test_Indent_Multi_Line_Shifts_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      --  Two-line buffer with a styled span on the second line.
      B0    : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat
          (Aclida.Terminal.Plain
             (To_String_Type ("one") & From_Character (Character_Type'Val (Character'Pos (ASCII.LF)))),
           Aclida.Terminal.Styled (Style, To_String_Type ("two")));
      B1    : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Indent (B0, 2);
   begin
      --  Expected text: "  one\n  two"
      Assert
        (B1.Text
         = (To_String_Type ("  one")
            & From_Character (Character_Type'Val (Character'Pos (ASCII.LF)))
            & To_String_Type ("  two")),
         "Indent should insert 2 spaces at start of each line");
      Assert (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B1.Spans)) = 1, "Span count preserved");
      declare
         Span : constant Aclida.Terminal.Style_Span := Aclida.Terminal.Style_Span_Vectors.Element (B1.Spans, 1);
      begin
         --  Original span on "two" was at Start_Offset 5 in B0
         --  ("one\ntwo" -> "two" begins at offset 5).
         --  After indent: 2 spaces inserted before "one", plus 2 more
         --  after the LF -> total shift = 4 -> new Start_Offset 9.
         Assert (Span.Start_Offset = 9, "Indent should shift second-line span by 2 (initial) + 2 (post-LF) = 4");
         Assert (Span.Length = 3, "Span length should remain 3");
      end;
   end Test_Indent_Multi_Line_Shifts_Spans;

   procedure Test_Repeat_Plain_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Repeat_Plain ('-', 0);
   begin
      Assert (Length (B.Text) = 0, "Repeat_Plain (_, 0) should be empty");
   end Test_Repeat_Plain_Zero;

   procedure Test_Repeat_Plain_N (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Repeat_Plain ('-', 5);
   begin
      Assert (B.Text = To_String_Type ("-----"), "Repeat_Plain ('-', 5) should produce '-----'");
      Assert (Natural (Aclida.Terminal.Style_Span_Vectors.Length (B.Spans)) = 0, "Repeat_Plain has no spans");
   end Test_Repeat_Plain_N;

   procedure Test_Display_Width_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant String_Type := To_String_Type ("hello");
   begin
      Assert
        (Aclida.Terminal.Display_Width (S) = Code_Point_Length (S),
         "Display_Width (S) should match Code_Point_Length (S)");
   end Test_Display_Width_String;

   --  v1 width is the code-point count on every back end (KI-046 H,
   --  2026-11-18): U+00E9 is 2 bytes on standard, U+1F600 is 4 bytes on
   --  standard and 2 UTF-16 units on wide_string.
   procedure Test_Display_Width_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Raw     : constant String :=
        "a"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: the bytes must decode on every back end");
      declare
         S : constant String_Type := String_Types.Get_Value (Decoded);
         B : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (S);
      begin
         Assert (Aclida.Terminal.Display_Width (S) = 3, "'a', U+00E9, U+1F600 are 3 code points");
         Assert (Aclida.Terminal.Display_Width (B) = 3, "the buffer holding them is 3 code points wide");
      end;
   end Test_Display_Width_Code_Points;

   procedure Test_Display_Width_Buffer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Green);
      B     : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat
          (Aclida.Terminal.Plain (To_String_Type ("hello ")), Aclida.Terminal.Styled (Style, To_String_Type ("world")));
   begin
      Assert
        (Aclida.Terminal.Display_Width (B) = Code_Point_Length (B.Text),
         "Display_Width (B) should equal Code_Point_Length (B.Text) under v1");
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
