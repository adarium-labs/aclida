-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @relation(FUNC-HELP-001)

--  T7 migration (ADR-0006, ADR-0019):
--  This body operates on String_Type end-to-end. It no longer round-trips
--  user-facing content through To_Latin_1, which previously corrupted
--  non-Latin-1 codepoints under the wide_string / wide_wide_string /
--  uxstring anystrings backends. Width tracking uses
--  Aclida.Style.Visible_Width: terminal display columns, ANSI escapes
--  ignored, wide characters counted by umwi (FUNC-HELP-016, KI-020).
--
--  The definition-list primitives (Measure_Definition_Width,
--  Render_Definition_List) and the annotation helpers only they use moved to
--  the private child Aclida.CLI.Help.List_Layout (ADR-0036, answer A2,
--  llr_12_help.28).

with Aclida.CLI.Style_Seam;

package body Aclida.CLI.Help.Layout
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Module-level constants
   ---------------------------------------------------------------------------

   --  ASCII-range Character_Type constants. Character literals are safe
   --  across all anystrings backends thanks to Ada literal resolution.
   --  ASCII.LF is Standard.Character, so we convert via 'Val ('Pos (...))
   --  to obtain the matching Character_Type code point.
   Space_CT : constant Character_Type := ' ';
   LF_CT    : constant Character_Type := Character_Type'Val (Character'Pos (ASCII.LF));
   LF_S     : constant String_Type := From_Character (LF_CT);

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Build a String_Type of Count ASCII spaces using anystrings.Head,
   --  which "truncates or right-pads Source to exactly Count characters".
   --  With an empty source it degenerates to producing Count Pad chars.
   function Spaces (Count : Natural) return String_Type
   is (Head (Empty_String, Count, Space_CT));

   ---------------------------------------------------------------------------
   --  Pad_Right
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Right-pad Text with spaces to exactly Width code points.  Head counts
   --  storage units on the standard and wide_string back ends, so the
   --  padding is built from the code-point count of Text instead: one space
   --  is one code point on every back end.
   function Pad_Right (Text : String_Type; Width : Positive) return String_Type
   is (Text & Spaces (Width - Code_Point_Length (Text)));

   ---------------------------------------------------------------------------
   --  Percent_Of
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Percent_Of (Width : Positive; Percent : Natural) return Natural
   is (Width / 100 * Percent + Width mod 100 * Percent / 100);

   ---------------------------------------------------------------------------
   --  Word_Wrap
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Code-point aware word-wrapping. Breaks lines at ASCII space or LF,
   --  preserves embedded LFs as hard breaks, and measures words in
   --  terminal columns with Aclida.Style.Visible_Width (not with the v1
   --  code-point approximation Aclida.CLI.Terminal_Seam.Display_Width). No Latin-1
   --  round-trip: input and output flow as String_Type end-to-end.
   function Word_Wrap (Text : String_Type; Width : Positive; Indent : Natural := 0) return String_Type is
      Text_Len        : constant Natural := Length (Text);
      Indent_S        : constant String_Type := Spaces (Indent);
      Space_S         : constant String_Type := From_Character (Space_CT);
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);

      Result      : String_Type := Empty_String;
      Line_Length : Natural := 0;
      Word_Start  : Positive := 1;
      In_Word     : Boolean := False;
   begin
      if Text_Len = 0 then
         return Empty_String;
      end if;

      for I in 1 .. Text_Len loop
         declare
            C : constant Character_Type := Element (Text, I);
         begin
            if C = Space_CT or else C = LF_CT then
               if In_Word then
                  declare
                     Word     : constant String_Type := Slice (Text, Word_Start, I - 1);
                     Word_Len : constant Natural := Aclida.CLI.Style_Seam.Visible_Width (Word);
                  begin
                     if Line_Length = 0 then
                        Result := Result & Indent_S & Word;
                        Line_Length := Word_Len;
                     elsif Line_Length + 1 + Word_Len <= Effective_Width then
                        Result := Result & Space_S & Word;
                        Line_Length := Line_Length + 1 + Word_Len;
                     else
                        --  Break before this word.
                        Result := Result & LF_S & Indent_S & Word;
                        Line_Length := Word_Len;
                     end if;
                  end;
                  In_Word := False;
               end if;
               if C = LF_CT then
                  Result := Result & LF_S;
                  Line_Length := 0;
               end if;
            else
               if not In_Word then
                  Word_Start := I;
                  In_Word := True;
               end if;
            end if;
         end;
      end loop;

      --  Flush trailing word (if the text did not end on whitespace).
      if In_Word then
         declare
            Word     : constant String_Type := Slice (Text, Word_Start, Text_Len);
            Word_Len : constant Natural := Aclida.CLI.Style_Seam.Visible_Width (Word);
         begin
            if Line_Length = 0 then
               Result := Result & Indent_S & Word;
            elsif Line_Length + 1 + Word_Len <= Effective_Width then
               Result := Result & Space_S & Word;
            else
               Result := Result & LF_S & Indent_S & Word;
            end if;
         end;
      end if;

      return Result;
   end Word_Wrap;

   ---------------------------------------------------------------------------
   --  Hanging_Wrap
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Hanging_Wrap (Text : String_Type; Width : Positive; Indent : Natural) return String_Type is
      Wrapped  : constant String_Type := Word_Wrap (Text, (if Indent < Width then Width - Indent else 1));
      Last     : constant Natural := Length (Wrapped);
      Indent_S : constant String_Type := Spaces (Indent);
      Result   : String_Type := Empty_String;
   begin
      for I in 1 .. Last loop
         declare
            C : constant Character_Type := Element (Wrapped, I);
         begin
            Result := Result & From_Character (C);
            --  Continuation lines start at the cell column; blank lines stay
            --  empty.
            if C = LF_CT and then I < Last and then Element (Wrapped, I + 1) /= LF_CT then
               Result := Result & Indent_S;
            end if;
         end;
      end loop;
      return Result;
   end Hanging_Wrap;

   ---------------------------------------------------------------------------
   --  Wrap_Lines
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Wrap_Lines (Text : String_Type; Width : Positive) return String_Type is
      Text_Len   : constant Natural := Length (Text);
      Result     : String_Type := Empty_String;
      Line_Start : Positive := 1;

      --  One source line (no LF): verbatim when it fits, else wrapped with
      --  its continuation lines indented like the line itself.
      function Wrap_One (Line : String_Type) return String_Type is
         Line_Len : constant Natural := Length (Line);
         Lead     : Natural := 0;
      begin
         if Aclida.CLI.Style_Seam.Visible_Width (Line) <= Width then
            return Line;
         end if;
         while Lead < Line_Len and then Element (Line, Lead + 1) = Space_CT loop
            Lead := Lead + 1;
         end loop;
         return Spaces (Lead) & Hanging_Wrap (Slice (Line, Lead + 1, Line_Len), Width, Lead);
      end Wrap_One;
   begin
      for I in 1 .. Text_Len loop
         if Element (Text, I) = LF_CT then
            Result := Result & Wrap_One (Slice (Text, Line_Start, I - 1)) & LF_S;
            Line_Start := I + 1;
         end if;
      end loop;
      if Line_Start <= Text_Len then
         Result := Result & Wrap_One (Slice (Text, Line_Start, Text_Len));
      end if;
      return Result;
   end Wrap_Lines;

end Aclida.CLI.Help.Layout;
