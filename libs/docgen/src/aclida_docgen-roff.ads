-------------------------------------------------------------------------------
--  aclida_docgen - Roff: man(7) macro writer layer and output buffer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Roff
--
--  Purpose:
--    The man(7) macro emission layer of aclida-doc: a deterministic output
--    Buffer (line vector) with control-line and text-line emitters, the
--    paragraph-assembly model of the workbench's toBlocks semantics (tech
--    spec §4.4), and the macro helpers (.TH/.SH/.SS/.TP/.IP/.BR/.B/.PP/
--    .RS/.RE/.nf/.fi) the Renderer composes pages from (tech spec §4.1).
--    The package boundary is the FUNC-MAN-027 seam: a future mdoc(7)
--    renderer is a sibling of this layer, not a modification of it.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff_Escape,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Buffer: append-only accumulator of output lines; deterministic
--      iteration order is append order (FUNC-MAN-015 — no wall-clock,
--      locale, process-identity, or unordered-container content anywhere;
--      tech spec §4.2).
--    * Fixed-ASCII control-line emitters (macro syntax can never be
--      corrupted by body-text escapes — §3.4 scope note).
--    * Text-line emitters that apply the render-side escapes as the LAST
--      step before buffering: Roff_Escape.Protect_Output_Line (UTF-8 ->
--      "\\"/"\[uXXXX]" plus the universal '\-') then Roff_Escape
--      .Guard_Line_Start ('\&' for '.'/' line starts) per §3.4.  Model text
--      is format-neutral decoded UTF-8 (§3.2); the man format's re-encode is
--      Protect_Output_Line.
--    * Paragraph assembly from model text (§4.4): split on blank lines
--      ("LF [space/tab] LF"), all-indented paragraphs become verbatim
--      blocks (.RS 4 / .nf / escaped lines / .fi / .RE, embedded HT
--      preserved), plain paragraphs separate with .PP; 3+ consecutive
--      blank output lines collapse to one.
--    * Unicode_Escape: the legacy \[uXXXX] emission helper (lowercase hex,
--      no leading zeros).  The production man path now emits escapes via
--      Roff_Escape.Protect_Output_Line using Aclida_Docgen.Unicode
--      .Roff_Image (the 4-digit zero-padded BMP / minimal astral form the
--      man goldens pin); Unicode_Escape remains a renderer-discretion
--      helper and unit-test seam.
--
--  Requirements Coverage:
--    * FUNC-MAN-002 — man(7)-conformant ROFF, groff/man consumable
--      (macro layer + parse-shaped buffer).
--    * FUNC-MAN-012 — .TH five-field emission.
--    * FUNC-MAN-013 — render-side escape application on text lines.
--    * FUNC-MAN-009 — .BR cross-references carry the same-run configured
--      section number.
--    * FUNC-MAN-010 / FUNC-MAN-019 — .BR-based cross-reference emission.
--    * FUNC-MAN-015 — deterministic, byte-stable buffer content.
--    * FUNC-MAN-014 / REQ-MAN-004 — pure-ASCII \[uXXXX] escape emission.
--
--  External Effects: None (buffer building is pure; file I/O belongs only
--    to Aclida_Docgen.Writer).
--  Thread Safety: Buffer is a value type; concurrent instances are fine.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida_Docgen.Options;

package Aclida_Docgen.Roff
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Fixed banner (tech spec §4.5)
   ---------------------------------------------------------------------------

   --  The first line of every page: fixed ASCII payload.
   Banner_Text : constant String := ".\"" Generated from the Command IR JSON dump by aclida-doc; do not edit.";

   ---------------------------------------------------------------------------
   --  Buffer
   ---------------------------------------------------------------------------

   --  Append-only output accumulator; default initialisation yields an
   --  EMPTY buffer ready for appends.  Image ends with exactly one LF
   --  (the "every page ends with exactly one LF" rule, §4.4) once any
   --  content has been emitted.
   type Buffer is private;

   --  True when nothing has been appended yet.
   function Is_Empty (Target : Buffer) return Boolean;

   ---------------------------------------------------------------------------
   --  Control-line emitters (fixed ASCII payloads; §3.4 scope note)
   ---------------------------------------------------------------------------

   --  Appends the fixed ".\" Generated ... do not edit." banner line.
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Banner (Target : in out Buffer);

   --  Appends ".TH <title> <section> "<date>" "<source>" "<manual>"" — the
   --  five-field .TH form (FUNC-MAN-012); each field is passed as
   --  already-final text (the Renderer derives defaults per §4.5).
   --
   --  @relation(FUNC-MAN-012)
   procedure Append_Th
     (Target        : in out Buffer;
      Title         : String;
      Section_Image : String;
      Date_Image    : String;
      Source_Image  : String;
      Manual_Image  : String);

   --  Appends ".SH <heading>" (uppercase section heading image, e.g.
   --  "NAME"; the heading vocabulary lives in Renderer for the
   --  FUNC-MAN-024 localisation seam).
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Sh (Target : in out Buffer; Heading : String);

   --  Appends ".SS "<heading>"" — the quote-wrapped category subgroup
   --  head (OPTIONS grouping, §4.3; the uncategorised default group gets
   --  no .SS).
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Ss (Target : in out Buffer; Heading : String);

   --  Appends an empty ".TP" (tagged-paragraph lead used by the OPTIONS /
   --  ENVIRONMENT / EXIT STATUS / SUBCOMMANDS entries, §4.3).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-008)
   procedure Append_Tp (Target : in out Buffer);

   --  Appends an empty ".PP" paragraph separator.
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Pp (Target : in out Buffer);

   --  Appends ".IP \(bu 2" — a bullet item head (the CONSTRAINTS entries,
   --  REQ-MAN-012); the item text follows as ordinary text lines.
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(REQ-MAN-012)
   procedure Append_Ip_Bullet (Target : in out Buffer);

   --  Appends ".br" — a line break inside the current paragraph (the
   --  "Reported as" line of a constraint).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(REQ-MAN-012)
   procedure Append_Break (Target : in out Buffer);

   --  Appends ".RS <indent image>" (default "4") — the fixed-width block
   --  opener paired with Append_Indent_End (.RE); also the .nf-wrapper
   --  pair used by verbatim blocks and the EXAMPLES section (§4.3/§4.4).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-017)
   procedure Append_Indent_Begin (Target : in out Buffer; Indent_Image : String := "4");

   --  Appends ".RE".
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Indent_End (Target : in out Buffer);

   --  Appends ".nf" (no-fill mode for fixed-width/verbatim blocks).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-017)
   procedure Append_Fixed_Begin (Target : in out Buffer);

   --  Appends ".fi".
   --
   --  @relation(FUNC-MAN-002)
   procedure Append_Fixed_End (Target : in out Buffer);

   --  Appends ".B <text>" (bold code, e.g. the EXIT STATUS code line).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-018)
   procedure Append_B (Target : in out Buffer; Text : String);

   --  Appends ".BR <text> (<section>)" — the cross-reference macro with
   --  the same-run configured section number (FUNC-MAN-009's same-run
   --  rule; used by SUBCOMMANDS and SEE ALSO, §4.3).
   --
   --  @relation(FUNC-MAN-002)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-010)
   --  @relation(FUNC-MAN-019)
   procedure Append_Br (Target : in out Buffer; Text : String; Section : Options.Section_Number);

   --  Appends ".BR <arguments>" — the alternating bold/roman macro with
   --  final, already protected arguments (the SEE ALSO list, whose entries
   --  carry their own sections, REQ-MAN-017).
   --
   --  @relation(FUNC-MAN-019)
   --  @relation(REQ-MAN-017)
   procedure Append_Br_Arguments (Target : in out Buffer; Arguments : String);

   ---------------------------------------------------------------------------
   --  Text-line / paragraph emitters (escape application point, §3.4)
   ---------------------------------------------------------------------------

   --  Appends one BODY text line as the render-side pass's final output:
   --  Roff_Escape.Protect_Output_Line translates the decoded-UTF-8 model
   --  line ('\' -> '\\', '-' -> '\-', non-ASCII/control scalars ->
   --  '\[uXXXX]') and applies the '.'/''' line-start guard as the last step
   --  before buffering (§3.4).  The result is pure ASCII.
   --
   --  @relation(FUNC-MAN-013)
   --  @relation(FUNC-MAN-002)
   procedure Append_Text_Line (Target : in out Buffer; Text : String);

   --  Assembles model text into paragraphs per §4.4 and appends the result:
   --  split on blank lines ("LF [space/tab] LF"); a paragraph whose lines
   --  ALL start with space/tab becomes a verbatim block (.RS 4 / .nf /
   --  escaped lines / .fi / .RE, embedded HT preserved); plain paragraphs
   --  are appended line-by-line with .PP separators between them; three or
   --  more consecutive blank output lines collapse to one.
   --
   --  @relation(FUNC-MAN-007)
   --  @relation(FUNC-MAN-002)
   procedure Append_Paragraphs (Target : in out Buffer; Text : String);

   ---------------------------------------------------------------------------
   --  Unicode escape emission (REQ-MAN-004 mechanism helper, §3.3)
   ---------------------------------------------------------------------------

   --  Code point domain of the escape helper (surrogates rejected by
   --  Is_Valid_Scalar; six hex digits cover the whole astral range).
   subtype Unicode_Code_Point is Natural range 0 .. 16#10_FFFF#;

   --  True when Code_Point is a Unicode scalar value (not a UTF-16
   --  surrogate).
   function Is_Valid_Scalar (Code_Point : Unicode_Code_Point) return Boolean
   is (Code_Point < 16#D800# or else Code_Point > 16#DFFF#);

   --  Renders Code_Point as a legacy groff Unicode character escape: "\[u"
   --  followed by the value's lowercase hex digits with NO leading zeros
   --  and a closing "]" (e.g. 16#00E9 -> digits "e9").  The production man
   --  path now emits escapes through Roff_Escape.Protect_Output_Line using
   --  Aclida_Docgen.Unicode.Roff_Image (the 4-digit zero-padded BMP /
   --  minimal astral form the man goldens pin); this helper remains a
   --  renderer-discretion emission-shape seam and unit-test hook.
   --
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Unicode_Escape (Code_Point : Unicode_Code_Point) return String
   with
     Pre  => Is_Valid_Scalar (Code_Point),
     Post =>
       Unicode_Escape'Result'Length >= 5
       and then Unicode_Escape'Result (1) = '\'
       and then Unicode_Escape'Result (2) = '['
       and then Unicode_Escape'Result (3) = 'u'
       and then Unicode_Escape'Result (Unicode_Escape'Result'Last) = ']';

   ---------------------------------------------------------------------------
   --  Assembly
   ---------------------------------------------------------------------------

   --  Joins the buffered lines with LF between them and ends with exactly
   --  one trailing LF ("every page ends with exactly one LF", §4.4).  The
   --  empty buffer yields the empty string.  Deterministic: content derives
   --  solely from the appended calls (FUNC-MAN-015 — no wall clock, locale,
   --  process identity, or unordered containers anywhere, §4.2).
   --
   --  @relation(FUNC-MAN-015)
   --  @relation(REQ-MAN-004)
   function Image (Target : Buffer) return String
   with Post => (if Image'Result'Length > 0 then Image'Result (Image'Result'Last) = ASCII.LF);

private

   use Ada.Strings.Unbounded;

   package Line_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Ada.Strings.Unbounded.Unbounded_String);

   type Buffer is record
      Lines : Line_Vectors.Vector;
   end record;

end Aclida_Docgen.Roff;
