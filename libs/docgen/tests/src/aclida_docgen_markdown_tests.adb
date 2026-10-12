-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Tests - Unit Tests for Aclida_Docgen.Markdown
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Markdown;

package body Aclida_Docgen_Markdown_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida_Docgen.Markdown;

   NL : constant Character := ASCII.LF;

   ---------------------------------------------------------------------------
   --  Test case group: Buffer + banner + headings
   ---------------------------------------------------------------------------

   type Buffer_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Buffer_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Buffer_Test_Case);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Buffer_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Banner_Exact_Payload (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-002)
   procedure Test_Heading_Levels (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Buffer_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Buffer, banner and ATX headings");
   end Name;

   overriding
   procedure Register_Tests (T : in out Buffer_Test_Case) is
   begin
      Register_Routine (T, Test_Buffer_Starts_Empty'Access, "A default buffer is empty and images to the empty string");
      Register_Routine
        (T, Test_Banner_Exact_Payload'Access, "The banner is the fixed ASCII HTML comment (no timestamp)");
      Register_Routine (T, Test_Heading_Levels'Access, "Heading levels emit the matching ATX prefix");
   end Register_Tests;

   procedure Test_Buffer_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Assert (Is_Empty (B), "a default-initialised buffer is empty");
      Assert (Image (B) = "", "the empty buffer images to the empty string");
   end Test_Buffer_Starts_Empty;

   procedure Test_Banner_Exact_Payload (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Banner (B);
      Assert (Image (B) = Banner_Text & NL, "the banner is the fixed HTML-comment line with no timestamp");
      Assert (not Is_Empty (B), "appending the banner makes the buffer non-empty");
   end Test_Banner_Exact_Payload;

   procedure Test_Heading_Levels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      declare
         B : Buffer;
      begin
         Append_Heading (B, 1, "`myapp`");
         Assert (Image (B) = "# `myapp`" & NL, "H1 is one hash");
      end;
      declare
         B : Buffer;
      begin
         Append_Heading (B, 2, "Usage");
         Assert (Image (B) = "## Usage" & NL, "H2 is two hashes (every section)");
      end;
      declare
         B : Buffer;
      begin
         Append_Heading (B, 3, "Reserved");
         Assert (Image (B) = "### Reserved" & NL, "H3 is the reserved seam");
      end;
      declare
         B : Buffer;
      begin
         Append_Heading (B, 6, "Deep");
         Assert (Image (B) = "###### Deep" & NL, "H6 is six hashes");
      end;
   end Test_Heading_Levels;

   ---------------------------------------------------------------------------
   --  Test case group: Blank / text line / paragraph model
   ---------------------------------------------------------------------------

   type Paragraph_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Paragraph_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Paragraph_Test_Case);

   --  @relation(FUNC-MKDN-002)
   procedure Test_Blank_And_Text_Lines (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-007)
   procedure Test_Paragraphs_Plain_Split (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-007)
   procedure Test_Paragraphs_Indented_Fenced_Block (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Paragraphs_Blank_Run_Collapses (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Paragraph_Lines_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Paragraphs_Empty_Text_Appends_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Paragraph_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Paragraph model (section 4.4)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Paragraph_Test_Case) is
   begin
      Register_Routine (T, Test_Blank_And_Text_Lines'Access, "Blank lines and escaped text lines append one line each");
      Register_Routine
        (T, Test_Paragraphs_Plain_Split'Access, "Blank-line split: a blank line separates plain paragraphs");
      Register_Routine
        (T,
         Test_Paragraphs_Indented_Fenced_Block'Access,
         "All-indented paragraphs become fenced code blocks (verbatim)");
      Register_Routine
        (T, Test_Paragraphs_Blank_Run_Collapses'Access, "Three or more consecutive blank output lines collapse to one");
      Register_Routine (T, Test_Paragraph_Lines_Escaped'Access, "Plain paragraph lines pass through Escape_Text");
      Register_Routine (T, Test_Paragraphs_Empty_Text_Appends_Nothing'Access, "Empty text appends nothing");
   end Register_Tests;

   procedure Test_Blank_And_Text_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Heading (B, 2, "Usage");
      Append_Blank (B);
      Append_Text_Line (B, "a|b");
      Assert
        (Image (B) = "## Usage" & NL & NL & "a\|b" & NL,
         "Append_Blank emits an empty line; Append_Text_Line escapes its text");
   end Test_Blank_And_Text_Lines;

   procedure Test_Paragraphs_Plain_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Paragraphs (B, "Ask not." & NL & NL & "Two.");
      Assert (Image (B) = "Ask not." & NL & NL & "Two." & NL, "a blank line separates the two plain paragraphs");
   end Test_Paragraphs_Plain_Split;

   procedure Test_Paragraphs_Indented_Fenced_Block (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Paragraphs (B, "  myapp deploy --all");
      Assert
        (Image (B) = "```" & NL & "  myapp deploy --all" & NL & "```" & NL,
         "an all-indented paragraph becomes a bare fenced code block (no escaping)");
   end Test_Paragraphs_Indented_Fenced_Block;

   procedure Test_Paragraphs_Blank_Run_Collapses (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Paragraphs (B, "A" & NL & NL & NL & NL & "B");
      Assert (Image (B) = "A" & NL & NL & "B" & NL, "three or more consecutive blank output lines collapse to one");
   end Test_Paragraphs_Blank_Run_Collapses;

   procedure Test_Paragraph_Lines_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Paragraphs (B, "flag --all starts" & NL & "# evil");
      Assert
        (Image (B) = "flag --all starts" & NL & "\# evil" & NL,
         "plain paragraph lines are escaped line-by-line (block guard included)");
   end Test_Paragraph_Lines_Escaped;

   procedure Test_Paragraphs_Empty_Text_Appends_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Paragraphs (B, "");
      Assert (Is_Empty (B), "empty text leaves the buffer empty");
      Assert (Image (B) = "", "the empty buffer images to the empty string");
   end Test_Paragraphs_Empty_Text_Appends_Nothing;

   ---------------------------------------------------------------------------
   --  Test case group: Tables, fences, lists, Image
   ---------------------------------------------------------------------------

   type Emitters_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Emitters_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Emitters_Test_Case);

   --  @relation(FUNC-MKDN-002)
   procedure Test_Table_Header_And_Row (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-002)
   procedure Test_Fence_Begin_End (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-002)
   procedure Test_List_Item (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Image_Ends_With_Single_LF (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Emitters_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Table / fence / list emitters and Image contract");
   end Name;

   overriding
   procedure Register_Tests (T : in out Emitters_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Table_Header_And_Row'Access,
         "GFM table header emits the row + delimiter; rows emit the two-cell form");
      Register_Routine (T, Test_Fence_Begin_End'Access, "Fence begin emits ``` or ```info; fence end emits ```");
      Register_Routine (T, Test_List_Item'Access, "Bullet-list items emit the '- ' prefix");
      Register_Routine
        (T, Test_Image_Ends_With_Single_LF'Access, "Image joins with LF and ends with exactly one trailing LF");
   end Register_Tests;

   procedure Test_Table_Header_And_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_Table_Header (B, "Option", "Description");
      Assert
        (Image (B) = "| Option | Description |" & NL & "| --- | --- |" & NL,
         "the table header is the two-cell row plus the --- delimiter");
      Append_Table_Row (B, "`-v`", "Verbose");
      Assert
        (Image (B) = "| Option | Description |" & NL & "| --- | --- |" & NL & "| `-v` | Verbose |" & NL,
         "a table row is the two-cell pipe form (cells are final inline Markdown)");
   end Test_Table_Header_And_Row;

   procedure Test_Fence_Begin_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      declare
         B : Buffer;
      begin
         Append_Fence_Begin (B);
         Assert (Image (B) = "```" & NL, "the default fence is bare");
      end;
      declare
         B : Buffer;
      begin
         Append_Fence_Begin (B, "shell");
         Assert (Image (B) = "```shell" & NL, "an info string tags the fence");
      end;
      declare
         B : Buffer;
      begin
         Append_Fence_End (B);
         Assert (Image (B) = "```" & NL, "the closing fence is bare");
      end;
   end Test_Fence_Begin_End;

   procedure Test_List_Item (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Append_List_Item (B, "[`myapp`](myapp.md)");
      Assert (Image (B) = "- [`myapp`](myapp.md)" & NL, "a list item is '- ' plus final inline Markdown");
   end Test_List_Item;

   procedure Test_Image_Ends_With_Single_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      B : Buffer;
   begin
      Assert (Image (B) = "", "empty buffer -> empty image");
      Append_Heading (B, 2, "Usage");
      declare
         Img : constant String := Image (B);
      begin
         Assert (Img'Length >= 1 and then Img (Img'Last) = ASCII.LF, "content image ends with LF");
         Assert (Img'Length = 1 or else Img (Img'Last - 1) /= ASCII.LF, "exactly one trailing LF (no doubled newline)");
         Assert (Image (B) = Img, "Image is a pure function of the buffer (byte-stable)");
      end;
   end Test_Image_Ends_With_Single_LF;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Buffer_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Paragraph_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Emitters_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Markdown_Tests;
