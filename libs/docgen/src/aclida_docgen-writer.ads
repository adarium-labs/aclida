-------------------------------------------------------------------------------
--  aclida_docgen - Writer: the only I/O module of the tool
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Writer
--
--  Purpose:
--    The ONLY module of aclida-doc that touches files or streams (tech
--    spec §4.1): Read_Input (the dump document from a file or standard
--    input) and Write_Pages / Write_Page (the rendered page tree into
--    --output-dir).  Keeping I/O in one place makes the Result flow of
--    Reader/Renderer unit-testable without a file system (tech spec §7
--    test strategy) and makes the I/O failure mapping to exit code 3
--    reviewable in one file.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Read_Input: reads the WHOLE dump document — Path empty = the pipe
--      recipe standard input, else the dump file (FUNC-MAN-001/003).
--      Returns the raw document text byte-faithfully; NO validation here
--      (malformed documents are the strict reader's K_Invalid_Dump
--      business, REQ-MAN-001).  An unreadable input source is a usage
--      error, Kind K_Usage (§7.2 exit 1).
--    * Write_Pages: creates the output directory if missing (created if
--      missing — §4.7) and writes every Page's Body_Text byte-faithfully
--      (LF-terminated files, §4.1) under the derived Filename.  Success
--      carries the number of files written; the first I/O failure (dir
--      creation failed, unwritable file, disk-full-class) stops the run
--      and returns Kind K_Io (§7.2 exit 3) with the page filename as
--      Error path.
--    * Write_Page: the single-file seam used by Write_Pages; "Result per
--      file" granularity (§4.1: the only I/O module, Result-carried
--      failures).
--
--  Design Notes (I/O boundary honesty):
--    * Text is written AS-IS: Renderer output is already a complete page
--      body with a single trailing LF (guaranteed by the selected
--      renderer's Image; man bodies are pure ASCII per REQ-MAN-004,
--      Markdown bodies are UTF-8 per FUNC-MKDN-017); Writer performs no
--      transcoding, no CRLF mapping, no locale interaction — byte-for-byte
--      persistence, which is what the golden contracts require.
--    * Reading the environment (SOURCE_DATE_EPOCH) belongs to main (it
--      feeds Options.Parse as a plain policy input); the wall-clock "today
--      (UTC)" default inside Options.Parse is clock access, not file I/O.
--    * The writer signature keeps no directory state and no hidden files:
--      every operation either fully succeeds or reports a Result failure
--      naming the object it failed on (path in Error.Path).
--
--  Requirements Coverage:
--    * FUNC-MAN-001 — dump-document-only input (stdin pipe recipe / file).
--    * FUNC-MAN-003 — the tool writes man page files to disk.
--    * REQ-MAN-004 — byte-faithful, locale-free persistence of the
--      pure-ASCII pages (single golden set contract).
--    * FUNC-MKDN-001 — dump-document-only input for the Markdown renderer.
--      @relation(FUNC-MKDN-001)
--    * FUNC-MKDN-003 — the tool writes Markdown page files to disk.
--      @relation(FUNC-MKDN-003)
--    * REQ-MKDN-005 — byte-faithful persistence of the UTF-8 Markdown
--      pages (backend-independent single golden set).
--      @relation(REQ-MKDN-005)
--
--  External Effects: File and standard-input access ONLY (§4.1 boundary);
--    no other module reads or writes anything.
--  Thread Safety: Not thread-safe by design (single-threaded tool
--    pipeline); call from one task only.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Strings.Unbounded;
with Aclida.Results;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package Aclida_Docgen.Writer
  with SPARK_Mode => Off
is

   use Aclida_Docgen.Errors;

   ---------------------------------------------------------------------------
   --  Input
   ---------------------------------------------------------------------------

   package Read_Results is new Aclida.Results
     (Success_Type => Ada.Strings.Unbounded.Unbounded_String,
      Error_Type   => Aclida_Docgen.Errors.Error_Record);

   --  Reads the whole dump document byte-faithfully.  Path empty = standard
   --  input (the documented pipe recipe), else the dump file.  No
   --  validation beyond access: JSON/schema strictness is Aclida_Docgen
   --  .Json_Reader's job (REQ-MAN-001).  An unreadable source is a K_Usage
   --  failure (§7.2 exit 1).
   --
   --  @relation(FUNC-MAN-001)
   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MKDN-001)
   function Read_Input (Path : String := "") return Read_Results.Result
   with
     Post => (if Read_Results.Is_Failure (Read_Input'Result)
              then Read_Results.Get_Error (Read_Input'Result).Kind = K_Usage);

   ---------------------------------------------------------------------------
   --  Output
   ---------------------------------------------------------------------------

   package Write_Results is new Aclida.Results
     (Success_Type => Natural,
      Error_Type   => Aclida_Docgen.Errors.Error_Record);

   package Boolean_Results is new Aclida.Results
     (Success_Type => Boolean,
      Error_Type   => Aclida_Docgen.Errors.Error_Record);

   --  Writes one page file: Directory & file separator & Page.Filename.
   --  The file receives Page.Body_Text byte-for-byte (already
   --  LF-terminated, §4.4).  Success True iff the bytes are on disk;
   --  False carries the K_Io failure ("Result per file" granularity).
   --
   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MKDN-003)
   function Write_Page
     (Directory : String;
      Page      : Aclida_Docgen.Renderer.Page) return Boolean_Results.Result
   with
     Post => (if Boolean_Results.Is_Success (Write_Page'Result)
              then Write_Page'Result.Ok_Value);

   --  The page-tree entry point: creates the output directory if missing
   --  (§4.7) and writes every page in order.  Success carries the number
   --  of files written (== Pages length, Post); the first I/O failure is
   --  a K_Io Result (§7.2 exit 3) naming the offending file in the Error
   --  path.
   --
   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MKDN-003)
   --  @relation(REQ-MKDN-005)
   function Write_Pages
     (Tool_Options : Aclida_Docgen.Options.Tool_Options;
      Pages        : Aclida_Docgen.Renderer.Page_Vectors.Vector)
      return Write_Results.Result
   with
     Post => (if Write_Pages'Result.Is_Ok
              then Write_Pages'Result.Ok_Value
                = Natural (Aclida_Docgen.Renderer.Page_Vectors.Length (Pages)));

end Aclida_Docgen.Writer;
