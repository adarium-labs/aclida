-------------------------------------------------------------------------------
--  aclida_docgen - Options: the tool's own command-line surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Options
--
--  Purpose:
--    The tool CLI surface of the generic, format-neutral documentation tool
--    aclida-doc: argv parsing, validation, the fully-validated Tool_Options
--    record (including the format selector), and the usage text (tech spec
--    §4.7).  The tool is its own program with its own command-line surface
--    (REQ-MAN-003 / FUNC-MAN-003 / FUNC-MKDN-003); validation happens
--    strictly here so downstream modules (Reader, Renderer, Writer) only ever
--    see a validated configuration.
--
--  Crate Note (tool crate, dogfooding the CLI library):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  Since ADR-0028 the crate compiles against the
--    Aclida CLI library itself (dogfooding): the argv token walk, typed
--    option binding and --help diagnostics are the framework's; the EDITOR
--    rules still live here as post-dispatch Result rules.  The
--    one-directional arrow (docgen -> cli, never cli -> docgen) is
--    enforced by scripts/check_no_coupling.sh (tech spec §10.5).
--    Sibling modules: Errors, Model, Unicode, Json_Reader, Writer,
--    Filename, Renderer, Roff_Escape, Roff, Man_Renderer,
--    Markdown_Escape, Markdown, Markdown_Renderer, Command.
--
--  Responsibilities:
--    * Output_Format: the --format selector (Format_Man default,
--      Format_Markdown opt-in; REQ-MKDN-006) and its usage spelling.
--    * Section_Number: the 1..9 man-section subtype, default 1
--      (FUNC-MAN-009).
--    * Tool_Options: output dir (required), input file or stdin, separator
--      (default "-"), .TH overrides (title/source/manual), the fully
--      resolved date, caller SEE ALSO extras (deduped by name+section),
--      optional-section suppressions, --verbose, --help (§4.7).
--    * Parse: strict argv validation per §4.7 — unknown flags/positionals
--      are usage errors; an unknown --format value is a usage error; the
--      man-only flags (--section, --title/--source/--manual, --see-also,
--      --no-section) are rejected as usage errors under --format markdown;
--      separator = 1..4 printable-ASCII chars excluding '/' '.' '\' ' ' and
--      controls; --date matches YYYY-MM-DD; --see-also parses non-empty name
--      + "(S)".  SOURCE_DATE_EPOCH parse failure is likewise a usage error
--      (§4.5 determinism contract).
--    * Usage_Text: the --help body (exit 0 path).
--
--  Deferred by design (tech spec §4.7 — architecture hooks stay):
--    * FUNC-MAN-027 (mdoc(7)): NO placeholder flag; the Roff/future-Mdoc
--      package boundary is the seam.  @relation(FUNC-MAN-027)
--    * FUNC-MAN-022 (section injection): deferred; the Tool_Options record
--      shape leaves room for a future --inject-section sketch.
--      @relation(FUNC-MAN-022)
--    * FUNC-MAN-023 (reordering): only suppression is implemented
--      (--no-section); reordering is a future permutation of Man_Renderer's
--      fixed Section_Order table.
--    * Markdown definition-list mode: the pre-pivot Format_Markdown (list)
--      vs Format_Markdown_Tables (table) resolves to a single table mode
--      (FUNC-MKDN-008); a future --markdown-style is an additive renderer
--      enum, not a redesign.  No placeholder flag today.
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
--    * FUNC-MKDN-003 — one binary with a format selector (REQ-MKDN-006);
--      Markdown is strictly opt-in via --format markdown.
--      @relation(FUNC-MKDN-003)
--    * REQ-MKDN-001 — the shared option/exit-code surface for all formats.
--      @relation(REQ-MKDN-001)
--    * REQ-MKDN-006 — format-selection surface; unknown values and
--      man-only flags under Markdown are usage errors (exit 1).
--      @relation(REQ-MKDN-006)
--
--  External Effects: None — Parse receives the SOURCE_DATE_EPOCH policy
--    input from the caller (main reads the environment); resolving the
--    "today (UTC)" date default inside Parse reads the wall clock only
--    (Ada.Calendar), never files or streams (those belong to Writer).
--  Thread Safety: Not thread-safe — Parse/Usage_Text drive the single
--    current-run state of Aclida_Docgen.Command; Tool_Options is a value
--    type.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida.Results;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Defaults;

package Aclida_Docgen.Options
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Output format selector (REQ-MKDN-006)
   ---------------------------------------------------------------------------

   --  The renderer format selected by --format (ADR-0025), re-exported from
   --  its cycle-free home Aclida_Docgen.Defaults (the dogfooding command
   --  surface instantiates the framework enumeration factory over it).  The
   --  enumeration literals Format_Man / Format_Markdown are re-exported as
   --  constants because a subtype does not carry its base type's literals
   --  into scope.  The default is Format_Man: with no selector, aclida-doc
   --  is behaviourally the former aclida-man, so the Markdown renderer is
   --  strictly opt-in.
   subtype Output_Format is Aclida_Docgen.Defaults.Output_Format;

   Format_Man      : constant Output_Format := Aclida_Docgen.Defaults.Format_Man;
   Format_Markdown : constant Output_Format := Aclida_Docgen.Defaults.Format_Markdown;

   Default_Format : constant Output_Format := Aclida_Docgen.Defaults.Default_Format;

   --  The --format value spelling ("man" / "markdown"), used by the usage
   --  text and diagnostics.
   --
   --  @relation(REQ-MKDN-006)
   function Format_Image (Format : Output_Format) return String;

   ---------------------------------------------------------------------------
   --  Section number (FUNC-MAN-009)
   ---------------------------------------------------------------------------

   --  Man section, constrained to the standard Unix range 1..9 (ADR-0009
   --  style type-level domain), re-exported from Aclida_Docgen.Defaults.
   --  Platform-specific extended sections ("3pm", "3tcl", ...) are
   --  intentionally out of scope.
   subtype Section_Number is Aclida_Docgen.Defaults.Section_Number;

   Default_Section : constant Section_Number := Aclida_Docgen.Defaults.Default_Section;

   --  Default filename/reference separator (FUNC-MAN-011), re-exported from
   --  Aclida_Docgen.Defaults.  Shared by both formats: the shared
   --  Filename.Page_Name derives Markdown filenames with it too (tech spec
   --  §4.7).
   Default_Separator : constant String := Aclida_Docgen.Defaults.Default_Separator;

   ---------------------------------------------------------------------------
   --  Optional-section suppression (FUNC-MAN-023)
   ---------------------------------------------------------------------------

   --  The suppressible OPTIONAL man sections.  Mandatory sections (NAME,
   --  SYNOPSIS, DESCRIPTION, OPTIONS) are not listed here: passing one of
   --  their names to --no-section is a usage error (FUNC-MAN-023).
   --  The --no-section spelling of each is the heading with "_" for the
   --  space (ENVIRONMENT, EXIT_STATUS, SEE_ALSO, ...).  The documentation
   --  facts sections (ADR-0035, REQ-MAN-017): FILES, STANDARDS, HISTORY,
   --  BUGS, CUSTOM_SECTIONS (every custom section of the page at once) and
   --  COPYRIGHT; the contact belongs to AUTHORS.
   type Optional_Section is
     (Sec_Environment,
      Sec_Examples,
      Sec_Exit_Status,
      Sec_See_Also,
      Sec_Authors,
      Sec_Subcommands,
      Sec_Constraints,
      Sec_Shortcuts,
      Sec_Notes,
      Sec_Metadata,
      Sec_Files,
      Sec_Standards,
      Sec_History,
      Sec_Bugs,
      Sec_Custom_Sections,
      Sec_Copyright);

   type Section_Suppressions is array (Optional_Section) of Boolean;

   Nothing_Suppressed : constant Section_Suppressions := [others => False];

   ---------------------------------------------------------------------------
   --  Caller-supplied SEE ALSO entries (FUNC-MAN-019)
   ---------------------------------------------------------------------------

   --  One SEE ALSO entry: page name + section.  --see-also NAME(S) accepts
   --  a non-empty name and an explicit "(S)" section; an omitted section
   --  binds to the tool's final --section value (end-of-parse resolution,
   --  not first-encounter — the --section flag may follow --see-also).
   --  Man-only: rejected under --format markdown.  Bound_To_Run_Section is
   --  True for a bare NAME when --section was not given: the man renderer
   --  then binds it to the run's effective section (the dump's
   --  x-aclida-man.section when declared, ADR-0035); Section holds the
   --  default meanwhile.
   type Page_Reference is record
      Name                 : Ada.Strings.Unbounded.Unbounded_String;
      Section              : Section_Number := Default_Section;
      Bound_To_Run_Section : Boolean := False;
   end record;

   package Page_Reference_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Page_Reference);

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
      --  "myapp __dump-registry | aclida-doc"), else a dump file path.
      Input_Path : Ada.Strings.Unbounded.Unbounded_String;

      --  Renderer format (REQ-MKDN-006, ADR-0025).  Default Format_Man.
      Format : Output_Format := Default_Format;

      --  Man section for every page and every cross-reference emitted in
      --  the same run (FUNC-MAN-009's same-run rule).  Man-only: a
      --  non-default value under Format_Markdown is rejected at parse time.
      Section : Section_Number := Default_Section;

      --  True when --section was given on the command line.  Precedence of
      --  the run's section (ADR-0035, REQ-MAN-017): an explicit --section,
      --  else the dump's info.x-aclida-man.section, else Section (the
      --  default 1).
      Section_Given : Boolean := False;

      --  Filename + cross-reference separator (FUNC-MAN-011/021): 1..4
      --  printable-ASCII characters, none of '/' '.' '\' ' ' and no
      --  control characters (validated by Is_Well_Formed_Separator).
      --  Shared by both formats.
      Separator : Ada.Strings.Unbounded.Unbounded_String :=
        Ada.Strings.Unbounded.To_Unbounded_String (Default_Separator);

      --  .TH overrides (FUNC-MAN-012, §4.5); empty = not given.  Each
      --  overrides the dump's info.x-aclida-man member, which overrides the
      --  derived default (ADR-0035, REQ-MAN-017):
      --  title  — root page only (subcommand titles remain upper-cased
      --           qualified page names);
      --  source — default "<info.title>[ <info.version>]";
      --  manual — default "<info.title>".
      --  Man-only: rejected under --format markdown.
      Title_Override  : Ada.Strings.Unbounded.Unbounded_String;
      Source_Override : Ada.Strings.Unbounded.Unbounded_String;
      Manual_Override : Ada.Strings.Unbounded.Unbounded_String;

      --  Fully resolved .TH date "YYYY-MM-DD" (FUNC-MAN-012, §4.5):
      --  --date > SOURCE_DATE_EPOCH (seconds, UTC, invalid = usage error,
      --  because a silent fallback would break reproducibility) > today
      --  (UTC).  Never empty after a successful Parse.  Accepted under
      --  Markdown but has no output effect (Markdown carries no date,
      --  FUNC-MKDN-018).
      Resolved_Date : Ada.Strings.Unbounded.Unbounded_String;

      --  Caller-supplied SEE ALSO entries in argument order, deduplicated
      --  by name+section at parse time (gate assumption, §8, Open Question
      --  1 — idempotent invocations).  The man renderer dedupes further
      --  against auto-derived entries and sorts alphabetically.  Man-only:
      --  rejected under --format markdown.
      See_Also_Extras : Page_Reference_Vectors.Vector;

      --  Optional man sections suppressed for this run (FUNC-MAN-023).
      --  Man-only: rejected under --format markdown.
      Suppress_Section : Section_Suppressions := Nothing_Suppressed;

      --  --verbose: surface unknown-member / tolerated-content warnings
      --  gathered by the reader (§3.5, §4.7).
      Verbose : Boolean := False;

      --  --help: Parse returns Success with True here (and no other field
      --  guaranteed); the caller prints Usage_Text and exits 0.
      Help_Requested : Boolean := False;

      --  Framework early exit (-h, --version/-V, the help / version /
      --  completion subcommands): the framework has ALREADY written its
      --  output; Parse returns Success with True here (and no other field
      --  guaranteed); the caller prints nothing and exits 0.
      Early_Exit : Boolean := False;
   end record;

   --  argv image: one element per argument, without the program name (the
   --  caller strips argv(0) — test-friendly seam, tech spec §10.2).
   type Argument_Array is array (Positive range <>) of Ada.Strings.Unbounded.Unbounded_String;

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

   package Options_Results is new
     Aclida.Results (Success_Type => Tool_Options, Error_Type => Aclida_Docgen.Errors.Error_Record);

   --  Parses and validates the argument list per §4.7.  On --help the
   --  result is Success with Help_Requested = True (usage errors are NOT
   --  checked further — help always wins, exit 0).  When the framework
   --  itself completes the run early (-h, --version, help / version /
   --  completion subcommands) the result is Success with Early_Exit = True
   --  (output already written, exit 0).  Any argument that is not valid
   --  UTF-8 is a usage error.  Every other unknown or
   --  invalid element is a Failure whose Error_Record carries Kind
   --  K_Usage.  This includes an unknown --format value and any man-only
   --  flag under --format markdown (REQ-MKDN-006).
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
   --  @relation(FUNC-MKDN-003)
   --  @relation(REQ-MKDN-006)
   function Parse (Arguments : Argument_Array; Source_Date_Epoch : String := "") return Options_Results.Result
   with
     Post =>
       (if Options_Results.Is_Success (Parse'Result)
          and then not Options_Results.Get_Value (Parse'Result).Help_Requested
          and then not Options_Results.Get_Value (Parse'Result).Early_Exit
        then
          Ada.Strings.Unbounded.Length (Options_Results.Get_Value (Parse'Result).Output_Directory) > 0
          and then Is_Well_Formed_Separator
                     (Ada.Strings.Unbounded.To_String (Options_Results.Get_Value (Parse'Result).Separator))
          and then Is_Well_Formed_Date
                     (Ada.Strings.Unbounded.To_String (Options_Results.Get_Value (Parse'Result).Resolved_Date)));

   ---------------------------------------------------------------------------
   --  Usage text
   ---------------------------------------------------------------------------

   --  The full --help / usage body (§4.7 block, with build-agnostic
   --  constants): the shared options, the --format selector, and the
   --  man-only flags with their rejection note.  Pure ASCII; a single
   --  trailing LF.
   --
   --  @relation(FUNC-MAN-003)
   --  @relation(REQ-MKDN-006)
   function Usage_Text return String;

   --  Report a failure of the tool on standard error as a framework
   --  diagnostic (ADR-0030): "error: <message>", the file or dump path as a
   --  note.  An empty message is skipped: the framework already printed its
   --  own diagnostic for it.
   procedure Report_Error (E : Aclida_Docgen.Errors.Error_Record);

   --  Report a warning of the tool ("warning: <message>").
   procedure Report_Warning (Message : String);

end Aclida_Docgen.Options;
