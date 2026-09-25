-------------------------------------------------------------------------------
--  aclida_docgen - Markdown_Escape: CommonMark escaping of model text (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The exactly-once escaping passes of the Markdown renderer (tech spec
--  section 3.6): inline metacharacter escaping (backslash first), the block
--  line-start guard, the GFM table-cell single-line collapse, and the
--  inline-code span wrapper for token fields.  Non-ASCII bytes are never
--  decoded, re-encoded, or altered (FUNC-MKDN-017).

package body Aclida_Docgen.Markdown_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Inline metacharacter escaping
   ---------------------------------------------------------------------------

   --  True for the inline metacharacter set (backslash included; it is
   --  escaped first by scanning the SOURCE left-to-right and never
   --  re-scanning inserted bytes).
   function Is_Inline_Metacharacter (C : Character) return Boolean is
     (C = '\'
      or else C = '`'
      or else C = '*'
      or else C = '_'
      or else C = '['
      or else C = ']'
      or else C = '<'
      or else C = '>'
      or else C = '|');

   --  Backslash-escapes every inline metacharacter of Text (one pass).
   function Escape_Inline (Text : String) return String is
      Out_Buf : String (1 .. 2 * Text'Length) := [others => ' '];
      Out_Len : Natural := 0;
   begin
      for C of Text loop
         if Is_Inline_Metacharacter (C) then
            Out_Len               := Out_Len + 1;
            Out_Buf (Out_Len)     := '\';
         end if;
         Out_Len           := Out_Len + 1;
         Out_Buf (Out_Len) := C;
      end loop;
      return Out_Buf (1 .. Out_Len);
   end Escape_Inline;

   ---------------------------------------------------------------------------
   --  Block line-start guard
   ---------------------------------------------------------------------------

   --  True for the single characters that open a block construct at a line
   --  start (backtick included; '~' is the tilde-fence opener).
   function Is_Block_Opener (C : Character) return Boolean is
     (C = '#'
      or else C = '>'
      or else C = '-'
      or else C = '+'
      or else C = '*'
      or else C = '`'
      or else C = '~');

   --  True for a digit (ordered-list marker run).
   function Is_Digit (C : Character) return Boolean is
     (C in '0' .. '9');

   --  Applies the block line-start guard to one (already inline-escaped)
   --  line: backslash-escapes the first non-space character when it would
   --  open a block construct, or a digit run's '.'/')' marker.
   function Guard_Line (Line : String) return String is
      First_Non_Space : Natural := 0;
   begin
      for I in Line'Range loop
         if Line (I) /= ' ' and then Line (I) /= ASCII.HT then
            First_Non_Space := I;
            exit;
         end if;
      end loop;

      if First_Non_Space = 0 then
         return Line;
      end if;

      if Is_Block_Opener (Line (First_Non_Space)) then
         return
           Line (Line'First .. First_Non_Space - 1)
           & "\" & Line (First_Non_Space .. Line'Last);
      end if;

      if Is_Digit (Line (First_Non_Space)) then
         declare
            Stop : Natural := First_Non_Space;
         begin
            while Stop <= Line'Last and then Is_Digit (Line (Stop)) loop
               Stop := Stop + 1;
            end loop;
            if Stop <= Line'Last
              and then (Line (Stop) = '.' or else Line (Stop) = ')')
            then
               return
                 Line (Line'First .. Stop - 1)
                 & "\" & Line (Stop .. Line'Last);
            end if;
         end;
      end if;

      return Line;
   end Guard_Line;

   ---------------------------------------------------------------------------
   --  Inline-code spans (token fields)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-016)
   function Code_Span (Token : String) return String is
      Longest : Natural := 0;
      Run     : Natural := 0;
      Fence   : Natural;
   begin
      for C of Token loop
         if C = '`' then
            Run := Run + 1;
            if Run > Longest then
               Longest := Run;
            end if;
         else
            Run := 0;
         end if;
      end loop;

      if Longest = 0 then
         return "`" & Token & "`";
      end if;

      Fence := Longest + 1;
      declare
         Fence_Image : constant String (1 .. Fence) := [others => '`'];
         Padded      : constant Boolean :=
           Token'Length = 0
           or else Token (Token'First) = '`'
           or else Token (Token'Last) = '`';
         Content     : constant String :=
           (if Padded then " " & Token & " " else Token);
      begin
         return Fence_Image & Content & Fence_Image;
      end;
   end Code_Span;

   ---------------------------------------------------------------------------
   --  Free text
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-016)
   --  @relation(FUNC-MKDN-017)
   function Escape_Text (Text : String) return String is
      Inlined : constant String := Escape_Inline (Text);
      Result  : String (1 .. Inlined'Length + Text'Length) := [others => ' '];
      Out_Len : Natural := 0;
      Pos     : Natural := Inlined'First;
   begin
      if Text'Length = 0 then
         return "";
      end if;

      --  Guard each LF-delimited line of the inline-escaped text.
      while Pos <= Inlined'Last loop
         declare
            Stop : Natural := Pos;
         begin
            while Stop <= Inlined'Last and then Inlined (Stop) /= ASCII.LF loop
               Stop := Stop + 1;
            end loop;
            declare
               Guarded : constant String :=
                 Guard_Line (Inlined (Pos .. Stop - 1));
            begin
               Result (Out_Len + 1 .. Out_Len + Guarded'Length) := Guarded;
               Out_Len := Out_Len + Guarded'Length;
            end;
            if Stop <= Inlined'Last then
               Out_Len           := Out_Len + 1;
               Result (Out_Len)  := ASCII.LF;
               Pos               := Stop + 1;
            else
               Pos := Inlined'Last + 1;
            end if;
         end;
      end loop;

      return Result (1 .. Out_Len);
   end Escape_Text;

   --  @relation(FUNC-MKDN-016)
   function Escape_Table_Cell (Text : String) return String is
      Collapsed : String (1 .. Text'Length + 1) := [others => ' '];
      Out_Len   : Natural := 0;
      I         : Natural := Text'First;
   begin
      while I <= Text'Last loop
         if Text (I) = ASCII.LF then
            --  Collapse the LF and any following blank-line run to one space.
            I := I + 1;
            while I <= Text'Last
              and then (Text (I) = ASCII.LF
                        or else Text (I) = ' '
                        or else Text (I) = ASCII.HT)
            loop
               I := I + 1;
            end loop;
            Out_Len           := Out_Len + 1;
            Collapsed (Out_Len) := ' ';
         else
            Out_Len             := Out_Len + 1;
            Collapsed (Out_Len) := Text (I);
            I                   := I + 1;
         end if;
      end loop;

      return Escape_Text (Collapsed (1 .. Out_Len));
   end Escape_Table_Cell;

end Aclida_Docgen.Markdown_Escape;
