-------------------------------------------------------------------------------
--  aclida_docgen - Json_Reader: strict schema-only dump reader
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Json_Reader
--
--  Purpose:
--    The hand-rolled, strict, purpose-built JSON reader for the known
--    OpenCLI + Aclida superset schema (envelope opencli "0.1" / schema
--    "aclida-2", ADR-0033) produced by the hidden __dump-registry subcommand
--    (REQ-MAN-001; mirroring the emitter's no-JSON-dependency decision,
--    ADR-0023).  Read transforms the dump TEXT into the Aclida_Docgen.Model
--    tree (two-phase design, tech spec §1.1) with path-precise Result
--    errors — never exceptions.  Per ADR-0025's format-neutral shared core
--    it decodes JSON \uXXXX escapes (including surrogate pairs) to UTF-8
--    bytes, so the Model holds decoded text rather than roff-escaped text
--    (tech spec §3.2/§3.4).
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Writer, Filename, Renderer, Roff_Escape, Roff, Man_Renderer,
--    Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Read: the single entry point — dump text in, Model or Error out.
--    * Envelope gate: exactly the four top-level members; "opencli" and
--      "schema" marker values checked against the constants below
--      (REQ-IRJSON-002); "info" identity fields consumed as present
--      (title/summary/version) plus the root-only x-aclida-env-prefix,
--      x-aclida-authors and x-aclida-epilogue facets (REQ-IRJSON-006/011,
--      ADR-0033 §7).
--    * Derivations after a successful read (ADR-0033 §3, §10.12): each
--      command's env-name list (Model.Command_Node.Env_Names, from its own
--      options' and positionals' x-aclida-env), and the built-in recursive
--      options of the ancestors (--help, emitted once on the root) listed
--      among the own options of every descendant that does not declare
--      the same name — the renderers' treatment of the per-command help.
--    * Tree/order decode per REQ-IRJSON-003: command tree recursive to
--      arbitrary depth, registration order everywhere (options,
--      arguments, aliases, commands, exit codes, examples).
--    * String scanning / JSON escape decode (tech spec §3.4): the string
--      scanner validates the escape inventory first (Has_Well_Formed_Escapes
--      — lone surrogates are a K_Invalid_Dump Result error, path-precise)
--      and then translates JSON escapes directly to decoded UTF-8 bytes:
--      short escapes -> LF/HT (CR normalised to LF); \" \/ \\ -> literal
--      chars; \uXXXX = 0x20..0x7E -> the character; other \uXXXX scalars
--      (including surrogate pairs folded to one astral scalar) -> their
--      1..4 UTF-8 bytes.  NO roff escape text is produced anywhere in the
--      reader; the escape-inventory predicate lives here because JSON
--      strictness belongs to the JSON reader.
--    * Strictness policy (tech spec §3.5):
--        - Unknown "x-aclida-*" members: silently TOLERATED (extension
--          namespace is open by design); counted per command in
--          Model.Command_Node.Unknown_X_Count for --verbose.
--        - Unknown non-"x-aclida" members inside known objects, at every
--          nesting level (command, option, value holder, arity, category,
--          positional, environment entry, allowed-value entry, exit code,
--          example): tolerated with an entry in
--          Model.Document.Unknown_Member_Warnings (image
--          "unknown member at <path>"); never fatal — schema drift within
--          aclida-2 must not break rendering, but must be observable.
--        - Unknown values of known enumerated facets
--          (x-aclida-occurrences, x-aclida-word-capture): read as the
--          default and recorded as a warning ("unknown value ...").
--        - An exit-code entry without its "code": hard Result error (no
--          fabricated code); a negative code is read as is.
--        - Malformed JSON, wrong-typed known members, missing/wrong
--          envelope markers, duplicate keys nesting violations: hard
--          Result error carrying the document path (Kind K_Invalid_Dump).
--        - Duplicate keys within one object: last value wins + an
--          Unknown_Member_Warnings entry (single-emitter producers; the
--          warning keeps discipline observable).
--    * Path-precise diagnostics: every failure's Error.Path carries the
--      JSON-path-style location ("$.command.commands[2].options[0]"
--      style) and Byte_Position where feasible (§7.1); Message names the
--      violated expectation.
--
--  Design Notes / structural expectations (tech spec §4.1):
--    * Input contract: the reader accepts the PURE-ASCII UTF-8 document of
--      REQ-IRJSON-009 — one byte == one character (String indexing), so
--      the scanner is byte-level by construction: no exceptions, no I/O
--      (Data is already in memory; stdin/file reads belong to Writer), no
--      external JSON library ever (REQ-MAN-001's dependency-freedom
--      clause), no unbounded lookahead beyond one escape sequence.
--    * Value support per REQ-MAN-001: object, array, string, number,
--      boolean, null — unknown-shaped values under known members are
--      schema failures; numbers are consumed only where the schema knows
--      them (code values, arity, version text stays string).
--    * Access types: the exception allowed by the tech spec — the model is
--      access-chained (Command_Ptr, model §3.2 "arbitrary depth, no
--      registry caps"); no other access types are part of this module's
--      public surface.
--    * Error kind invariant: every failure of Read is K_Invalid_Dump
--      (usage/I-O errors happen in other modules; see the Post).
--
--  Requirements Coverage:
--    * REQ-MAN-001 — strict purpose-built reader: value support, \uXXXX
--      escapes (lowercase hex, surrogate pairs), short escapes, pure-ASCII
--      input contract, Result errors with path + byte position,
--      dependency freedom.
--    * FUNC-MAN-001 — input derived exclusively from the dump document.
--    * FUNC-MAN-014 / REQ-MAN-004 — escaped non-ASCII content survives
--      losslessly (decoded to UTF-8 here; re-encoded by the man renderer).
--    * FUNC-MKDN-001 — input derived exclusively from the dump document
--      for the Markdown renderer too.
--      @relation(FUNC-MKDN-001)
--    * FUNC-MKDN-017 — decode \uXXXX escapes (including surrogate pairs)
--      to UTF-8 so the emitted Markdown carries the original characters.
--      @relation(FUNC-MKDN-017)
--    * REQ-MKDN-001 — the one shared strict reader for every renderer.
--      @relation(REQ-MKDN-001)
--    * REQ-MAN-002 — no Aclida CLI.* imports; schema-only consumption.
--    * Consumed document facets: REQ-IRJSON-002 (envelope), 003 (command
--      tree + registration order), 004 (exitCodes), 005 (categories),
--      006 (env facets), 007 (dialect rule; x-aclida-* tolerance),
--      009/010 (pure-ASCII, deterministic input shape), 011
--      (x-aclida-authors).
--    * REQ-IRJSON-022 — the documentation facts (ADR-0035): info
--      description / license / contact / x-aclida-man (section 1..9, else a
--      reader error), command x-aclida-see-also / files / standards / bugs /
--      history / custom-sections / builtin-role; strict shapes, unknown
--      members and roles and unparsable references warned, never fatal.
--      @relation(REQ-IRJSON-022)
--
--  External Effects: None (pure text-to-model transformation; no I/O).
--  Thread Safety: Pure function of Data.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Aclida.Results;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Model;

package Aclida_Docgen.Json_Reader
  with SPARK_Mode => Off
is

   use Aclida_Docgen.Errors;

   ---------------------------------------------------------------------------
   --  Envelope gate constants (REQ-IRJSON-002; tech spec §3.2)
   ---------------------------------------------------------------------------

   --  Required envelope marker values; a dump with any other "opencli" /
   --  "schema" value is rejected (Kind K_Invalid_Dump) — a change to the
   --  schema markers is a schema-version event, not a reader concern.  The
   --  retired "aclida-1" dialect (ADR-0033: no compatibility layer) is
   --  rejected with a message naming the regeneration it needs.
   Expected_Opencli_Version : constant String := "0.1";
   Expected_Schema_Version  : constant String := "aclida-2";

   ---------------------------------------------------------------------------
   --  Escape-inventory predicate (tech spec §3.4; unit-test seam)
   ---------------------------------------------------------------------------

   --  True when Raw (a JSON string body INCLUDING its escape sequences as
   --  raw text) contains only interpretable escapes: every '\' starts
   --  \b \f \t \n \r \" \/ \\ or \uXXXX with a lowercase hex digit pair
   --  set; \uD8xx must be followed by a \uDCxx low surrogate; a leading
   --  \uDCxx or an unmatched high surrogate fails.  Read calls this
   --  predicate first and turns False into a Result error (Kind
   --  K_Invalid_Dump, path-precise) — this module raises nothing.  Raw
   --  bytes 0x20..0x7E are always fine; raw control bytes (< 0x20) inside a
   --  JSON string body are a separate reader-level JSON error.
   --
   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MKDN-017)
   function Has_Well_Formed_Escapes (Raw : String) return Boolean;

   ---------------------------------------------------------------------------
   --  Entry point
   ---------------------------------------------------------------------------

   package Parser_Results is new
     Aclida.Results (Success_Type => Aclida_Docgen.Model.Document, Error_Type => Aclida_Docgen.Errors.Error_Record);

   --  Reads the dump document Data (the whole document text, one byte per
   --  character per REQ-IRJSON-009's pure-ASCII contract) and returns the
   --  populated Model (Root being the document's "command" node) or a
   --  path-precise K_Invalid_Dump error (the only failure kind this
   --  module produces — see Post).  The document is consumed in one
   --  buffer; no streaming state is kept between calls, and the result
   --  owns the newly allocated command tree (§3.2 storage note).
   --
   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-002)
   --  @relation(REQ-MAN-004)
   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-017)
   --  @relation(REQ-MKDN-001)
   function Read (Data : String) return Parser_Results.Result
   with
     Post =>
       (if Parser_Results.Is_Failure (Read'Result) then Parser_Results.Get_Error (Read'Result).Kind = K_Invalid_Dump);

end Aclida_Docgen.Json_Reader;
