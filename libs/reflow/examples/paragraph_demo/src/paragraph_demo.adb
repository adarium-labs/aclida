-------------------------------------------------------------------------------
--  Paragraph Demo — Aclida.Reflow
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-REFLOW-005)   Long_Word_Mode enumeration
--    @relation(FUNC-REFLOW-006)   Wrap_Options record
--    @relation(FUNC-REFLOW-010)   Wrap — newline collapse
--    @relation(FUNC-REFLOW-011)   Wrap — Initial_Indent
--    @relation(FUNC-REFLOW-012)   Wrap — Subsequent_Indent
--    @relation(FUNC-REFLOW-013)   Wrap — U+000A line separator, no trailing newline
--    @relation(FUNC-REFLOW-015)   Wrap — Long_Word_Policy dispatch
--    @relation(FUNC-REFLOW-017)   Wrap — empty input guard
--    @relation(FUNC-REFLOW-020)   Fill — multi-paragraph dispatch
--    @relation(FUNC-REFLOW-021)   Fill — blank-line run preservation
--    @relation(FUNC-REFLOW-022)   Fill — indent rules per paragraph
--    @relation(FUNC-REFLOW-025)   Indent — prefix every non-empty line
--    @relation(FUNC-REFLOW-026)   Dedent — strip common leading whitespace
--    @relation(FUNC-REFLOW-028)   Dedent — no-op when prefix is empty
--    @relation(FUNC-REFLOW-030)   Truncate — no-op when text fits
--    @relation(FUNC-REFLOW-031)   Truncate — ANSI style inheritance at cut
--    @relation(FUNC-REFLOW-033)   Truncate — Default_Ellipsis (U+2026)
--    @relation(FUNC-REFLOW-034)   Truncate — empty input guard
--    @relation(FUNC-REFLOW-041)   Wrap — Preserve_Ansi flag
--    @relation(FUNC-REFLOW-042)   Wrap — ESC[0m at line break
--    @relation(FUNC-REFLOW-043)   Wrap — replay active style after indent
--
--  This example exercises every public function of Aclida.Reflow in a series
--  of numbered, self-contained sections.  Each section prints a header, the
--  raw input, and the reflow output.
--
--  Usage:
--    alr build
--    ./bin/paragraph_demo

with Ada.Text_IO;
with String_Types; use String_Types;
with Aclida.Reflow;

procedure Paragraph_Demo is

   package Reflow renames Aclida.Reflow;

   --  Concise helper: convert a String literal to String_Type.
   function S (X : String) return String_Type renames To_String_Type;

   --  Print a section header banner.
   procedure Print_Header (Title : String) is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("----------------------------------------");
      Ada.Text_IO.Put_Line ("-- " & Title & " --");
      Ada.Text_IO.Put_Line ("----------------------------------------");
   end Print_Header;

   --  Text with every line feed shown as a visible "\n" marker before the
   --  actual line break, so blank-line runs can be counted.
   function With_LF_Markers (Text : String) return String is
   begin
      for I in Text'Range loop
         if Text (I) = ASCII.LF then
            return Text (Text'First .. I - 1) & "\n" & ASCII.LF & With_LF_Markers (Text (I + 1 .. Text'Last));
         end if;
      end loop;
      return Text;
   end With_LF_Markers;

begin

   --------------------------------------------------------------------------
   --  Section 1 — Wrap basic
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-013)
   --------------------------------------------------------------------------
   Print_Header ("1. Wrap basic (Width=40)");
   declare
      Input  : constant String_Type := S ("The quick brown fox jumps over the lazy dog and keeps on running.");
      Output : constant String_Type := Reflow.Wrap (Input, (Width => 40, others => <>));
   begin
      Ada.Text_IO.Put_Line ("Input : " & To_Latin_1 (Input));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Output:");
      Ada.Text_IO.Put_Line (To_Latin_1 (Output));
   end;

   --------------------------------------------------------------------------
   --  Section 2 — Wrap with indents (bullet-point continuation)
   --  @relation(FUNC-REFLOW-011)
   --  @relation(FUNC-REFLOW-012)
   --------------------------------------------------------------------------
   Print_Header ("2. Wrap with Initial_Indent=""* "" and Subsequent_Indent=""  """);
   declare
      Input  : constant String_Type :=
        S
          ("Ada is a structured, statically typed, imperative, and object-oriented "
           & "high-level programming language, extended from Pascal and other languages.");
      Opts   : constant Reflow.Wrap_Options :=
        (Width => 50, Initial_Indent => S ("* "), Subsequent_Indent => S ("  "), others => <>);
      Output : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      Ada.Text_IO.Put_Line ("Input : " & To_Latin_1 (Input));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Output:");
      Ada.Text_IO.Put_Line (To_Latin_1 (Output));
   end;

   --------------------------------------------------------------------------
   --  Section 3 — Wrap with Long_Word_Policy => Overflow
   --
   --  Note: Break_Anywhere falls back to Overflow in v1 (tech-spec §15.2)
   --        because umwi exposes no public grapheme-cluster iterator yet.
   --        Both enum values therefore produce the same result in this release.
   --
   --  @relation(FUNC-REFLOW-005)
   --  @relation(FUNC-REFLOW-015)
   --------------------------------------------------------------------------
   Print_Header ("3. Wrap — long word with Long_Word_Policy=Overflow (Width=20)");
   declare
      --  "Pneumonoultramicroscopicsilicovolcanoconiosis" is 45 chars > Width=20.
      Input  : constant String_Type := S ("Word: Pneumonoultramicroscopicsilicovolcanoconiosis is long.");
      Opts   : constant Reflow.Wrap_Options := (Width => 20, Long_Word_Policy => Reflow.Overflow, others => <>);
      Output : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      Ada.Text_IO.Put_Line ("Input : " & To_Latin_1 (Input));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Output (long word overflows its line):");
      Ada.Text_IO.Put_Line (To_Latin_1 (Output));
   end;

   --------------------------------------------------------------------------
   --  Section 4 — Fill multi-paragraph
   --
   --  Three paragraphs.  A double blank line between paragraphs 2 and 3
   --  demonstrates that Fill preserves the blank-line run count.
   --
   --  @relation(FUNC-REFLOW-020)
   --  @relation(FUNC-REFLOW-021)
   --  @relation(FUNC-REFLOW-022)
   --------------------------------------------------------------------------
   Print_Header ("4. Fill — 3 paragraphs, one double blank line (Width=50)");
   declare
      Input  : constant String_Type :=
        S
          ("First paragraph with some text that needs to be wrapped nicely."
           & ASCII.LF
           & ASCII.LF
           & "Second paragraph follows after one blank line "
           & "and also has more words that must be reflowed."
           & ASCII.LF
           & ASCII.LF
           & ASCII.LF
           & "Third paragraph comes after two blank lines "
           & "so the double gap must be preserved in the output.");
      Output : constant String_Type := Reflow.Fill (Input, (Width => 50, others => <>));
   begin
      Ada.Text_IO.Put_Line ("Input (shown with visible LF markers):");
      Ada.Text_IO.Put_Line (With_LF_Markers (To_Latin_1 (Input)));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Output:");
      Ada.Text_IO.Put_Line (To_Latin_1 (Output));
   end;

   --------------------------------------------------------------------------
   --  Section 5 — Indent + Dedent round-trip
   --
   --  Applying Indent then Dedent cancels out for uniformly indented text.
   --
   --  @relation(FUNC-REFLOW-025)
   --  @relation(FUNC-REFLOW-026)
   --  @relation(FUNC-REFLOW-028)
   --------------------------------------------------------------------------
   Print_Header ("5. Indent + Dedent round-trip");
   declare
      Original : constant String_Type := S ("Line one" & ASCII.LF & "Line two" & ASCII.LF & "Line three");
      Indented : constant String_Type := Reflow.Indent (Original, S ("    "));
      Dedented : constant String_Type := Reflow.Dedent (Indented);
   begin
      Ada.Text_IO.Put_Line ("Original:");
      Ada.Text_IO.Put_Line (To_Latin_1 (Original));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("After Indent (prefix=""    ""):");
      Ada.Text_IO.Put_Line (To_Latin_1 (Indented));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("After Dedent (round-trip — should equal Original):");
      Ada.Text_IO.Put_Line (To_Latin_1 (Dedented));
   end;

   --------------------------------------------------------------------------
   --  Section 6 — Truncate
   --
   --  First call uses Default_Ellipsis (U+2026, one column).
   --  Second call uses a custom ASCII ellipsis "...".
   --
   --  @relation(FUNC-REFLOW-030)
   --  @relation(FUNC-REFLOW-033)
   --  @relation(FUNC-REFLOW-034)
   --------------------------------------------------------------------------
   Print_Header ("6. Truncate (Width=20)");
   declare
      Long_Input  : constant String_Type := S ("This sentence is far too wide for a narrow terminal.");
      Short_Input : constant String_Type := S ("Short text");

      Truncated_Default : constant String_Type := Reflow.Truncate (Long_Input, Width => 20);
      Truncated_Custom  : constant String_Type := Reflow.Truncate (Long_Input, Width => 20, Ellipsis => S ("..."));
      --  Short text already fits; Truncate must return it unchanged.
      Truncated_Fits    : constant String_Type := Reflow.Truncate (Short_Input, Width => 20);
   begin
      Ada.Text_IO.Put_Line ("Input : " & To_Latin_1 (Long_Input));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Truncate (Default_Ellipsis U+2026): " & To_UTF_8 (Truncated_Default));
      Ada.Text_IO.Put_Line ("Truncate (custom ""..."")         : " & To_Latin_1 (Truncated_Custom));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Short input (fits, no truncation): " & To_Latin_1 (Truncated_Fits));
   end;

   --------------------------------------------------------------------------
   --  Section 7 — ANSI preservation across a wrap point
   --
   --  We build a String_Type that contains an SGR "red foreground" sequence
   --  (ESC[31m) around a word, with enough surrounding text to force Wrap to
   --  break inside the styled span.  With Preserve_Ansi=True (default) the
   --  active style is reset at the line break and replayed on the next line.
   --
   --  The byte sequence is constructed via Character'Val so no raw ESC literal
   --  appears in the source.
   --
   --  @relation(FUNC-REFLOW-041)
   --  @relation(FUNC-REFLOW-042)
   --  @relation(FUNC-REFLOW-043)
   --------------------------------------------------------------------------
   Print_Header ("7. ANSI preservation (Wrap, Width=30, Preserve_Ansi=True)");
   declare
      ESC : constant Character := Character'Val (16#1B#);

      --  SGR sequences built from byte arrays so no literal ESC in source.
      Red_On : constant String_Type := To_String_Type ([ESC, '[', '3', '1', 'm']);
      Reset  : constant String_Type := To_String_Type ([ESC, '[', '0', 'm']);

      --  Styled sentence: "Hello " + ESC[31m + "red styled word and more" + ESC[0m
      --  Total visible chars well over 30 so at least one break is forced.
      Input : constant String_Type :=
        S ("Hello world this is ") & Red_On & S ("red styled word and more text here") & Reset;

      Opts : constant Reflow.Wrap_Options := (Width => 30, Preserve_Ansi => True, others => <>);

      Output : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      Ada.Text_IO.Put_Line ("Input (raw bytes — pipe to a terminal to see colour):");
      --  Use Ada.Text_IO.Put_Line; a real terminal will render the SGR codes.
      Ada.Text_IO.Put_Line (To_Latin_1 (Input));
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Output (active style reset+replayed at each break):");
      Ada.Text_IO.Put_Line (To_Latin_1 (Output));
   end;

end Paragraph_Demo;
