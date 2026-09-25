-------------------------------------------------------------------------------
--  aclida_man - Json_Reader: strict schema-only dump reader
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Man.Json_Reader
--
--  Purpose:
--    The hand-rolled, strict, purpose-built JSON reader for the known
--    OpenCLI + Aclida superset schema (envelope opencli "0.1" / schema
--    "aclida-1") produced by the hidden __dump-registry subcommand
--    (REQ-MAN-001; mirroring the emitter's no-JSON-dependency decision,
--    ADR-0023).  Read transforms the dump TEXT into the Aclida_Man.Model
--    tree (two-phase design, tech spec §1.1) with path-precise Result
--    errors — never exceptions.
--
--  Crate Note (there is no root package Aclida_Man):
--    The library-level unit Aclida_Man IS the main procedure
--    (src/aclida_man.adb; exec-crate precedent, tech spec §4.1), so no
--    aclida_man.ads exists; every child package carries this crate note.
--    The crate MUST NOT compile against any Aclida CLI.* unit (REQ-MAN-002);
--    only libs/common's Aclida.Results is used.  Sibling modules: Errors,
--    Options, Model, Roff_Escape, Roff, Renderer, Filename, Writer.
--
--  Responsibilities:
--    * Read: the single entry point — dump text in, Model or Error out.
--    * Envelope gate: exactly the four top-level members; "opencli" and
--      "schema" marker values checked against the constants below
--      (REQ-IRJSON-002); "info" identity fields consumed as present
--      (title/summary/version) plus the root-only x-aclida-env-prefix and
--      x-aclida-authors facets (REQ-IRJSON-006/011).
--    * Tree/order decode per REQ-IRJSON-003: command tree recursive to
--      arbitrary depth, registration order everywhere (options,
--      arguments, aliases, subcommands, exit codes, envNames).
--    * Escape-to-escape string scanning (tech spec §3.3): the string
--      scanner delegates to Roff_Escape (Has_Well_Formed_Escapes for the
--      lone-surrogate rejection, Protect_String for the translation).
--      NO decoding-to-characters anywhere in the reader: model text stays
--      ROFF-protected ASCII (backslashes only as '\\' or "\[uXXXX]"
--      heads; LF/HT the only control bytes; non-LF/CR/HT control code
--      points survive visibly as "\[uXXXX]").
--    * Strictness policy (tech spec §3.5):
--        - Unknown "x-aclida-*" members: silently TOLERATED (extension
--          namespace is open by design); counted per command in
--          Model.Command_Node.Unknown_X_Count for --verbose.
--        - Unknown non-"x-aclida" members inside known objects:
--          tolerated with an entry in
--          Model.Document.Unknown_Member_Warnings (image
--          "unknown member at <path>"); never fatal — schema drift within
--          aclida-1 must not break rendering, but must be observable.
--        - Malformed JSON, wrong-typed known members, missing/wrong
--          envelope markers, duplicate keys nesting violations: hard
--          Result error carrying the document path (Kind K_Invalid_Dump).
--        - Duplicate keys within one object: last value wins + an
--          Unknown_Member_Warnings entry (single-emitter producers; the
--          warning keeps discipline observable).
--    * Path-precise diagnostics: every failure's Error.Path carries the
--      JSON-path-style location ("$.command.subcommands[2].options[0]"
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
--    * FUNC-MAN-014 / REQ-MAN-004 — escaped non-ASCII content is
--      transliterated losslessly to \[uXXXX] escapes (no truncation,
--      replacement, or omission).
--    * REQ-MAN-002 — no Aclida CLI.* imports; schema-only consumption.
--    * Consumed document facets: REQ-IRJSON-002 (envelope), 003 (command
--      tree + registration order), 004 (exitCodes), 005 (categories),
--      006 (env facets + envNames), 007 (x-aclida-* namespace tolerance),
--      009/010 (pure-ASCII, deterministic input shape), 011
--      (x-aclida-authors).
--
--  External Effects: None (pure text-to-model transformation; no I/O).
--  Thread Safety: Pure function of Data.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Aclida.Results;
with Aclida_Man.Errors;
with Aclida_Man.Model;

package Aclida_Man.Json_Reader
  with SPARK_Mode => Off
is

   use Aclida_Man.Errors;

   ---------------------------------------------------------------------------
   --  Envelope gate constants (REQ-IRJSON-002; tech spec §3.2)
   ---------------------------------------------------------------------------

   --  Required envelope marker values; a dump with any other "opencli" /
   --  "schema" value is rejected (Kind K_Invalid_Dump) — a change to the
   --  schema markers is a schema-version event, not a reader concern.
   Expected_Opencli_Version : constant String := "0.1";
   Expected_Schema_Version  : constant String := "aclida-1";

   ---------------------------------------------------------------------------
   --  Entry point
   ---------------------------------------------------------------------------

   package Parser_Results is new Aclida.Results
     (Success_Type => Aclida_Man.Model.Document,
      Error_Type   => Aclida_Man.Errors.Error_Record);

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
   function Read (Data : String) return Parser_Results.Result
   with
     Post => (if Parser_Results.Is_Failure (Read'Result)
              then Parser_Results.Get_Error (Read'Result).Kind = K_Invalid_Dump);

end Aclida_Man.Json_Reader;
