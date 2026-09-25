-------------------------------------------------------------------------------
--  aclida_docgen - Errors: shared error model and exit-code contract
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Errors
--
--  Purpose:
--    The single error model of the aclida-doc tool crate (the generic
--    multi-format documentation tool, ADR-0025): the Result Error payload
--    shared by every fallible subprogram of the tool, plus the tool's own
--    exit codes.  aclida-doc is an external, schema-only renderer that
--    consumes the Command IR JSON dump document (ADR-0023 / ADR-0024) via
--    the pipe recipe
--    "myapp __dump-registry | aclida-doc [--format man|markdown] --output-dir OUT/".
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used, per the approved tech spec
--    (docs/tech-specs/markdown-doc-generation.md).  Sibling modules:
--    Options, Model, Unicode, Json_Reader, Writer, Filename, Renderer,
--    Roff_Escape, Roff, Man_Renderer, Markdown_Escape, Markdown,
--    Markdown_Renderer.  Binary name "aclida-doc" (ADR-0025); exit codes
--    0 ok, 1 usage, 2 invalid dump, 3 I-O.
--
--  Responsibilities:
--    * Error_Kind classification (K_Usage / K_Invalid_Dump / K_Io), mapping
--      1:1 to exit codes 1 / 2 / 3 (tech spec §7.2).
--    * Bounded Error_Record: message + optional document path
--      ("$.command.subcommands[2]" style) + optional byte position.
--    * Make_Error / Extend_Message builders whose truncation never splits a
--      \[uXXXX] escape fragment (tech spec §3.1).
--    * The crate's Aclida.Results instantiation policy (see Design Notes).
--
--  Design Notes (Result instantiation policy):
--    Aclida.Results (libs/common) is generic over (Success_Type, Error_Type).
--    Per tech spec §3.1, EACH fallible module instantiates the generic once
--    in its own VISIBLE spec part with Error_Type => Aclida_Docgen.Errors
--    .Error_Record and a module-specific Success_Type: Options
--    .Options_Results, Json_Reader.Parser_Results, Renderer.Render_Results,
--    Writer.Read_Results / Write_Results / Boolean_Results.  The
--    instantiation cannot live in a body or private part: the parameterised
--    Result subtype is the public return type of that module's subprograms,
--    so the generic instance must be programme-visible to callers.  This is
--    safe: the generic depends only on Functional.Result, so instantiating
--    it never pulls String_Type (anystrings) or any Aclida CLI unit into the
--    tool's closure (tech spec §6).  One Error_Type exists crate-wide (this
--    Error_Record), so every Result failure carries the same shape.
--
--  Requirements Coverage:
--    * REQ-MAN-001 — Result-pattern errors; no exceptions anywhere in the
--      tool; path-precise diagnostics (§7.1).
--    * REQ-MKDN-001 — one Errors type and Result-pattern error contract
--      shared by every renderer.
--      @relation(REQ-MKDN-001)
--    * Exit-code constants 0/1/2/3 implement tech spec §7.2 (no dedicated
--      requirement UID exists for the tool's own exit codes).
--
--  External Effects: None (pure data and builders; no I/O).
--  Thread Safety: Error_Record is a passive bounded record with value
--    semantics.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).  The no-exception Result
--    discipline is still a house rule (REQ-MAN-001).

package Aclida_Docgen.Errors
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Bounded diagnostic payloads (tech spec §3.1)
   ---------------------------------------------------------------------------

   --  Upper bound of a diagnostic message in characters.
   Max_Message : constant := 512;

   --  Upper bound of a document path ("$.command.subcommands[2]" style).
   Max_Path : constant := 256;

   --  Where a failure came from; values map 1:1 to the tool's exit codes
   --  (tech spec §7.2): K_Usage -> 1, K_Invalid_Dump -> 2, K_Io -> 3.
   type Error_Kind is (K_Usage, K_Invalid_Dump, K_Io);

   --  The crate-wide Result error payload.  The default kind matches the
   --  tech spec (§3.1).  Message/Path are fixed buffers with a separate
   --  meaningful length; Length <= Max_Message and Path_Length <= Max_Path
   --  hold after every builder below.  Byte_Position records the offending
   --  byte where feasible (§7.1); 0 means "not recorded".
   type Error_Record is record
      Kind          : Error_Kind := K_Invalid_Dump;
      Message       : String (1 .. Max_Message) := [others => ' '];
      Length        : Natural                   := 0;  --  used part of Message
      Path          : String (1 .. Max_Path)    := [others => ' '];
      Path_Length   : Natural                   := 0;  --  used part of Path
      Byte_Position : Natural                   := 0;  --  0 = not recorded
   end record;

   ---------------------------------------------------------------------------
   --  Tool exit codes (tech spec §7.2)
   ---------------------------------------------------------------------------

   Exit_Ok           : constant := 0;  --  pages written
   Exit_Usage        : constant := 1;  --  tool usage error (K_Usage)
   Exit_Invalid_Dump : constant := 2;  --  invalid dump document (K_Invalid_Dump)
   Exit_Io_Error     : constant := 3;  --  environment / write failure (K_Io)

   ---------------------------------------------------------------------------
   --  Builders
   ---------------------------------------------------------------------------

   --  Builds a complete error record from parts.  Msg is copied into the
   --  bounded Message buffer (truncated at Max_Message when longer) and
   --  Document_Path into the bounded Path buffer (truncated at Max_Path).
   --  Truncation never splits a \[uXXXX] escape fragment: a cut falling
   --  between "\" and "]" of the final escape rewinds to before that escape
   --  (tech spec §3.1 — builders append whole protected fragments), so
   --  golden-visible diagnostics stay syntactically safe.
   --
   --  @relation(REQ-MAN-001)
   function Make_Error
     (Kind          : Error_Kind;
      Message       : String;
      Document_Path : String := "") return Error_Record
   with
     Post => Make_Error'Result.Length <= Max_Message
             and then Make_Error'Result.Path_Length <= Max_Path
             and then Make_Error'Result.Kind = Kind;

   --  Appends Fragment to E's message buffer.  Truncation follows the same
   --  never-split-an-escape rule as Make_Error.  Used by builders that
   --  assemble diagnostics from whole protected fragments.
   --
   --  @relation(REQ-MAN-001)
   procedure Extend_Message (E : in out Error_Record; Fragment : String);

   ---------------------------------------------------------------------------
   --  Images
   ---------------------------------------------------------------------------

   --  Returns the meaningful part of E.Message (never longer than
   --  Max_Message).
   --
   --  @relation(REQ-MAN-001)
   function Message_Image (E : Error_Record) return String
   with Post => Message_Image'Result'Length <= Max_Message;

   --  Returns the meaningful part of E.Path, or the empty string when no
   --  document path was recorded.
   --
   --  @relation(REQ-MAN-001)
   function Path_Image (E : Error_Record) return String
   with Post => Path_Image'Result'Length <= Max_Path;

   --  Renders the stderr diagnostic body "aclida-doc: <message>[ at
   --  <document path>]" (§7.1) minus the "aclida-doc: " prefix, which the
   --  caller (main) owns.  The " at <path>" part appears only when a path
   --  was recorded.
   --
   --  @relation(REQ-MAN-001)
   function Diagnostic_Image (E : Error_Record) return String;

end Aclida_Docgen.Errors;
