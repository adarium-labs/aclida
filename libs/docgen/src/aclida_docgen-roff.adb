-------------------------------------------------------------------------------
--  aclida_docgen - Roff: man(7) macro writer layer and output buffer (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Deterministic append-only line buffer + macro emitters + the workbench
--  toBlocks paragraph model (tech spec sections 4.1, 4.4).  Only '-' and
--  the line-start control characters of BODY text lines are touched here;
--  macro lines keep their fixed ASCII payloads.

with Aclida_Docgen.Roff_Escape;

package body Aclida_Docgen.Roff
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Decimal image without Integer'Image's leading blank.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural := N;
      Len      : Natural := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp := Tmp / 10;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Decimal_Image;

   ---------------------------------------------------------------------------
   --  Buffer primitive
   ---------------------------------------------------------------------------

   procedure Append_Line (Target : in out Buffer; Raw : String)
   with Post => not Target.Lines.Is_Empty;

   --  Appends Raw as one output line (verbatim, no escaping at this level).
   procedure Append_Line (Target : in out Buffer; Raw : String) is
   begin
      Target.Lines.Append (To_Unbounded_String (Raw));
   end Append_Line;

   ---------------------------------------------------------------------------
   --  Buffer contract
   ---------------------------------------------------------------------------

   function Is_Empty (Target : Buffer) return Boolean
   is (Target.Lines.Is_Empty);

   ---------------------------------------------------------------------------
   --  Control-line emitters (fixed ASCII payloads)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-002)
   procedure Append_Banner (Target : in out Buffer) is
   begin
      Append_Line (Target, Banner_Text);
   end Append_Banner;

   --  @relation(FUNC-MAN-012)
   procedure Append_Th
     (Target        : in out Buffer;
      Title         : String;
      Section_Image : String;
      Date_Image    : String;
      Source_Image  : String;
      Manual_Image  : String) is
   begin
      Append_Line
        (Target,
         ".TH "
         & Title
         & " "
         & Section_Image
         & " """
         & Date_Image
         & """ """
         & Source_Image
         & """ """
         & Manual_Image
         & """");
   end Append_Th;

   --  @relation(FUNC-MAN-002)
   procedure Append_Sh (Target : in out Buffer; Heading : String) is
   begin
      Append_Line (Target, ".SH " & Heading);
   end Append_Sh;

   --  @relation(FUNC-MAN-002)
   procedure Append_Ss (Target : in out Buffer; Heading : String) is
   begin
      Append_Line (Target, ".SS """ & Heading & """");
   end Append_Ss;

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-008)
   procedure Append_Tp (Target : in out Buffer) is
   begin
      Append_Line (Target, ".TP");
   end Append_Tp;

   --  @relation(FUNC-MAN-002)
   procedure Append_Pp (Target : in out Buffer) is
   begin
      Append_Line (Target, ".PP");
   end Append_Pp;

   --  @relation(FUNC-MAN-002)
   --  @relation(REQ-MAN-012)
   procedure Append_Ip_Bullet (Target : in out Buffer) is
   begin
      Append_Line (Target, ".IP \(bu 2");
   end Append_Ip_Bullet;

   --  @relation(FUNC-MAN-002)
   --  @relation(REQ-MAN-012)
   procedure Append_Break (Target : in out Buffer) is
   begin
      Append_Line (Target, ".br");
   end Append_Break;

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-017)
   procedure Append_Indent_Begin (Target : in out Buffer; Indent_Image : String := "4") is
   begin
      Append_Line (Target, ".RS " & Indent_Image);
   end Append_Indent_Begin;

   --  @relation(FUNC-MAN-002)
   procedure Append_Indent_End (Target : in out Buffer) is
   begin
      Append_Line (Target, ".RE");
   end Append_Indent_End;

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-017)
   procedure Append_Fixed_Begin (Target : in out Buffer) is
   begin
      Append_Line (Target, ".nf");
   end Append_Fixed_Begin;

   --  @relation(FUNC-MAN-002)
   procedure Append_Fixed_End (Target : in out Buffer) is
   begin
      Append_Line (Target, ".fi");
   end Append_Fixed_End;

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-018)
   procedure Append_B (Target : in out Buffer; Text : String) is
   begin
      Append_Line (Target, ".B " & Text);
   end Append_B;

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-010)
   --  @relation(FUNC-MAN-019)
   procedure Append_Br (Target : in out Buffer; Text : String; Section : Options.Section_Number) is
   begin
      Append_Line (Target, ".BR " & Text & " (" & Decimal_Image (Section) & ")");
   end Append_Br;

   --  @relation(FUNC-MAN-019)
   --  @relation(REQ-MAN-017)
   procedure Append_Br_Arguments (Target : in out Buffer; Arguments : String) is
   begin
      Append_Line (Target, ".BR " & Arguments);
   end Append_Br_Arguments;

   ---------------------------------------------------------------------------
   --  Text-line / paragraph emitters (escape application point)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-013)
   --  @relation(FUNC-MAN-002)
   procedure Append_Text_Line (Target : in out Buffer; Text : String) is

      --  The render-side hyphen rule as APPLIED AT THE BUFFER: every '-'
      --  becomes '\-' EXCEPT when the preceding character of the input
      --  is already a backslash (a reader-protected or harness-final
      --  "\-" sequence passes through once).  Aclida_Docgen.Roff_Escape
      --  .Escape_Line itself stays the RAW universal pass (pinned by its
      --  unit tests, including the not-idempotent double-escape rule);
      --  the byte-identity of handling final "\-" payloads at the
      --  buffer's text emitter is pinned by the Roff append-order unit
      --  test.  Backslashes are never parsed beyond that single
      --  look-behind (tech spec section 3.4 composition safety).
      function Escape_Line_Once (Input : String) return String;

      function Escape_Line_Once (Input : String) return String is
         Out_Buf : String (1 .. 2 * Input'Length) := [others => ' '];
         Out_Len : Natural := 0;
      begin
         for I in Input'Range loop
            if Input (I) = '-' and then (I = Input'First or else Input (I - 1) /= '\') then
               Out_Buf (Out_Len + 1) := '\';
               Out_Buf (Out_Len + 2) := '-';
               Out_Len := Out_Len + 2;
            else
               Out_Len := Out_Len + 1;
               Out_Buf (Out_Len) := Input (I);
            end if;
         end loop;
         return Out_Buf (1 .. Out_Len);
      end Escape_Line_Once;

   begin
      Append_Line (Target, Roff_Escape.Guard_Line_Start (Escape_Line_Once (Text)));
   end Append_Text_Line;

   --  @relation(FUNC-MAN-007)
   --  @relation(FUNC-MAN-002)
   procedure Append_Paragraphs (Target : in out Buffer; Text : String) is

      package Bound_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Natural);

      --  A line is blank when it is empty or carries only spaces/tabs.
      --  Blank lines split paragraphs (tech spec section 4.4); model text
      --  carries LF as its only structural byte.
      function Is_Blank (Line : String) return Boolean
      is (for all C of Line => C = ' ' or else C = ASCII.HT);

      --  Collects (First_K, Last_K) = the 1-based content bounds of every
      --  physical line of Text (an LF at the first position is an EMPTY
      --  line: content Last < First).
      procedure Collect_Lines (Firsts : in out Bound_Vectors.Vector; Lasts : in out Bound_Vectors.Vector);

      procedure Collect_Lines (Firsts : in out Bound_Vectors.Vector; Lasts : in out Bound_Vectors.Vector) is
         Position : Natural := Text'First;
         Stop     : Natural;
      begin
         while Position <= Text'Last loop
            Stop := Position;
            while Stop <= Text'Last and then Text (Stop) /= ASCII.LF loop
               Stop := Stop + 1;
            end loop;
            Firsts.Append (Position);       --  content is Text(Position .. Stop - 1)
            Lasts.Append (Stop - 1);
            Position := Stop + 1;
         end loop;
      end Collect_Lines;

      Line_Firsts : Bound_Vectors.Vector;
      Line_Lasts  : Bound_Vectors.Vector;
      Parag_First : Natural := 0;
      Parag_Last  : Natural := 0;
      Parag_Open  : Boolean := False;
      Have_Parag  : Boolean := False;

      --  Emits the paragraph spanning lines Parag_First .. Parag_Last: a
      --  verbatim block when every line starts with a space/tab, plain
      --  text otherwise.  One ".PP" separates it from the previous
      --  paragraph of this call (the first paragraph is never headed; a
      --  run of blank lines therefore collapses to one separator).
      procedure Emit_Paragraph is
         Verbatim : Boolean := True;
      begin
         for K in Parag_First .. Parag_Last loop
            declare
               First_K : constant Natural := Line_Firsts.Element (K);
               Last_K  : constant Natural := Line_Lasts.Element (K);
            begin
               if Last_K < First_K or else not (Text (First_K) = ' ' or else Text (First_K) = ASCII.HT) then
                  Verbatim := False;
               end if;
            end;
         end loop;

         if Have_Parag then
            Append_Pp (Target);
         end if;
         Have_Parag := True;

         if Verbatim then
            Append_Indent_Begin (Target, "4");
            Append_Fixed_Begin (Target);
         end if;
         for K in Parag_First .. Parag_Last loop
            declare
               First_K : constant Natural := Line_Firsts.Element (K);
               Last_K  : constant Natural := Line_Lasts.Element (K);
            begin
               if Last_K >= First_K then
                  Append_Text_Line (Target, Text (First_K .. Last_K));
               end if;
            end;
         end loop;
         if Verbatim then
            Append_Fixed_End (Target);
            Append_Indent_End (Target);
         end if;
      end Emit_Paragraph;

   begin
      if Text'Length = 0 then
         return;
      end if;
      Collect_Lines (Line_Firsts, Line_Lasts);
      for K in 1 .. Natural (Line_Firsts.Length) loop
         declare
            First_K : constant Natural := Line_Firsts.Element (K);
            Last_K  : constant Natural := Line_Lasts.Element (K);
            Blank   : constant Boolean := Last_K < First_K or else Is_Blank (Text (First_K .. Last_K));
         begin
            if Blank then
               if Parag_Open then
                  Emit_Paragraph;
                  Parag_Open := False;
               end if;
            else
               if not Parag_Open then
                  Parag_First := K;
                  Parag_Open := True;
               end if;
               Parag_Last := K;
            end if;
         end;
      end loop;
      if Parag_Open then
         Emit_Paragraph;
      end if;
   end Append_Paragraphs;

   ---------------------------------------------------------------------------
   --  Unicode escape emission
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Unicode_Escape (Code_Point : Unicode_Code_Point) return String is
      Reversed : String (1 .. 6) := [others => '0'];
      Result   : String (1 .. 6);
      Tmp      : Natural := Code_Point;
      Len      : Natural := 0;
   begin
      loop
         declare
            Dt : constant Natural := Tmp mod 16;
         begin
            Len := Len + 1;
            Reversed (Len) :=
              (if Dt < 10
               then Character'Val (Character'Pos ('0') + Dt)
               else Character'Val (Character'Pos ('a') + Dt - 10));
         end;
         Tmp := Tmp / 16;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return "\[u" & Result (1 .. Len) & "]";
   end Unicode_Escape;

   ---------------------------------------------------------------------------
   --  Assembly
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-015)
   --  @relation(REQ-MAN-004)
   function Image (Target : Buffer) return String is
      R : Unbounded_String;
   begin
      for L of Target.Lines loop
         R := R & L & ASCII.LF;
      end loop;
      return To_String (R);
   end Image;

end Aclida_Docgen.Roff;
