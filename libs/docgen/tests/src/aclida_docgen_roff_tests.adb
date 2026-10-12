-------------------------------------------------------------------------------
--  Aclida_Docgen_Roff_Tests - Unit Tests for Aclida_Docgen.Roff
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Roff;

package body Aclida_Docgen_Roff_Tests is

   use AUnit.Test_Cases.Registration;

   NL : constant Character := ASCII.LF;

   ---------------------------------------------------------------------------
   --  Test case group: Control-line emitters
   ---------------------------------------------------------------------------

   type Control_Emitters_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Control_Emitters_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Control_Emitters_Test_Case);

   --  @relation(FUNC-MAN-002)
   procedure Test_Banner_Exact_Payload (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-027)
   --  FUNC-MAN-027 keeps mdoc(7) reserved as an opt-in follow-up; this test
   --  pins the default emission as man(7) five-field .TH (the architecture
   --  must not foreclose the second format, and does not emit it today).
   procedure Test_Th_Five_Field_Line (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-008)
   procedure Test_Simple_Control_Lines (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-010)
   procedure Test_Br_Carries_Run_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Bullet_And_Break_Lines (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Control_Emitters_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Control-line emitters");
   end Name;

   overriding
   procedure Register_Tests (T : in out Control_Emitters_Test_Case) is
   begin
      Register_Routine (T, Test_Banner_Exact_Payload'Access, "The dot-quote banner payload is pinned ASCII");
      Register_Routine (T, Test_Th_Five_Field_Line'Access, ".TH emits the five-field quoted form");
      Register_Routine (T, Test_Simple_Control_Lines'Access, ".SH/.SS/.TP/.PP/.RS/.RE/.nf/.fi/.B emit pinned shapes");
      Register_Routine (T, Test_Br_Carries_Run_Section'Access, ".BR carries the same-run configured section number");
      Register_Routine (T, Test_Bullet_And_Break_Lines'Access, ".IP bullet head and .br are fixed ASCII lines");
   end Register_Tests;

   procedure Test_Banner_Exact_Payload (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Banner (B);
      Assert
        (Aclida_Docgen.Roff.Image (B) = Aclida_Docgen.Roff.Banner_Text & NL,
         "the first line of every page is the fixed banner");
      pragma
        Compile_Time_Error
          (not (Aclida_Docgen.Roff.Banner_Text (Aclida_Docgen.Roff.Banner_Text'First) = '.'),
           "banner is a roff comment line (dot-quote prefix discipline)");
   end Test_Banner_Exact_Payload;

   procedure Test_Th_Five_Field_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Th (B, "MYAPP", "1", "2026-09-24", "app 0.1.0", "app");
      Assert
        (Aclida_Docgen.Roff.Image (B) = (".TH MYAPP 1 ""2026-09-24"" ""app 0.1.0"" ""app""" & NL),
         ".TH <title> <section> ""<date>"" ""<source>"" ""<manual>"" (FUNC-MAN-012)");
   end Test_Th_Five_Field_Line;

   procedure Test_Simple_Control_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Sh (B, "NAME");
      Aclida_Docgen.Roff.Append_Ss (B, "Output options");
      Aclida_Docgen.Roff.Append_Tp (B);
      Aclida_Docgen.Roff.Append_Pp (B);
      Aclida_Docgen.Roff.Append_Indent_Begin (B);
      Aclida_Docgen.Roff.Append_Indent_Begin (B, "8");
      Aclida_Docgen.Roff.Append_Indent_End (B);
      Aclida_Docgen.Roff.Append_Fixed_Begin (B);
      Aclida_Docgen.Roff.Append_Fixed_End (B);
      Aclida_Docgen.Roff.Append_B (B, "0");
      Assert
        (Aclida_Docgen.Roff.Image (B)
         = (".SH NAME"
            & NL
            & ".SS ""Output options"""
            & NL
            & ".TP"
            & NL
            & ".PP"
            & NL
            & ".RS 4"
            & NL
            & ".RS 8"
            & NL
            & ".RE"
            & NL
            & ".nf"
            & NL
            & ".fi"
            & NL
            & ".B 0"
            & NL),
         "each control macro emits one exact fixed-ASCII line");
   end Test_Simple_Control_Lines;

   procedure Test_Br_Carries_Run_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Br (B, "myapp-install", 1);
      Aclida_Docgen.Roff.Append_Br (B, "aclida-doc", 5);
      Assert
        (Aclida_Docgen.Roff.Image (B) = (".BR myapp-install (1)" & NL & ".BR aclida-doc (5)" & NL),
         "raw .BR form ""text (section)""; the section comes from the run");
   end Test_Br_Carries_Run_Section;

   --  @relation(FUNC-MAN-002) @relation(REQ-MAN-012)
   procedure Test_Bullet_And_Break_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.2 llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Ip_Bullet (B);
      Aclida_Docgen.Roff.Append_Break (B);
      Assert
        (Aclida_Docgen.Roff.Image (B) = (".IP \(bu 2" & NL & ".br" & NL),
         "the bullet head and the line break are fixed ASCII lines");
   end Test_Bullet_And_Break_Lines;

   ---------------------------------------------------------------------------
   --  Test case group: Text-line emitters (escape application point)
   ---------------------------------------------------------------------------

   type Text_Line_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Text_Line_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Text_Line_Test_Case);

   --  @relation(FUNC-MAN-013)
   procedure Test_Text_Line_Gets_Both_Passes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Text_Line_Pass_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Text_Line_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Text-line emitters (render-side pass, section 3.4)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Text_Line_Test_Case) is
   begin
      Register_Routine
        (T, Test_Text_Line_Gets_Both_Passes'Access, "Body text lines get hyphen escaping and the line-start guard");
      Register_Routine (T, Test_Text_Line_Pass_Order'Access, "Guard runs AFTER hyphen escaping on the assembled line");
   end Register_Tests;

   procedure Test_Text_Line_Gets_Both_Passes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Text_Line (B, "the-- road");
      Assert (Aclida_Docgen.Roff.Image (B) = ("the\-\- road" & NL), "every hyphen escaped on a body text line");
      Aclida_Docgen.Roff.Append_Text_Line (B, ".leading dot");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("the\-\- road" & NL & "\&.leading dot" & NL),
         "a body line starting with '.' is guarded (\&)");
      Aclida_Docgen.Roff.Append_Text_Line (B, "'quoted start");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("the\-\- road" & NL & "\&.leading dot" & NL & "\&'quoted start" & NL),
         "a body line starting with ''' is guarded (\&)");
   end Test_Text_Line_Gets_Both_Passes;

   procedure Test_Text_Line_Pass_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-027 migrated to llr_22_man_pages_backlog.3
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Text_Line (B, "-a -b");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("\-a \-b" & NL),
         "hyphens escaped first; a line starting '-' is then not '.'-guarded");
      Aclida_Docgen.Roff.Append_Text_Line (B, ".-hyphen after dot");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("\-a \-b" & NL & "\&.\-hyphen after dot" & NL),
         "escape-then-guard order produces \&. before the escaped hyphen");
   end Test_Text_Line_Pass_Order;

   ---------------------------------------------------------------------------
   --  Test case group: Paragraph assembly (section 4.4)
   ---------------------------------------------------------------------------

   type Paragraphs_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Paragraphs_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Paragraphs_Test_Case);

   --  @relation(FUNC-MAN-007)
   procedure Test_Paragraphs_Plain_Separated_With_Pp (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-007)
   --  @relation(FUNC-MAN-017)
   --  @relation(FUNC-MAN-022)
   --  FUNC-MAN-022's MAY-hook substrate: caller-supplied structured
   --  content reaches the page verbatim through the Raw/Append-Line path
   --  (raw injections pass through un-escaped by design; opt-in escaping
   --  is the caller's move), while text-path emitters escape.  Pinned here
   --  with the indented-block verbatim contract.
   procedure Test_Paragraphs_Indented_Block_Is_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-007)
   procedure Test_Paragraphs_Blank_Run_Collapses (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-007)
   --  @relation(FUNC-MAN-013)
   procedure Test_Paragraph_Lines_Are_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-007)
   procedure Test_Paragraphs_Empty_Text_Appends_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Paragraphs_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Paragraph assembly (section 4.4 toBlocks semantics)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Paragraphs_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Paragraphs_Plain_Separated_With_Pp'Access,
         "Plain paragraphs separate with .PP; first block is unheaded");
      Register_Routine
        (T,
         Test_Paragraphs_Indented_Block_Is_Verbatim'Access,
         "All-indented paragraphs become .RS 4/.nf/.../.fi/.RE blocks");
      Register_Routine
        (T, Test_Paragraphs_Blank_Run_Collapses'Access, "3+ consecutive blank lines collapse to one separator");
      Register_Routine
        (T, Test_Paragraph_Lines_Are_Escaped'Access, "Every plain/verbatim line gets the render-side escapes");
      Register_Routine
        (T, Test_Paragraphs_Empty_Text_Appends_Nothing'Access, "Empty text appends nothing (buffer stays empty)");
   end Register_Tests;

   procedure Test_Paragraphs_Plain_Separated_With_Pp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Paragraphs (B, "Ask not." & NL & NL & "Two.");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("Ask not." & NL & ".PP" & NL & "Two." & NL),
         "blank-line split: .PP between paragraphs, never before the first");
      Aclida_Docgen.Roff.Append_Paragraphs (B, "Single.");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("Ask not." & NL & ".PP" & NL & "Two." & NL & "Single." & NL),
         "a following single-paragraph call appends its lines plainly (no leading .PP)");
   end Test_Paragraphs_Plain_Separated_With_Pp;

   procedure Test_Paragraphs_Indented_Block_Is_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B  : Aclida_Docgen.Roff.Buffer;
      B2 : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Paragraphs (B, "  myapp deploy --all" & NL & "  col" & ASCII.HT & "next");
      Assert
        (Aclida_Docgen.Roff.Image (B)
         = (".RS 4"
            & NL
            & ".nf"
            & NL
            & "  myapp deploy \-\-all"
            & NL
            & "  col"
            & ASCII.HT
            & "next"
            & NL
            & ".fi"
            & NL
            & ".RE"
            & NL),
         "all-indented paragraph: fixed-width block; lines escaped; embedded HT preserved");
      Aclida_Docgen.Roff.Append_Paragraphs (B2, "Intro." & NL & NL & "  verbatim");
      Assert
        (Aclida_Docgen.Roff.Image (B2)
         = ("Intro." & NL & ".PP" & NL & ".RS 4" & NL & ".nf" & NL & "  verbatim" & NL & ".fi" & NL & ".RE" & NL),
         "a verbatim block after a plain paragraph still gets its .PP separator");
   end Test_Paragraphs_Indented_Block_Is_Verbatim;

   procedure Test_Paragraphs_Blank_Run_Collapses (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Paragraphs (B, "A" & NL & NL & NL & NL & "B");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("A" & NL & ".PP" & NL & "B" & NL),
         "three or more consecutive blank lines collapse to one separator");
   end Test_Paragraphs_Blank_Run_Collapses;

   procedure Test_Paragraph_Lines_Are_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Paragraphs (B, "flag --all starts" & NL & ".evil");
      Assert
        (Aclida_Docgen.Roff.Image (B) = ("flag \-\-all starts" & NL & "\&.evil" & NL),
         "paragraph lines pass Escape_Line then Guard_Line_Start");
   end Test_Paragraph_Lines_Are_Escaped;

   procedure Test_Paragraphs_Empty_Text_Appends_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Paragraphs (B, "");
      Assert (Aclida_Docgen.Roff.Is_Empty (B), "empty text leaves the buffer empty");
      Assert (Aclida_Docgen.Roff.Image (B) = "", "the empty buffer images to the empty string");
   end Test_Paragraphs_Empty_Text_Appends_Nothing;

   ---------------------------------------------------------------------------
   --  Test case group: Buffer contract + Unicode escapes
   ---------------------------------------------------------------------------

   type Buffer_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Buffer_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Buffer_Test_Case);

   --  @relation(FUNC-MAN-015)
   procedure Test_Buffer_Append_Order_Stable (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-004)
   procedure Test_Image_Ends_With_Single_LF (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Unicode_Escape_Shape (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   procedure Test_Is_Valid_Scalar (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Buffer_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Buffer determinism + Unicode escape emission");
   end Name;

   overriding
   procedure Register_Tests (T : in out Buffer_Test_Case) is
   begin
      Register_Routine
        (T, Test_Buffer_Append_Order_Stable'Access, "Append order is the output order (determinism, FUNC-MAN-015)");
      Register_Routine
        (T, Test_Image_Ends_With_Single_LF'Access, "Image ends with exactly one trailing LF (empty -> """")");
      Register_Routine
        (T, Test_Unicode_Escape_Shape'Access, "Unicode_Escape: \[u + lowercase hex, no leading zeros + ]");
      Register_Routine (T, Test_Is_Valid_Scalar'Access, "Is_Valid_Scalar rejects the surrogate range");
   end Register_Tests;

   procedure Test_Buffer_Append_Order_Stable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Aclida_Docgen.Roff.Append_Sh (B, "NAME");
      Aclida_Docgen.Roff.Append_Text_Line (B, "app \- does");
      Aclida_Docgen.Roff.Append_Sh (B, "SYNOPSIS");
      Assert
        (Aclida_Docgen.Roff.Image (B) = (".SH NAME" & NL & "app \- does" & NL & ".SH SYNOPSIS" & NL),
         "iteration order is exact append order — no sorting, no wall clock");
   end Test_Buffer_Append_Order_Stable;

   procedure Test_Image_Ends_With_Single_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      B : Aclida_Docgen.Roff.Buffer;
   begin
      Assert (Aclida_Docgen.Roff.Image (B) = "", "empty buffer -> empty image");
      Aclida_Docgen.Roff.Append_Tp (B);
      declare
         Img : constant String := Aclida_Docgen.Roff.Image (B);
      begin
         Assert (Img'Length >= 1 and then Img (Img'Last) = ASCII.LF, "content image ends with LF");
         Assert (Img'Length = 1 or else Img (Img'Last - 1) /= ASCII.LF, "exactly ONE trailing LF (no doubled newline)");
         Assert (Aclida_Docgen.Roff.Image (B) = Img, "Image is a pure function of the buffer (repeat runs byte-equal)");
      end;
   end Test_Image_Ends_With_Single_LF;

   procedure Test_Unicode_Escape_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      use Aclida_Docgen.Roff;
   begin
      Assert (Unicode_Escape (16#00E9#) = "\[ue9]", "short code point: no leading zeros");
      Assert (Unicode_Escape (16#1F600#) = "\[u1f600]", "astral point: six lowercase digits");
      Assert (Unicode_Escape (16#20#) = "\[u20]", "printable-space shape is still the escape form");
      Assert (Unicode_Escape (16#10000#) = "\[u10000]", "the astral range start needs five digits");
   end Test_Unicode_Escape_Shape;

   procedure Test_Is_Valid_Scalar (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: BACKLOG, verifies FUNC-MAN-022 migrated to llr_22_man_pages_backlog.1
      pragma Unreferenced (T);
      use Aclida_Docgen.Roff;
   begin
      Assert (Is_Valid_Scalar (16#D7FF#), "the code point before the surrogate block is a scalar");
      Assert (not Is_Valid_Scalar (16#D800#), "surrogate-range low edge rejected");
      Assert (not Is_Valid_Scalar (16#DFFF#), "surrogate-range high edge rejected");
      Assert (Is_Valid_Scalar (16#E000#), "the code point after the surrogate block is a scalar");
   end Test_Is_Valid_Scalar;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Control_Emitters_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Text_Line_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Paragraphs_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Buffer_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Roff_Tests;
