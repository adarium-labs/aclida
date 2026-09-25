-------------------------------------------------------------------------------
--  aclida_docgen - Markdown: deterministic Markdown output buffer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Markdown
--
--  Purpose:
--    The deterministic Markdown output layer of the tool: an append-only
--    Buffer (line vector) with heading, table, fenced-block, list,
--    HTML-comment, and paragraph emitters that the Markdown renderer composes
--    pages from (tech spec §4.1/§4.4).  It is the Markdown analogue of
--    Aclida_Docgen.Roff's man macro layer and owns no schema or section
--    knowledge.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown_Renderer.
--
--  Responsibilities:
--    * Buffer: append-only accumulator of output lines; deterministic
--      iteration order is append order (FUNC-MKDN-018 — no wall-clock,
--      locale, process-identity, or unordered-container content anywhere;
--      tech spec §4.2).
--    * Fixed-ASCII HTML-comment banner (no timestamp, §4.3).
--    * ATX heading emitter (H1 document title, H2 sections; H3+ reserved,
--      §4.3).
--    * GFM table emitter (header + rows) for the Options/Arguments/
--      Commands/Environment/Exit-status tables (§4.3).
--    * Fenced code-block emitter (bare usage fence and ```shell example
--      blocks, §4.3).
--    * Bullet-list emitter (See also, §4.3).
--    * Body-text / paragraph emitters that apply Markdown_Escape as the
--      LAST step before buffering (§3.6), including the shared §4.4
--      paragraph model (blank-line split; all-indented paragraphs become
--      fenced code blocks; plain lines escaped line-by-line; three or more
--      consecutive blank output lines collapse to one).
--    * Image: the whole page (LF-joined, exactly one trailing LF).
--
--  Design Notes (escaping boundary, exactly-once):
--    Inline escaping belongs to Aclida_Docgen.Markdown_Escape.  Text and
--    paragraph emitters apply it themselves as the final step (mirroring
--    Roff's render-side escape application); heading, table, and list
--    emitters take already-composed inline Markdown from the renderer (code
--    spans, links, escaped cells), so no pass re-scans its own output.
--    Table cells must therefore be table-safe (pipes escaped via
--    Markdown_Escape.Escape_Table_Cell) before Append_Table_Row.
--
--  Requirements Coverage:
--    * FUNC-MKDN-002 — GFM/CommonMark-conformant output structure.
--      @relation(FUNC-MKDN-002)
--    * FUNC-MKDN-018 — deterministic, byte-stable buffer content.
--      @relation(FUNC-MKDN-018)
--    * REQ-MKDN-001 — shared core module (the Markdown sibling of Roff).
--      @relation(REQ-MKDN-001)
--
--  External Effects: None (buffer building is pure; file I/O belongs only to
--    Aclida_Docgen.Writer).
--  Thread Safety: Buffer is a value type; concurrent instances are fine.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Aclida_Docgen.Markdown
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Fixed banner (tech spec §4.3)
   ---------------------------------------------------------------------------

   --  The first line of every page: fixed ASCII payload, no timestamp
   --  (FUNC-MKDN-018).
   Banner_Text : constant String :=
     "<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->";

   ---------------------------------------------------------------------------
   --  Buffer
   ---------------------------------------------------------------------------

   --  ATX heading level; H1 = the document title (once per page), H2 = every
   --  section; H3+ are reserved seams (§4.3).
   type Heading_Level is range 1 .. 6;

   --  Append-only output accumulator; default initialisation yields an EMPTY
   --  buffer ready for appends.  Image ends with exactly one LF once any
   --  content has been emitted.
   type Buffer is private;

   --  True when nothing has been appended yet.
   function Is_Empty (Target : Buffer) return Boolean;

   --  Appends the fixed HTML-comment banner line.
   --
   --  @relation(FUNC-MKDN-018)
   procedure Append_Banner (Target : in out Buffer);

   --  Appends an ATX heading line "<Level '#'s> <Text>".  Text is final
   --  inline Markdown (the renderer code-spans the H1 titles); no escaping is
   --  applied here.
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_Heading
     (Target : in out Buffer;
      Level  : Heading_Level;
      Text   : String);

   --  Appends one empty separator line.
   procedure Append_Blank (Target : in out Buffer);

   --  Appends one line VERBATIM (no escaping).  The bare usage fence carries
   --  a grammar fragment (`[COMMAND]`, `<TARGET>`), not free text: its
   --  bracket/angle tokens must survive un-escaped, so the renderer composes
   --  them through this raw path.
   --
   --  @relation(FUNC-MKDN-006)
   procedure Append_Raw_Line (Target : in out Buffer; Text : String);

   --  Appends one body text line, applying Markdown_Escape.Escape_Text as
   --  the last step before buffering (§3.6).
   --
   --  @relation(FUNC-MKDN-016)
   procedure Append_Text_Line (Target : in out Buffer; Text : String);

   --  Assembles model text into the shared §4.4 paragraph model and appends
   --  the result: split on blank lines ("LF [space/tab] LF"); a paragraph
   --  whose lines ALL start with space/tab becomes a fenced code block
   --  (verbatim lines between ``` fences, no inline escaping); plain
   --  paragraphs are appended line-by-line with Escape_Text applied; three
   --  or more consecutive blank output lines collapse to one.
   --
   --  @relation(FUNC-MKDN-007)
   --  @relation(FUNC-MKDN-016)
   procedure Append_Paragraphs (Target : in out Buffer; Text : String);

   --  Appends a GFM table header: the two-cell "| Left | Right |" row and
   --  its "| --- | --- |" delimiter.  Cells are final inline Markdown.
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_Table_Header
     (Target : in out Buffer;
      Left   : String;
      Right  : String);

   --  Appends one two-cell "| Left | Right |" table row.  Cells must already
   --  be table-safe (Markdown_Escape.Escape_Table_Cell for free text); the
   --  emitter adds only the pipes and padding.
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_Table_Row
     (Target : in out Buffer;
      Left   : String;
      Right  : String);

   --  Appends a fence opener: "```" & Info (empty Info = a bare fence, used
   --  by the Usage block; "shell" for Examples).
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_Fence_Begin
     (Target : in out Buffer; Info : String := "");

   --  Appends the closing "```" fence line.
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_Fence_End (Target : in out Buffer);

   --  Appends a bullet-list item "- " & Text.  Text is final inline Markdown
   --  (the renderer builds relative links); no escaping is applied here.
   --
   --  @relation(FUNC-MKDN-002)
   procedure Append_List_Item (Target : in out Buffer; Text : String);

   ---------------------------------------------------------------------------
   --  Assembly
   ---------------------------------------------------------------------------

   --  Joins the buffered lines with LF between them and ends with exactly one
   --  trailing LF ("every page ends with exactly one LF", §4.4).  The empty
   --  buffer yields the empty string.  Deterministic: content derives solely
   --  from the appended calls (FUNC-MKDN-018).
   --
   --  @relation(FUNC-MKDN-018)
   function Image (Target : Buffer) return String
   with
     Post => (if Image'Result'Length > 0
              then Image'Result (Image'Result'Last) = ASCII.LF);

private

   use Ada.Strings.Unbounded;

   package Line_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Ada.Strings.Unbounded.Unbounded_String);

   type Buffer is record
      Lines : Line_Vectors.Vector;
   end record;

end Aclida_Docgen.Markdown;
