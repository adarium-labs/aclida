-------------------------------------------------------------------------------
--  aclida_man - Options: the tool's own command-line surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Man.Options
--
--  Purpose:
--    The tool CLI surface of the external, schema-only man(7) renderer
--    aclida-man: argv parsing, validation, the fully-validated Tool_Options
--    record, and the usage text (tech spec §4.7).  The tool is its own
--    program with its own command-line surface (REQ-MAN-003 / FUNC-MAN-003);
--    validation happens strictly here so downstream modules (Reader,
--    Renderer, Writer) only ever see a validated configuration.
--
--  Crate Note (there is no root package Aclida_Man):
--    The library-level unit Aclida_Man IS the main procedure
--    (src/aclida_man.adb; exec-crate precedent, tech spec §4.1), so no
--    aclida_man.ads exists; every child package carries this crate note.
--    The crate MUST NOT compile against any Aclida CLI.* unit (REQ-MAN-002);
--    only libs/common's Aclida.Results is used.  Sibling modules: Errors,
--    Json_Reader, Model, Roff_Escape, Roff, Renderer, Filename, Writer.
--
--  Responsibilities:
--    * Section_Number: the 1..9 man-section subtype, default 1
--      (FUNC-MAN-009).
--    * Tool_Options: output dir (required), input file or stdin, separator
--      (default "-"), .TH overrides (title/source/manual), the fully
--      resolved date, caller SEE ALSO extras (deduped by name+section),
--      optional-section suppressions, --verbose, --help (§4.7).
--    * Parse: strict argv validation per §4.7 — unknown flags/positionals
--      are usage errors; separator = 1..4 printable-ASCII chars excluding
--      '/' '.' '\' ' ' and controls; --date matches YYYY-MM-DD;
--      --see-also parses non-empty name + "(S)".  SOURCE_DATE_EPOCH parse
--      failure is likewise a usage error (§4.5 determinism contract).
--    * Usage_Text: the --help body (exit 0 path).
--
--  Deferred by design (tech spec §4.7 — architecture hooks stay):
--    * FUNC-MAN-027 (mdoc(7)): NO placeholder flag; the Roff/future-Mdoc
--      package boundary is the seam.  @relation(FUNC-MAN-027)
--    * FUNC-MAN-022 (section injection): deferred; the Tool_Options record
--      shape leaves room for a future --inject-section sketch.
--      @relation(FUNC-MAN-022)
--    * FUNC-MAN-023 (reordering): only suppression is implemented
--      (--no-section); reordering is a future permutation of Renderer's
--      fixed Section_Order table.
--
--  Requirements Coverage:
--    * FUNC-MAN-003 — standalone tool surface (flags, usage text).
--    * FUNC-MAN-009 — --section, 1..9 subtype, default 1.
--    * FUNC-MAN-011 / FUNC-MAN-021 — --separator, default "-", validation.
--    * FUNC-MAN-012 — --title / --source / --manual / --date +
--      SOURCE_DATE_EPOCH policy input.
--    * FUNC-MAN-019 — --see-also extras (repeatable, name+section).
--    * FUNC-MAN-023 — --no-section suppressions (mandatory sections
--      rejected at parse time).
--
--  External Effects: None — Parse receives the SOURCE_DATE_EPOCH policy
--    input from the caller (main reads the environment); resolving the
--    "today (UTC)" date default inside Parse reads the wall clock only
--    (Ada.Calendar), never files or streams (those belong to Writer).
--  Thread Safety: Parse/Usage_Text are pure; Tool_Options is a value type.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida.Results;
with Aclida_Man.Errors;

package Aclida_Man.Options
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Section number (FUNC-MAN-009)
   ---------------------------------------------------------------------------

   --  Man section, constrained to the standard Unix range 1..9 (ADR-0009
   --  style type-level domain).  Platform-specific extended sections
   --  ("3pm", "3tcl", ...) are intentionally out of scope.
   subtype Section_Number is Integer range 1 .. 9;

   Default_Section : constant Section_Number := 1;

   --  Default filename/reference separator (FUNC-MAN-011).
   Default_Separator : constant String := "-";

   ---------------------------------------------------------------------------
   --  Optional-section suppression (FUNC-MAN-023)
   ---------------------------------------------------------------------------

   --  The suppressible OPTIONAL sections.  Mandatory sections (NAME,
   --  SYNOPSIS, DESCRIPTION, OPTIONS) are not listed here: passing one of
   --  their names to --no-section is a usage error (FUNC-MAN-023).
   type Optional_Section is
     (Sec_Environment,
      Sec_Examples,
      Sec_Exit_Status,
      Sec_See_Also,
      Sec_Authors,
      Sec_Subcommands);

   type Section_Suppressions is array (Optional_Section) of Boolean;

   Nothing_Suppressed : constant Section_Suppressions := [others => False];

   ---------------------------------------------------------------------------
   --  Caller-supplied SEE ALSO entries (FUNC-MAN-019)
   ---------------------------------------------------------------------------

   --  One SEE ALSO entry: page name + section.  --see-also NAME(S) accepts
   --  a non-empty name and an explicit "(S)" section; an omitted section
   --  binds to the tool's final --section value (end-of-parse resolution,
   --  not first-encounter — the --section flag may follow --see-also).
   type Page_Reference is record
      Name    : Ada.Strings.Unbounded.Unbounded_String;
      Section : Section_Number := Default_Section;
   end record;

   package Page_Reference_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Page_Reference);

   ---------------------------------------------------------------------------
   --  Tool options (tech spec §4.7)
   ---------------------------------------------------------------------------

   --  Fully validated tool configuration.  After a successful Parse with
   --  Help_Requested = False, every field satisfies the contracts stated
   --  here (Post of Parse); before that, the zero/derived defaults below
   --  are only the documented initialisation state.
   type Tool_Options is record
      --  Target directory for the generated pages.  REQUIRED (non-empty);
      --  created if missing at write time (§4.7).
      Output_Directory : Ada.Strings.Unbounded.Unbounded_String;

      --  Dump source: empty = standard input (the pipe recipe
      --  "myapp __dump-registry | aclida-man"), else a dump file path.
      Input_Path : Ada.Strings.Unbounded.Unbounded_String;

      --  Man section for every page and every cross-reference emitted in
      --  the same run (FUNC-MAN-009's same-run rule).
      Section : Section_Number := Default_Section;

      --  Filename + cross-reference separator (FUNC-MAN-011/021): 1..4
      --  printable-ASCII characters, none of '/' '.' '\' ' ' and no
      --  control characters (validated by Is_Well_Formed_Separator).
      Separator : Ada.Strings.Unbounded.Unbounded_String :=
        Ada.Strings.Unbounded.To_Unbounded_String (Default_Separator);

      --  .TH overrides (FUNC-MAN-012, §4.5); empty = derived default:
      --  title  — root page only override (subcommand titles remain
      --           upper-cased qualified page names);
      --  source — default "<info.title>[ <info.version>]";
      --  manual — default "<info.title>".
      Title_Override  : Ada.Strings.Unbounded.Unbounded_String;
      Source_Override : Ada.Strings.Unbounded.Unbounded_String;
      Manual_Override : Ada.Strings.Unbounded.Unbounded_String;

      --  Fully resolved .TH date "YYYY-MM-DD" (FUNC-MAN-012, §4.5):
      --  --date > SOURCE_DATE_EPOCH (seconds, UTC, invalid = usage error,
      --  because a silent fallback would break reproducibility) > today
      --  (UTC).  Never empty after a successful Parse.
      Resolved_Date : Ada.Strings.Unbounded.Unbounded_String;

      --  Caller-supplied SEE ALSO entries in argument order, deduplicated
      --  by name+section at parse time (gate assumption, §8, Open Question
      --  1 — idempotent invocations).  The renderer dedupes further against
      --  auto-derived entries and sorts alphabetically.
      See_Also_Extras : Page_Reference_Vectors.Vector;

      --  Optional sections suppressed for this run (FUNC-MAN-023).
      Suppress_Section : Section_Suppressions := Nothing_Suppressed;

      --  --verbose: surface unknown-member / tolerated-content warnings
      --  gathered by the reader (§3.5, §4.7).
      Verbose : Boolean := False;

      --  --help: Parse returns Success with True here (and no other field
      --  guaranteed); the caller prints Usage_Text and exits 0.
      Help_Requested : Boolean := False;
   end record;

   --  argv image: one element per argument, without the program name (the
   --  caller strips argv(0) — test-friendly seam, tech spec §10.2).
   type Argument_Array is array (Positive range <>) of
     Ada.Strings.Unbounded.Unbounded_String;

   ---------------------------------------------------------------------------
   --  Validation helpers (unit-test seams, tech spec §10.2)
   ---------------------------------------------------------------------------

   --  True when Separator satisfies the §4.7 charset: 1..4 characters, each
   --  in 0x21..0x7E, excluding '/' '.' '\' and ' '.
   --
   --  @relation(FUNC-MAN-021)
   function Is_Well_Formed_Separator (Separator : String) return Boolean;

   --  True when Image is a structurally valid "YYYY-MM-DD" date: length 10,
   --  digits at the right positions, month 01..12, day 01..31 (structural
   --  shape check; calendar-exactness is enforced only for the
   --  SOURCE_DATE_EPOCH conversion path, §4.5).
   --
   --  @relation(FUNC-MAN-012)
   function Is_Well_Formed_Date (Image : String) return Boolean;

   ---------------------------------------------------------------------------
   --  Parse
   ---------------------------------------------------------------------------

   package Options_Results is new Aclida.Results
     (Success_Type => Tool_Options,
      Error_Type   => Aclida_Man.Errors.Error_Record);

   --  Parses and validates the argument list per §4.7.  On --help the
   --  result is Success with Help_Requested = True (usage errors are NOT
   --  checked further — help always wins, exit 0).  Every other unknown or
   --  invalid element is a Failure whose Error_Record carries Kind
   --  K_Usage.
   --
   --  Source_Date_Epoch is the SOURCE_DATE_EPOCH policy INPUT (seconds
   --  since the epoch, or empty when unset).  The caller (main) reads the
   --  environment and passes it in; an invalid value is a usage error per
   --  §4.5 (reproducibility contract).
   --
   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-012)
   --  @relation(FUNC-MAN-019)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-023)
   function Parse
     (Arguments        : Argument_Array;
      Source_Date_Epoch : String := "") return Options_Results.Result
   with
     Post =>
       (if Options_Results.Is_Success (Parse'Result)
          and then not Options_Results.Get_Value (Parse'Result).Help_Requested
        then Ada.Strings.Unbounded.Length
               (Options_Results.Get_Value (Parse'Result).Output_Directory) > 0
             and then Is_Well_Formed_Separator
               (Ada.Strings.Unbounded.To_String
                  (Options_Results.Get_Value (Parse'Result).Separator))
             and then Is_Well_Formed_Date
               (Ada.Strings.Unbounded.To_String
                  (Options_Results.Get_Value (Parse'Result).Resolved_Date)));

   ---------------------------------------------------------------------------
   --  Usage text
   ---------------------------------------------------------------------------

   --  The full --help / usage body (§4.7 block, with build-agnostic
   --  constants).  Pure ASCII; a single trailing LF.
   --
   --  @relation(FUNC-MAN-003)
   function Usage_Text return String;

end Aclida_Man.Options;
