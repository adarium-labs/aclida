-------------------------------------------------------------------------------
--  aclida_docgen - Roff_Escape: render-side ROFF protection of output lines
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Roff_Escape
--
--  Purpose:
--    The exactly-once render-side escaping pass of the man renderer (tech
--    spec §3.4) plus the ASCII-purity predicate backing REQ-MAN-004.
--    Model text is format-neutral decoded UTF-8 (§3.2); Protect_Output_Line
--    is the exact inverse translation that re-encodes it to the man golden
--    form, applied per OUTPUT text line as the last step before buffering:
--    the universal hyphen rule, the escaped-literal backslash, the
--    \[uXXXX] rendering of non-ASCII/control scalars, then the '.'/''
--    line-start guard.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff, Man_Renderer,
--    Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Protect_Output_Line: one pass per output text line over the decoded
--      model text (tech spec §3.4) — ASCII 0x20..0x7E except '\' and '-'
--      literal; '\' -> "\\" (FUNC-MAN-013's mandated spelling); '-' -> "\-"
--      (universal hyphen rule); LF/HT structural; 0x7F and other C0 controls
--      -> "\[uXXXX]" (4-digit zero-padded); non-ASCII BMP scalar ->
--      "\[uXXXX]" (4-digit zero-padded); astral scalar -> "\[uXXXXX]"
--      (minimal-width lowercase hex via Aclida_Docgen.Unicode.Roff_Image).
--      Then Guard_Line_Start prefixes "\&" to lines beginning '.'/'''.
--    * Guard_Line_Start: the groff control-character guard.
--    * Is_Pure_ASCII: byte-level printable-ASCII+LF+HT predicate shared by
--      renderer contracts and tests (REQ-MAN-004).
--
--  Design Notes (composition / idempotence — FUNC-MAN-015 hooks):
--    Exactly-once by construction: the pass reads model bytes once and its
--    own "\\" / "\[uXXXX]" output is never re-scanned (the hyphen rule
--    touches only '-'; hex digits and the guard's first-character test
--    cannot corrupt an inserted escape).  Macro/control lines are emitted by
--    Roff on separate code paths with fixed ASCII payloads, so body-text
--    escapes can never corrupt macro syntax.  The reader no longer produces
--    roff text: JSON escapes are decoded to UTF-8 in Aclida_Docgen
--    .Json_Reader (tech spec §3.4), and this pass is the man format's only
--    re-encoding step.  All functions are pure over plain String (byte-level
--    = the tool's single-backend contract, tech spec §11).
--
--  Requirements Coverage:
--    * FUNC-MAN-013 — hyphen-minus -> '\-', backslash -> '\\', '.'/''
--      line-start guard.
--      @relation(FUNC-MAN-013)
--    * FUNC-MAN-014 / REQ-MAN-004 — Unicode no-loss at the ROFF level; the
--      output is pure ASCII by construction.
--      @relation(FUNC-MAN-014)
--      @relation(REQ-MAN-004)
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

package Aclida_Docgen.Roff_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Purity predicate (shared with renderer contracts and tests)
   ---------------------------------------------------------------------------

   --  True when Text is pure ASCII with only printable characters (0x20..
   --  0x7E) plus LF and HT — the REQ-MAN-004 output contract at byte level.
   --  Empty Text is pure.
   --
   --  @relation(REQ-MAN-004)
   function Is_Pure_ASCII (Text : String) return Boolean
   is (for all Byte_C of Text =>
         Byte_C = ASCII.LF or else Byte_C = ASCII.HT or else (Character'Pos (Byte_C) in 16#20# .. 16#7E#));

   ---------------------------------------------------------------------------
   --  Render-side pass (tech spec §3.4; applied per OUTPUT text line)
   ---------------------------------------------------------------------------

   --  Translates one decoded-UTF-8 model text line to the man golden form
   --  (tech spec §3.4 table):
   --
   --    ASCII 0x20..0x7E, except '\' and '-'  -> literal
   --    '\'                                    -> "\\" (escaped-literal form,
   --                                              FUNC-MAN-013's mandated
   --                                              spelling)
   --    '-'                                    -> "\-" (universal hyphen
   --                                              rule)
   --    LF / HT                                -> structural byte
   --    0x7F, other C0 controls                -> "\[uXXXX]" (4-digit)
   --    non-ASCII BMP scalar                   -> "\[uXXXX]" (4-digit)
   --    astral scalar                          -> "\[uXXXXX]" (minimal width)
   --
   --  Then the '.'/''' line-start guard (Guard_Line_Start) is applied, so
   --  the result is always pure ASCII (Post).  NOT idempotent: a second
   --  application would double the inserted '\' characters.
   --
   --  @relation(FUNC-MAN-013)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Protect_Output_Line (Text : String) return String
   with Post => Is_Pure_ASCII (Protect_Output_Line'Result);

   --  The byte translation of Protect_Output_Line WITHOUT the line-start
   --  guard: for the pieces of a line that is assembled from several
   --  protected parts (a "." that begins a piece is not the line start).
   --  Guard the assembled line (Roff.Append_Text_Line does).
   --
   --  @relation(FUNC-MAN-013)
   --  @relation(REQ-MAN-012)
   function Protect_Inline (Text : String) return String
   with Post => Is_Pure_ASCII (Protect_Inline'Result);

   --  Prefixes "\&" when the line's first character is '.' or ''' (groff's
   --  two control characters), preventing unintentional macro invocation;
   --  otherwise returns Text unchanged.  Empty lines are returned as-is.
   --  Compose it after the byte translation; Protect_Output_Line already
   --  applies it.
   --
   --  @relation(FUNC-MAN-013)
   function Guard_Line_Start (Text : String) return String
   with
     Post =>
       (if Guard_Line_Start'Result'Length > 0
        then
          Guard_Line_Start'Result (Guard_Line_Start'Result'First) /= '.'
          and then Guard_Line_Start'Result (Guard_Line_Start'Result'First) /= ''');

end Aclida_Docgen.Roff_Escape;
