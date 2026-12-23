-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @relation(FUNC-HELP-001)

--  UTF-8 text end-to-end (ADR-0045, utf8-u5d P1a). Widths of columns are
--  measured with Aclida.Style.Visible_Width (terminal display columns, ANSI
--  escapes ignored). Pad_Right counts code points with
--  Aclida.Terminal.Display_Width. Cuts happen only at ASCII space or LF, which
--  never occur inside a multi-byte UTF-8 sequence, so every slice copied here
--  is well-formed UTF-8. The results are accumulated in
--  Aclida.UTF_8_Storage.Stored_String (a UTF_8_String variable cannot grow:
--  its bounds are fixed by its initial value).
--
--  The definition-list primitives (Measure_Definition_Width,
--  Render_Definition_List) and the annotation helpers only they use moved to
--  the private child Aclida.CLI.Help.List_Layout (ADR-0036, answer A2,
--  llr_12_help.28).

with Aclida.Style;
with Aclida.UTF_8_Storage;

package body Aclida.CLI.Help.Layout
  with SPARK_Mode => Off
is

   package Store renames Aclida.UTF_8_Storage;

   ---------------------------------------------------------------------------
   --  Module-level constants
   ---------------------------------------------------------------------------

   LF_CH : constant Character := ASCII.LF;
   LF_S  : constant Aclida.UTF_8.UTF_8_String := [ASCII.LF];

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Count ASCII spaces, as UTF-8 text.
   function Spaces (Count : Natural) return Aclida.UTF_8.UTF_8_String
   is ([1 .. Count => ' ']);

   ---------------------------------------------------------------------------
   --  Pad_Right
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Right-pad Text with spaces to exactly Width code points.  The result
   --  is built in one piece: Text, then Width - N spaces (N the code-point
   --  count of Text).  Its lower bound is 1; Text is copied by its length, so
   --  a Text whose lower bound is not 1 is handled.
   function Pad_Right (Text : Aclida.UTF_8.UTF_8_String; Width : Positive) return Aclida.UTF_8.UTF_8_String is
      Pad_Count : constant Natural := Width - Aclida.Terminal.Display_Width (Text);
      Result    : String (1 .. Text'Length + Pad_Count) := [others => ' '];
   begin
      Result (1 .. Text'Length) := Text;
      return Result;
   end Pad_Right;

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

   --  Breaks lines at ASCII space or LF, preserves embedded LFs as hard
   --  breaks, and measures words in terminal columns with
   --  Aclida.Style.Visible_Width.
   function Word_Wrap
     (Text : Aclida.UTF_8.UTF_8_String; Width : Positive; Indent : Natural := 0) return Aclida.UTF_8.UTF_8_String
   is
      Indent_S        : constant Aclida.UTF_8.UTF_8_String := Spaces (Indent);
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);

      Result      : Store.Stored_String;
      Line_Length : Natural := 0;
      Word_Start  : Positive := Text'First;
      In_Word     : Boolean := False;
   begin
      if Text'Length = 0 then
         return "";
      end if;

      for I in Text'Range loop
         declare
            C : constant Character := Text (I);
         begin
            if C = ' ' or else C = LF_CH then
               if In_Word then
                  declare
                     Word     : constant Aclida.UTF_8.UTF_8_String := Text (Word_Start .. I - 1);
                     Word_Len : constant Natural := Aclida.Style.Visible_Width (Word);
                  begin
                     if Line_Length = 0 then
                        Store.Append (Result, Indent_S & Word);
                        Line_Length := Word_Len;
                     elsif Line_Length + 1 + Word_Len <= Effective_Width then
                        Store.Append (Result, " " & Word);
                        Line_Length := Line_Length + 1 + Word_Len;
                     else
                        --  Break before this word.
                        Store.Append (Result, LF_S & Indent_S & Word);
                        Line_Length := Word_Len;
                     end if;
                  end;
                  In_Word := False;
               end if;
               if C = LF_CH then
                  Store.Append (Result, LF_S);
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
            Word     : constant Aclida.UTF_8.UTF_8_String := Text (Word_Start .. Text'Last);
            Word_Len : constant Natural := Aclida.Style.Visible_Width (Word);
         begin
            if Line_Length = 0 then
               Store.Append (Result, Indent_S & Word);
            elsif Line_Length + 1 + Word_Len <= Effective_Width then
               Store.Append (Result, " " & Word);
            else
               Store.Append (Result, LF_S & Indent_S & Word);
            end if;
         end;
      end if;

      return Store.Value (Result);
   end Word_Wrap;

   ---------------------------------------------------------------------------
   --  Hanging_Wrap
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Hanging_Wrap
     (Text : Aclida.UTF_8.UTF_8_String; Width : Positive; Indent : Natural) return Aclida.UTF_8.UTF_8_String
   is
      Wrapped    : constant Aclida.UTF_8.UTF_8_String :=
        Word_Wrap (Text, (if Indent < Width then Width - Indent else 1));
      Indent_S   : constant Aclida.UTF_8.UTF_8_String := Spaces (Indent);
      Result     : Store.Stored_String;
      Line_Start : Positive := Wrapped'First;
   begin
      --  Copy line by line, cutting only after an LF, so every copied slice
      --  is well-formed UTF-8.
      for I in Wrapped'Range loop
         if Wrapped (I) = LF_CH then
            Store.Append (Result, Wrapped (Line_Start .. I));
            Line_Start := I + 1;
            --  Continuation lines start at the cell column; blank lines stay
            --  empty.
            if I < Wrapped'Last and then Wrapped (I + 1) /= LF_CH then
               Store.Append (Result, Indent_S);
            end if;
         end if;
      end loop;
      Store.Append (Result, Wrapped (Line_Start .. Wrapped'Last));
      return Store.Value (Result);
   end Hanging_Wrap;

   ---------------------------------------------------------------------------
   --  Wrap_Lines
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Wrap_Lines (Text : Aclida.UTF_8.UTF_8_String; Width : Positive) return Aclida.UTF_8.UTF_8_String is
      Result     : Store.Stored_String;
      Line_Start : Positive := Text'First;

      --  One source line (no LF): verbatim when it fits, else wrapped with
      --  its continuation lines indented like the line itself.
      function Wrap_One (Line : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
         Lead : Natural := 0;
      begin
         if Aclida.Style.Visible_Width (Line) <= Width then
            return Line;
         end if;
         while Lead < Line'Length and then Line (Line'First + Lead) = ' ' loop
            Lead := Lead + 1;
         end loop;
         return Spaces (Lead) & Hanging_Wrap (Line (Line'First + Lead .. Line'Last), Width, Lead);
      end Wrap_One;
   begin
      for I in Text'Range loop
         if Text (I) = LF_CH then
            Store.Append (Result, Wrap_One (if Line_Start < I then Text (Line_Start .. I - 1) else ""));
            Store.Append (Result, LF_S);
            Line_Start := I + 1;
         end if;
      end loop;
      if Line_Start <= Text'Last then
         Store.Append (Result, Wrap_One (Text (Line_Start .. Text'Last)));
      end if;
      return Store.Value (Result);
   end Wrap_Lines;

end Aclida.CLI.Help.Layout;
