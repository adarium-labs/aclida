-------------------------------------------------------------------------------
--  aclida_docgen - Markdown_Escape: CommonMark escaping of model text
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Markdown_Escape
--
--  Purpose:
--    The exactly-once escaping passes of the Markdown renderer (tech spec
--    §3.6), the CommonMark analogue of the man renderer's ROFF protection.
--    Model text is format-neutral decoded UTF-8 (§3.2); this module turns it
--    into structurally safe Markdown without ever decoding or re-encoding
--    non-ASCII bytes (FUNC-MKDN-017).
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown, Markdown_Renderer.
--
--  Responsibilities (two content classes, tech spec §3.6):
--    * Token fields (command/option/argument names, placeholders, env names,
--      aliases, file paths, category names) are emitted inside inline-code
--      spans via Code_Span, so every Markdown metacharacter inside is
--      literal (FUNC-MKDN-016).
--    * Free-text fields (descriptions, longDescription, deprecation
--      messages, example descriptions, author strings, exit-code meanings,
--      env descriptions) pass through Escape_Text, which per line
--      backslash-escapes the inline metacharacter set (backslash first) and
--      then applies the block line-start guard; Escape_Table_Cell adds the
--      single-line collapse a GFM table cell requires.
--
--  Design Notes (composition / exactly-once — FUNC-MKDN-016):
--    No pass re-scans its own output: the line-start guard runs after inline
--    escaping and only prepends a backslash, and the escaping set is applied
--    left-to-right on the source, never on the result.  Non-ASCII bytes are
--    untouched.  The generator's own punctuation is ASCII — the variadic
--    ellipsis is "..." (three full stops), never U+2026 (FUNC-MKDN-006's
--    scope note); model content may legitimately carry U+2026 and is emitted
--    verbatim (the ASCII rule governs the generator's spelling, not the
--    user's text).  All functions are pure over plain String (byte-level =
--    the tool's single-backend contract, tech spec §11).
--
--  Requirements Coverage:
--    * FUNC-MKDN-016 — pipe/backtick/angle-bracket escaping, token code
--      spans, block line-start guard.
--      @relation(FUNC-MKDN-016)
--    * FUNC-MKDN-002 — the escaping keeps the output structurally valid
--      GFM/CommonMark.
--      @relation(FUNC-MKDN-002)
--    * FUNC-MKDN-017 — non-ASCII content is passed through losslessly.
--      @relation(FUNC-MKDN-017)
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

package Aclida_Docgen.Markdown_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Inline-code spans (token fields)
   ---------------------------------------------------------------------------

   --  Wraps Token in a CommonMark inline-code span.  One backtick by default;
   --  when Token itself contains backticks the fence is one longer than the
   --  longest internal run, padded with spaces (the CommonMark inline-code
   --  rule).  Tokens are schema-constrained to name-safe characters, so the
   --  backtick-run case is a defensive, tested corner.
   --
   --  @relation(FUNC-MKDN-016)
   function Code_Span (Token : String) return String
   with
     Post => Code_Span'Result'Length >= 2
             and then Code_Span'Result (Code_Span'Result'First) = '`'
             and then Code_Span'Result (Code_Span'Result'Last) = '`';

   ---------------------------------------------------------------------------
   --  Free text
   ---------------------------------------------------------------------------

   --  Escapes free text so it cannot form emphasis, a link, a code span, raw
   --  HTML, or a table pipe, and cannot open a block construct.  Per line, in
   --  this order:
   --    * backslash-escape the inline metacharacter set "\ ` * _ [ ] < > |"
   --      (backslash first);
   --    * block line-start guard: backslash-escape the first non-space
   --      character when the line would otherwise open a block construct
   --      ('#', '>', '-', '+', '*', '`', '~', or a digit run followed by
   --      '.'/')').
   --  Non-ASCII bytes are untouched.  LF bytes are preserved (one output line
   --  per input line); use Escape_Table_Cell inside a table cell.
   --
   --  @relation(FUNC-MKDN-016)
   --  @relation(FUNC-MKDN-017)
   function Escape_Text (Text : String) return String
   with
     Post => Escape_Text'Result'Length >= Text'Length;

   --  Escape_Text plus the table-cell single-line rule: internal LF and blank
   --  line runs collapse to a single space, so the result carries no LF and
   --  the "|"-escaping of Escape_Text is guaranteed.  Multi-paragraph content
   --  belongs in non-table sections.
   --
   --  @relation(FUNC-MKDN-016)
   function Escape_Table_Cell (Text : String) return String
   with
     Post => (for all Char_C of Escape_Table_Cell'Result => Char_C /= ASCII.LF);

end Aclida_Docgen.Markdown_Escape;
