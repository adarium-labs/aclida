-------------------------------------------------------------------------------
--  aclida_docgen - Markdown: deterministic Markdown output buffer (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Append-only line buffer + heading/table/fence/list emitters and the
--  shared paragraph model (tech spec sections 4.1, 4.4).  Inline escaping
--  belongs to Aclida_Docgen.Markdown_Escape and is applied by the text and
--  paragraph emitters as the last step before buffering.

with Aclida_Docgen.Markdown_Escape;

package body Aclida_Docgen.Markdown
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Buffer primitive
   ---------------------------------------------------------------------------

   procedure Append_Line (Target : in out Buffer; Raw : String) is
   begin
      Target.Lines.Append (To_Unbounded_String (Raw));
   end Append_Line;

   function Is_Empty (Target : Buffer) return Boolean is
     (Target.Lines.Is_Empty);

   ---------------------------------------------------------------------------
   --  Emitters
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-018)
   procedure Append_Banner (Target : in out Buffer) is
   begin
      Append_Line (Target, Banner_Text);
   end Append_Banner;

   --  @relation(FUNC-MKDN-002)
   procedure Append_Heading
     (Target : in out Buffer;
      Level  : Heading_Level;
      Text   : String)
   is
      Hashes : constant String (1 .. Natural (Level)) := [others => '#'];
   begin
      Append_Line (Target, Hashes & " " & Text);
   end Append_Heading;

   procedure Append_Blank (Target : in out Buffer) is
   begin
      Append_Line (Target, "");
   end Append_Blank;

   --  @relation(FUNC-MKDN-006)
   procedure Append_Raw_Line (Target : in out Buffer; Text : String) is
   begin
      Append_Line (Target, Text);
   end Append_Raw_Line;

   --  @relation(FUNC-MKDN-016)
   procedure Append_Text_Line (Target : in out Buffer; Text : String) is
   begin
      Append_Line (Target, Aclida_Docgen.Markdown_Escape.Escape_Text (Text));
   end Append_Text_Line;

   --  @relation(FUNC-MKDN-007)
   --  @relation(FUNC-MKDN-016)
   procedure Append_Paragraphs (Target : in out Buffer; Text : String) is

      package Bound_Vectors is new Ada.Containers.Vectors
        (Index_Type => Positive, Element_Type => Natural);

      --  A line is blank when it is empty or carries only spaces/tabs.
      function Is_Blank (Line : String) return Boolean is
        (for all C of Line => C = ' ' or else C = ASCII.HT);

      --  Collects the 1-based content bounds of every physical line of Text.
      procedure Collect_Lines
        (Firsts : in out Bound_Vectors.Vector;
         Lasts  : in out Bound_Vectors.Vector)
      is
         Position : Natural := Text'First;
         Stop     : Natural;
      begin
         while Position <= Text'Last loop
            Stop := Position;
            while Stop <= Text'Last and then Text (Stop) /= ASCII.LF loop
               Stop := Stop + 1;
            end loop;
            Firsts.Append (Position);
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
      --  fenced code block when every line starts with a space/tab (verbatim,
      --  no inline escaping), plain escaped lines otherwise.
      procedure Emit_Paragraph is
         Verbatim : Boolean := True;
      begin
         for K in Parag_First .. Parag_Last loop
            declare
               First_K : constant Natural := Line_Firsts.Element (K);
               Last_K  : constant Natural := Line_Lasts.Element (K);
            begin
               if Last_K < First_K
                 or else not (Text (First_K) = ' '
                              or else Text (First_K) = ASCII.HT)
               then
                  Verbatim := False;
               end if;
            end;
         end loop;

         if Have_Parag then
            Append_Blank (Target);
         end if;
         Have_Parag := True;

         if Verbatim then
            Append_Fence_Begin (Target);
         end if;
         for K in Parag_First .. Parag_Last loop
            declare
               First_K : constant Natural := Line_Firsts.Element (K);
               Last_K  : constant Natural := Line_Lasts.Element (K);
            begin
               if Last_K >= First_K then
                  if Verbatim then
                     Append_Line (Target, Text (First_K .. Last_K));
                  else
                     Append_Text_Line (Target, Text (First_K .. Last_K));
                  end if;
               end if;
            end;
         end loop;
         if Verbatim then
            Append_Fence_End (Target);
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
            Blank   : constant Boolean :=
              Last_K < First_K
              or else Is_Blank (Text (First_K .. Last_K));
         begin
            if Blank then
               if Parag_Open then
                  Emit_Paragraph;
                  Parag_Open := False;
               end if;
            else
               if not Parag_Open then
                  Parag_First := K;
                  Parag_Open  := True;
               end if;
               Parag_Last := K;
            end if;
         end;
      end loop;
      if Parag_Open then
         Emit_Paragraph;
      end if;
   end Append_Paragraphs;

   --  @relation(FUNC-MKDN-002)
   procedure Append_Table_Header
     (Target : in out Buffer;
      Left   : String;
      Right  : String)
   is
   begin
      Append_Line (Target, "| " & Left & " | " & Right & " |");
      Append_Line (Target, "| --- | --- |");
   end Append_Table_Header;

   --  @relation(FUNC-MKDN-002)
   procedure Append_Table_Row
     (Target : in out Buffer;
      Left   : String;
      Right  : String)
   is
   begin
      Append_Line (Target, "| " & Left & " | " & Right & " |");
   end Append_Table_Row;

   --  @relation(FUNC-MKDN-002)
   procedure Append_Fence_Begin
     (Target : in out Buffer; Info : String := "")
   is
   begin
      Append_Line (Target, "```" & Info);
   end Append_Fence_Begin;

   --  @relation(FUNC-MKDN-002)
   procedure Append_Fence_End (Target : in out Buffer) is
   begin
      Append_Line (Target, "```");
   end Append_Fence_End;

   --  @relation(FUNC-MKDN-002)
   procedure Append_List_Item (Target : in out Buffer; Text : String) is
   begin
      Append_Line (Target, "- " & Text);
   end Append_List_Item;

   ---------------------------------------------------------------------------
   --  Assembly
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-018)
   function Image (Target : Buffer) return String is
      R : Unbounded_String;
   begin
      for L of Target.Lines loop
         R := R & L & ASCII.LF;
      end loop;
      return To_String (R);
   end Image;

end Aclida_Docgen.Markdown;
