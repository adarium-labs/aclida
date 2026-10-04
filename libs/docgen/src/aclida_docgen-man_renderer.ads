-------------------------------------------------------------------------------
--  aclida_docgen - Man_Renderer: per-command man page assembly
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Man_Renderer
--
--  Purpose:
--    The man(7) format renderer of the generic documentation tool (formerly
--    Aclida_Docgen.Renderer, renamed per ADR-0025): Model + Tool_Options ->
--    page set (tech spec §1.1, §4.3).  Render_Man_Tree walks the command tree
--    depth-first in REGISTRATION order and emits ONE page per non-hidden
--    command (FUNC-MAN-004); each page assembles its sections in the fixed
--    documented order below, on top of the Roff macro layer.  The shared
--    dispatcher Aclida_Docgen.Renderer selects this renderer for
--    Format_Man and owns the shared Page/Page_Vectors/Render_Results types.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Page assembly order (FUNC-MAN-008 + §4.3 fixed layout, ¶ =
--      conditional on facet presence):
--
--        .banner | .TH | .SH NAME | .SH SYNOPSIS | .SH DESCRIPTION
--        | [.SH OPTIONS (+ .SS category groups)]¶                (visible
--          own options, dump order; first-encounter category grouping)
--        | [.SH OPTIONS INHERITED FROM PARENT COMMANDS]¶         (§4.3)
--        | [.SH ARGUMENTS (+ .SS category groups)]¶
--        | [.SH CONSTRAINTS]¶ (REQ-MAN-012) | [.SH SUBCOMMANDS]¶
--        | [.SH SHORTCUTS]¶ (root only, REQ-MAN-015)
--        | [.SH ENVIRONMENT (+ .SS category groups)]¶ | [.SH FILES]¶
--        | [.SH EXAMPLES]¶ | [.SH EXIT STATUS]¶ | [.SH STANDARDS]¶
--        | [.SH HISTORY]¶ | [.SH NOTES]¶ (root only, REQ-MAN-015)
--        | [.SH BUGS]¶ | [.SH <CUSTOM TITLE>]¶... (REQ-MAN-017)
--        | [.SH METADATA]¶ (root only, REQ-MAN-015)
--        | [.SH AUTHORS]¶ (root page only; the contact closes it)
--        | [.SH COPYRIGHT]¶ (root page only, the license, REQ-MAN-017)
--        | [.SH SEE ALSO]¶  (last; man-pages(7) canonical order)
--
--      Sections whose facets are absent are omitted entirely — no empty
--      heads.  The four mandatory sections always appear and never move
--      (FUNC-MAN-008).
--    * Section_Order fixed table + suppression set (FUNC-MAN-023 seam):
--      suppression of an optional section is a Tool_Options decision; a
--      future --section-order becomes a permutation OF this table, not a
--      redesign.
--    * Heading_Image: the single place English headings originate
--      (FUNC-MAN-024 seam — a future locale parameter swaps this one
--      lookup, picocli resource-bundle precedent).
--    * NAME (FUNC-MAN-005): "<page name> \- <description>", root
--      description falls back to info.title; the NAME line is never empty
--      (makewhatis/whatis indexing).
--    * SYNOPSIS (FUNC-MAN-006): page-name token; [\fICOMMAND\fR] when
--      non-hidden subcommands exist; [\fIOPTIONS\fR] when any visible
--      option exists and the mode is not direct; positional placeholders
--      with bracket/ellipsis conventions (§4.3).
--    * DESCRIPTION (FUNC-MAN-007): longDescription preferred, else
--      description; deprecated commands append "[deprecated]" or
--      "Deprecated: <message>".
--    * OPTIONS (FUNC-MAN-008): .TP per visible own option, dump order;
--      bold head long+short comma-joined, value holder adds \fIVALUE\fR
--      (+/... when variadic); fixed annotation order [required; default:
--      <x>; env: <NAME>; sensitive value; deprecated], then the
--      "Deprecated: <msg>" paragraph; .SS "<name>" before each
--      first-encounter category group (uncategorised group unheaded).
--    * OPTIONS INHERITED FROM PARENT COMMANDS (FUNC-MAN-026): derived from
--      the dump tree ONLY (Model.Chain_Of, nearest-ancestor-first
--      collection, name-dedup nearest wins, page's own option names
--      dropped) — NOT from any help renderer (REQ-MAN-002 schema-only
--      rule); flat list, same .TP formatting, after local OPTIONS.
--    * SUBCOMMANDS (FUNC-MAN-010, gate layout): per non-hidden child,
--      registration order: .TP / .BR <child page name> (§) / description /
--      "Aliases: a, b" text line.  A child is referenced HERE, never in
--      SEE ALSO (no duplication gate rule); alias names stay plain text
--      (no alias pages are generated — no dangling references).
--    * ENVIRONMENT (FUNC-MAN-016 + REQ-MAN-007): entries for the EFFECTIVE
--      option set (own first, then ancestor chain, encounter order) with
--      names VERBATIM from x-aclida-env — never re-derived, re-cased, or
--      re-prefixed — plus " Empty values allowed." when allow-empty holds;
--      x-aclida-envNames entries not covered by any option append as
--      verbatim bare-name entries; sensitive options document names like
--      any other (value redaction is runtime, not documentation).
--    * EXAMPLES (FUNC-MAN-017): each entry verbatim in a fixed-width block
--      (.RS 4 / .nf / escaped lines / .fi / .RE).  Dormant until a producer
--      emits the facet (tech spec §8, R4) — fully specified regardless.
--    * EXIT STATUS (FUNC-MAN-018 + REQ-MAN-008): .TP + bold code +
--      description, declaration order; omitted whole when exitCodes is
--      absent (facts only, no invented defaults).
--    * AUTHORS (FUNC-MAN-020 + REQ-IRJSON-011): root page ONLY, one
--      .PP-separated entry per author string in registration order.
--    * SEE ALSO (FUNC-MAN-019 + REQ-MAN-008 + gate layout): comma-
--      separated .BR list, alphabetically sorted (byte-wise, stable
--      tiebreak); contents = parent page ref + all non-hidden SIBLING
--      refs (excluding self) + the page's x-aclida-see-also entries +
--      caller --see-also extras (deduped by name+section against the auto
--      set); child refs never appear here.  A bare --see-also NAME binds
--      to the run's section; a dump entry without a section (section 0) or
--      one the page-reference parser rejects is a bare bold name without a
--      section, distinct from any NAME(S) (REQ-MAN-017).
--    * Documentation facts (REQ-MAN-017, ADR-0035), on the page of the
--      command that declares them: FILES (.TP, the path in italic, the
--      description as body), STANDARDS (one paragraph per entry), HISTORY
--      and BUGS (the paragraph model), the custom sections (heading =
--      Custom_Heading_Image); root page only: the contact as the last
--      AUTHORS paragraph ("Contact: <name> <email>, <url>"), COPYRIGHT (the
--      license: "License: <name> (<identifier>), <url>").  .TH precedence:
--      --section/--title/--source/--manual > info.x-aclida-man > derived.
--    * CONSTRAINTS (REQ-MAN-012): one .IP bullet per root-scoped constraint
--      that the page's scope shows (the root page: all; another page: those
--      that reference one of its command's arguments; a constraint naming a
--      hidden argument is shown nowhere), the English sentence of the shared
--      format-neutral Aclida_Docgen.Constraints with bold references and
--      italic literals.
--    * Typed values (REQ-MAN-013) and entry parity (REQ-MAN-014): the
--      enumeration values block replaces the Allowed token when per-value
--      details exist; positionals and standalone environment entries carry
--      the option tail (required, kind, default, Allowed / block,
--      case-insensitive, env / sensitive, deprecated, presence-mode) and
--      are grouped by category.
--    * Root page only (REQ-MAN-015): the value-precedence paragraph ends the
--      DESCRIPTION; SHORTCUTS, NOTES (the epilogue) and METADATA.
--    * Topic pages (REQ-MAN-006): parsingMode "topic" commands render
--      through the SAME pipeline (first-class pages; deliberate cobra
--      divergence) — facts-driven effects fall out with no special-casing.
--    * Determinism (FUNC-MAN-015, §4.2): registration/dump order
--      everywhere; the only sorting is SEE ALSO's explicit alphabetical
--      step; no wall clock, locale, process identity, or unordered
--      containers.  Two runs over the same dump + options are
--      byte-identical.
--    * Filename collision detection: two distinct commands deriving the
--      same Page_Filename are a Failure (Kind K_Invalid_Dump; §7.2 exit 2).
--
--  Requirements Coverage:
--    * REQ-MAN-012, 013, 014, 015, 017 (@relation(REQ-MAN-012)
--      @relation(REQ-MAN-013) @relation(REQ-MAN-014) @relation(REQ-MAN-015)
--      @relation(REQ-MAN-017))
--    * FUNC-MAN-004, 005, 006, 007, 008, 010, 015, 016, 017, 018, 019,
--      020, 026 — pages, sections, cross-references, determinism,
--      condensation above.
--    * FUNC-MAN-023 / FUNC-MAN-024 — Section_Order + Heading_Image seams.
--    * REQ-MAN-004 — pure-ASCII output (Post of Render_Man_Tree).
--    * REQ-MAN-007 — verbatim env names (never re-derived).
--    * REQ-MAN-008 — EXIT STATUS / SEE ALSO render document facts only;
--      no invented entries.
--    * REQ-MKDN-001 — sibling renderer over the one shared schema core.
--      @relation(REQ-MKDN-001)
--
--  External Effects: None (pure derivation; file I/O belongs to Writer).
--  Thread Safety: Pure functions over immutable model data.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Strings.Unbounded;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;
with Aclida_Docgen.Roff_Escape;

package Aclida_Docgen.Man_Renderer
  with SPARK_Mode => Off
is

   use Aclida_Docgen.Model;

   ---------------------------------------------------------------------------
   --  Section catalogue (FUNC-MAN-023 / FUNC-MAN-024 seams)
   ---------------------------------------------------------------------------

   --  All section kinds a page can carry, in DECLARATION order = the fixed
   --  assembly order of §4.3.  The first four are mandatory and never
   --  move or disappear (FUNC-MAN-008/023).
   --  H_Custom_Sections stands for every custom section of the page
   --  (x-aclida-custom-sections, registration order): each one is headed
   --  by its declared title, upper-cased (ASCII letters) as man-pages(7)
   --  headings are (REQ-MAN-017).
   type Heading_Kind is
     (H_Name,
      H_Synopsis,
      H_Description,
      H_Options,
      H_Options_Inherited,
      H_Arguments,
      H_Constraints,
      H_Subcommands,
      H_Shortcuts,
      H_Environment,
      H_Files,
      H_Examples,
      H_Exit_Status,
      H_Standards,
      H_History,
      H_Notes,
      H_Bugs,
      H_Custom_Sections,
      H_Metadata,
      H_Authors,
      H_Copyright,
      H_See_Also);

   --  Positions 1..22 of the fixed §4.3 assembly order.  The table is the
   --  documented FUNC-MAN-023 seam: a future --section-order option is a
   --  list permutation validated against these positions, not a redesign.
   type Order_Position is range 1 .. 22;

   Section_Order : constant array (Heading_Kind) of Order_Position :=
     [H_Name              => 1,
      H_Synopsis          => 2,
      H_Description       => 3,
      H_Options           => 4,
      H_Options_Inherited => 5,
      H_Arguments         => 6,
      H_Constraints       => 7,
      H_Subcommands       => 8,
      H_Shortcuts         => 9,
      H_Environment       => 10,
      H_Files             => 11,
      H_Examples          => 12,
      H_Exit_Status       => 13,
      H_Standards         => 14,
      H_History           => 15,
      H_Notes             => 16,
      H_Bugs              => 17,
      H_Custom_Sections   => 18,
      H_Metadata          => 19,
      H_Authors           => 20,
      H_Copyright         => 21,
      H_See_Also          => 22];

   --  True for the four mandatory sections (NAME, SYNOPSIS, DESCRIPTION,
   --  OPTIONS): they cannot be suppressed or reordered (FUNC-MAN-023).
   --
   --  @relation(FUNC-MAN-023)
   function Is_Mandatory (Kind : Heading_Kind) return Boolean
   is (Kind in H_Name | H_Synopsis | H_Description | H_Options);

   --  The English heading image of Kind ("NAME", "SYNOPSIS", "OPTIONS
   --  INHERITED FROM PARENT COMMANDS", ...).  THE single origin of
   --  headings (FUNC-MAN-024 seam): a future locale parameter replaces
   --  exactly this lookup.  H_Custom_Sections has no fixed heading (its
   --  sections carry their declared titles): "" .
   --
   --  @relation(FUNC-MAN-024)
   function Heading_Image (Kind : Heading_Kind) return String;

   --  The man heading of a custom section: its declared title with the
   --  ASCII letters a-z upper-cased (man-pages(7) headings are upper case;
   --  other characters, non-ASCII letters included, are kept), then
   --  protected for a .SH argument.  The Markdown renderer keeps the title
   --  as declared.
   --
   --  @relation(REQ-MAN-017)
   function Custom_Heading_Image (Title : String) return String;

   --  The man section of the run (ADR-0035): an explicit --section
   --  (Tool_Options.Section_Given), else the dump's info.x-aclida-man
   --  section when declared, else Tool_Options.Section (default 1).  It
   --  numbers every page, its filename and every same-run cross-reference
   --  (FUNC-MAN-009), and binds the section-less --see-also extras (a
   --  section-less dump reference stays without a section, ADR-0035).
   --
   --  @relation(REQ-MAN-017)
   --  @relation(FUNC-MAN-009)
   function Effective_Section
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Options.Section_Number;

   --  REQ-MAN-004 contract predicate over rendered pages: every filename
   --  and every page body is pure ASCII (printable + LF + HT).
   --
   --  @relation(REQ-MAN-004)
   function Is_Pure_ASCII (Pages : Aclida_Docgen.Renderer.Page_Vectors.Vector) return Boolean
   is (for all Page_It of Pages =>
         Aclida_Docgen.Roff_Escape.Is_Pure_ASCII (Ada.Strings.Unbounded.To_String (Page_It.Filename))
         and then Aclida_Docgen.Roff_Escape.Is_Pure_ASCII (Ada.Strings.Unbounded.To_String (Page_It.Body_Text)));

   ---------------------------------------------------------------------------
   --  Tree rendering
   ---------------------------------------------------------------------------

   --  Renders one man page per non-hidden command (root and every non-hidden
   --  subcommand, FUNC-MAN-004), depth-first in REGISTRATION order,
   --  sections assembled per the fixed §4.3 order and the Tool_Options
   --  suppressions.  Failures:
   --    * output-filename collision (two distinct commands, same derived
   --      Page_Filename) -> Kind K_Invalid_Dump (§7.2 exit 2);
   --    * model invariants the §4.6 contract depends on (e.g. a NAME line
   --      that would come out empty) -> Kind K_Invalid_Dump.
   --  Success carries the pages in depth-first registration order, ready
   --  for Writer.Write_Pages; every page satisfies Is_Pure_ASCII (Post).
   --
   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-005)
   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-007)
   --  @relation(FUNC-MAN-008)
   --  @relation(FUNC-MAN-010)
   --  @relation(FUNC-MAN-015)
   --  @relation(FUNC-MAN-016)
   --  @relation(FUNC-MAN-017)
   --  @relation(FUNC-MAN-018)
   --  @relation(FUNC-MAN-025)
   --  @relation(FUNC-MAN-019)
   --  @relation(FUNC-MAN-020)
   --  @relation(FUNC-MAN-026)
   --  @relation(REQ-MAN-004)
   --  @relation(REQ-MAN-007)
   --  @relation(REQ-MAN-008)
   --  @relation(REQ-MAN-012)
   --  @relation(REQ-MAN-013)
   --  @relation(REQ-MAN-014)
   --  @relation(REQ-MAN-015)
   --  @relation(REQ-MAN-017)
   --  @relation(REQ-MKDN-001)
   function Render_Man_Tree
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Renderer.Render_Results.Result
   with
     Pre  => Document.Root /= null,
     Post =>
       (if Aclida_Docgen.Renderer.Render_Results.Is_Success (Render_Man_Tree'Result)
        then Is_Pure_ASCII (Aclida_Docgen.Renderer.Render_Results.Get_Value (Render_Man_Tree'Result)));

end Aclida_Docgen.Man_Renderer;
