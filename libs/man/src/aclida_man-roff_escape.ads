-------------------------------------------------------------------------------
--  aclida_man - Roff_Escape: ROFF protection of model text and output lines
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Man.Roff_Escape
--
--  Purpose:
--    The two exactly-once escaping passes of aclida-man (tech spec §3.4)
--    plus the ASCII-purity predicate backing REQ-MAN-004:
--
--      1. READER SIDE (Protect_String): JSON escape text -> ROFF-protected
--         model text, via ESCAPE-TO-ESCAPE translation that never decodes
--         to characters (§3.3 gate decision).  Backslashes in model text
--         appear only as "\\" (escaped literal, FUNC-MAN-013's mandated
--         spelling) or as the head of "\[uXXXX]" (groff Unicode escape).
--      2. RENDER SIDE (Escape_Line + Guard_Line_Start), applied per OUTPUT
--         line as the last step before buffering: every '-' -> '\-', then
--         an '&' guard for lines starting with '.' or "'".
--
--  Crate Note (there is no root package Aclida_Man):
--    The library-level unit Aclida_Man IS the main procedure
--    (src/aclida_man.adb; exec-crate precedent, tech spec §4.1), so no
--    aclida_man.ads exists; every child package carries this crate note.
--    The crate MUST NOT compile against any Aclida CLI.* unit (REQ-MAN-002);
--    only libs/common's Aclida.Results is used.  Sibling modules: Errors,
--    Options, Json_Reader, Model, Roff, Renderer, Filename, Writer.
--
--  Responsibilities:
--    * Protect_String: the §3.3 translation table (short escapes -> LF/HT
--      bytes with CR normalised to LF; \" \/ and \\ -> literal chars /
--      escaped backslash; \uXXXX<0x20 and \u007F -> \[uXXXX]; \uXXXX =
--      0x20..0x7E -> literal pass-through; non-ASCII BMP \uXXXX ->
--      \[uXXXX] case-preserved; surrogate pairs folded by plain integer
--      math on the hex digits -> one \[uXXXXXX] with up to six lowercase
--      hex digits; lone surrogates rejected via Has_Well_Formed_Escapes).
--    * Escape_Line / Guard_Line_Start: the universal hyphen rule (ALL
--      hyphen-minus in human-readable output becomes '\-' — the FUNC-MAN-013
--      reading; the workbench's narrower contextual rule is deliberately
--      not followed) and the '.'/' line-start guard.
--    * Is_Pure_ASCII: byte-level printable-ASCII+LF+HT predicate shared by
--      renderer contracts and tests (REQ-MAN-004).
--
--  Design Notes (composition / idempotence — FUNC-MAN-015 hooks):
--    Exactly-once by construction; the passes are NOT idempotent and are
--    never re-applied to their own output: the reader pass never re-scans
--    model text, and the render side NEVER parses backslashes at all (it
--    touches only '-', line starts, and the structural bytes the reader
--    already produced), so '\\' insertions cannot collide with "\[uXXXX]"
--    heads or later insertions (tech spec §3.4).  Macro/control lines are
--    emitted by Roff on separate code paths with fixed ASCII payloads, so
--    body-text escapes can never corrupt macro syntax; a body line starting
--    with a protected escape (e.g. an accented word after reader
--    protection) begins with '\' — an escape, not a control character —
--    and needs no guard.  All functions are pure over plain String
--    (byte-level = the tool's single-backend contract, tech spec §11).
--
--  Requirements Coverage:
--    * FUNC-MAN-013 — hyphen-minus -> '\-', backslash -> '\\', '.'/''
--      line-start guard.
--    * FUNC-MAN-014 / REQ-MAN-004 — Unicode no-loss at the ROFF level; the
--      output is pure ASCII by construction.
--    * REQ-MAN-001 — strict escape inventory; lone surrogates are a schema
--      violation surfaced as a Result error by the reader (via
--      Has_Well_Formed_Escapes).
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

package Aclida_Man.Roff_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Reader-side pass (tech spec §3.3)
   ---------------------------------------------------------------------------

   --  True when Raw (a JSON string body INCLUDING its escape sequences as
   --  raw text) contains only interpretable escapes per the §3.3 table:
   --  every '\' starts \b \f \t \n \r \" \/ \\ or \uXXXX with a lowercase
   --  hex digit pair set; \uD8xx must be followed by a \uDcxx low
   --  surrogate; a leading \uDcxx or an unmatched high surrogate fails.
   --  The reader calls this predicate first and turns False into a Result
   --  error (Kind K_Invalid_Dump, path-precise) — this module raises
   --  nothing.  Raw bytes 0x20..0x7E are always fine; raw control bytes
   --  (< 0x20) inside a JSON string body are a READER-level JSON error
   --  (not this predicate's concern).
   --
   --  @relation(REQ-MAN-001)
   function Has_Well_Formed_Escapes (Raw : String) return Boolean;

   --  Translates Raw into the ROFF-protected model text per the §3.3
   --  table — escape-to-escape, never decoding to characters:
   --
   --    \b \f \t \n \r            -> structural bytes (LF/HT; \r -> LF,
   --    (and \u0009/\u000a/\u000d)   line-ending normalisation only)
   --    \" \/                     -> literal '"' / '/'
   --    \\                        -> literal '\\' (escaped-literal form,
   --                                 FUNC-MAN-013's mandated spelling)
   --    \uXXXX < 0x20, \u007F     -> '\[uXXXX]' (lossless, visibly escapes
   --                                 a missing glyph; cannot occur from
   --                                 the Aclida producer in practice)
   --    \uXXXX = 0x20..0x7E       -> literal pass-through
   --    \uXXXX non-ASCII BMP      -> '\[uXXXX]' (hex digits preserved,
   --                                 lowercase normalised, case preserved
   --                                 semantically)
   --    \uD83D\uDE00 etc.         -> one '\[uXXXXXX]' (pair-folded: plain
   --                                 integer math on the hex digits, up to
   --                                 six lowercase hex digits — no UTF-8
   --                                 anywhere)
   --    raw bytes 0x20..0x7E      -> pass-through
   --
   --  Golden consequence (§3.3): the dump string "caf\u00e9 \ud83d\ude00"
   --  flows through as model text "caf\[u00e9] \[u1f600]" — one escape in,
   --  one escape out, no decode in between.
   --
   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Protect_String (Raw : String) return String with
     Pre  => Has_Well_Formed_Escapes (Raw),
     Post => (for all Char_C of Protect_String'Result =>
                Char_C = ASCII.LF
                or else Char_C = ASCII.HT
                or else (Character'Pos (Char_C) in 16#20# .. 16#7E#));

   ---------------------------------------------------------------------------
   --  Render-side pass (tech spec §3.4; applied per OUTPUT text line)
   ---------------------------------------------------------------------------

   --  Replaces EVERY '-' with '\-' (the universal FUNC-MAN-013 rule: under
   --  groff text typesetting a bare '-' may render as a MINUS sign on
   --  PostScript/PDF devices while '\-' is the hyphen-minus glyph).  Text
   --  other than '-' is left untouched (notably backslashes — pass-through
   --  only, per the composition rule above; macros like .BR are emitted on
   --  separate code paths).  NOT idempotent: a second application would
   --  double the inserted '\' characters.
   --
   --  @relation(FUNC-MAN-013)
   function Escape_Line (Text : String) return String;

   --  Prefixes "\&" when the line's first character is '.' or ''' (groff's
   --  two control characters), preventing unintentional macro invocation;
   --  otherwise returns Text unchanged.  Empty lines are returned as-is.
   --
   --  @relation(FUNC-MAN-013)
   function Guard_Line_Start (Text : String) return String with
     Post => (if Guard_Line_Start'Result'Length > 0
              then Guard_Line_Start'Result (Guard_Line_Start'Result'First)
                     /= '.'
                     and then Guard_Line_Start'Result
                               (Guard_Line_Start'Result'First) /= ''');

   ---------------------------------------------------------------------------
   --  Purity predicate (shared with Renderer contracts and tests)
   ---------------------------------------------------------------------------

   --  True when Text is pure ASCII with only printable characters (0x20..
   --  0x7E) plus LF and HT — the REQ-MAN-004 output contract at byte
   --  level.  Empty Text is pure.
   --
   --  @relation(REQ-MAN-004)
   function Is_Pure_ASCII (Text : String) return Boolean is
     (for all Byte_C of Text =>
        Byte_C = ASCII.LF
        or else Byte_C = ASCII.HT
        or else (Character'Pos (Byte_C) in 16#20# .. 16#7E#));

end Aclida_Man.Roff_Escape;
