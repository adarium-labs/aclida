-------------------------------------------------------------------------------
--  aclida_docgen - Markdown_Renderer: per-command GFM page assembly
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Markdown_Renderer
--
--  Purpose:
--    The Markdown (GFM/CommonMark) format renderer of the generic
--    documentation tool (MARKDOWN-DOC-GEN, tech spec §4.1-§4.6): Model +
--    Tool_Options -> page set.  Render_Markdown_Tree walks the command tree
--    depth-first in REGISTRATION order and emits ONE Markdown page per
--    non-hidden command (FUNC-MKDN-004), matching the man renderer and
--    cobra's GenMarkdownTree.  The shared dispatcher Aclida_Docgen.Renderer
--    selects this renderer for Format_Markdown and owns the shared
--    Page/Page_Vectors/Render_Results types; the emitted body is UTF-8
--    (FUNC-MKDN-017), unlike the man renderer's pure ASCII.
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown.
--
--  Responsibilities (fixed §4.3 assembly order; ¶ = conditional on facet
--  presence):
--
--      banner | # <H1> | [summary paragraph]¶ | [version paragraph]¶
--      | [authors paragraph]¶
--      | [## Usage] (always)
--      | [## Description]¶
--      | [## Options (+ **category** groups)]¶
--      | [## Options inherited from parent commands]¶
--      | [## Arguments (+ **category** groups)]¶ | [## Constraints]¶
--      | [## Commands (+ **category** groups)]¶ | [## Shortcuts]¶ (root only)
--      | [## Environment (+ **category** groups)]¶ | [## Files]¶
--      | [## Examples]¶ | [## Exit status]¶ | [## Standards]¶ | [## History]¶
--      | [## Notes]¶ (root only) | [## Bugs]¶ | [## <custom title>]¶...
--      | [## Metadata]¶ | [## License]¶ (both root only) | [## See also]¶
--
--    * Documentation facts (REQ-MKDN-013, ADR-0035), on the page of the
--      command that declares them: Files ("- `path`: description"),
--      Standards (one paragraph each), History and Bugs (paragraph model),
--      the custom sections (heading = the title as declared, content through
--      the paragraph model); root page only: "Contact: <name> <email>, <url>"
--      after the Authors line of the header (email and URL as autolinks) and
--      "## License" ("<name> (`<identifier>`), <url>").  The page's
--      x-aclida-see-also entries close "## See also" as code spans, verbatim,
--      in dump order (also on the root page).  x-aclida-man is man-only.
--
--    * Header (FUNC-MKDN-005): H1 = info.title (fallback root command
--      name) on the root page, the qualified command name otherwise; summary
--      paragraph (info.summary, fallback root description); "Version <v>"
--      when info.version is present; "Authors: a, b" when the root
--      x-aclida-authors facet is present.  Absent fields are omitted, never
--      fabricated.
--    * Usage (FUNC-MKDN-006): "## Usage" + a bare fenced code block with the
--      qualified invocation, [COMMAND] when non-hidden subcommands exist,
--      [OPTIONS] when visible options exist and parsingMode is not direct,
--      and positional placeholders (<NAME> required, [NAME] optional, "..."
--      variadic — ASCII ellipsis only).
--    * Description (FUNC-MKDN-007): longDescription preferred, else
--      description, assembled by the §4.4 paragraph model; a deprecated
--      command appends "**Deprecated:** <msg>" (or "**Deprecated.**").
--    * Options (FUNC-MKDN-008): "## Options" + per first-encounter category
--      group a bold "**Name** — description" label and a GFM
--      "| Option | Description |" table; option cell is a code span of the
--      comma-joined spellings plus " <PLACEHOLDER>" ("..." when variadic);
--      description cell is the escaped description plus the fixed annotation
--      tail (required; default: <x>; allowed: <x>; env: <NAME>; sensitive
--      value; deprecated[: <msg>]).  Visible own options only, dump order.
--    * Options inherited (FUNC-MKDN-015): "## Options inherited from parent
--      commands" immediately after Options; derived from the dump tree only
--      (Model.Chain_Of, nearest-ancestor-first, de-duplicated by option name
--      nearest-wins, the page's own option names dropped), flat table.
--    * Arguments (FUNC-MKDN-009): "## Arguments" + "| Argument |
--      Description |", one row per visible positional, dump order; a
--      positional kind/type annotation is emitted only when the dump carries
--      one (none today, §3.2/§8 R4).
--    * Commands (FUNC-MKDN-010): "## Commands" + per category group a table
--      "| Command | Description |"; each row links the child page by
--      relative path with the qualified name in a code span; "(aliases: a,
--      b)" and "(topic)" markers as applicable; grouping uses the child's
--      first x-aclida-categories[] entry (§3.2, §8 R3).
--    * Environment (FUNC-MKDN-012): one "| Variable | Effect |" table,
--      ordering root standalone entities (x-aclida-environments[]), then
--      option-bound effective entries, then uncovered x-aclida-envNames[]
--      roll-ups; names VERBATIM from the dump, never re-derived.
--    * Examples (FUNC-MKDN-017): "## Examples"; per entry a ```shell fenced
--      block followed by its description paragraph.  Dormant until a
--      producer emits examples (§8 R5) — fully specified regardless.
--    * Exit status (FUNC-MKDN-011): "## Exit status" + "| Code | Meaning |",
--      declaration order; omitted whole when exitCodes is absent.
--    * See also (FUNC-MKDN-014): "## See also" + a bullet list of relative
--      links: parent first (when not the root), then non-hidden siblings in
--      registration order; child commands are linked from the Commands table
--      and never repeated here.
--    * Constraints (REQ-MKDN-008): "## Constraints" after Arguments; one list
--      item per root-scoped constraint the page's scope shows (root page: all;
--      other pages: those that reference one of their command's arguments; none
--      that names a hidden entity), "[`id`: ]<sentence>[ (warning)][ Reported
--      as: <message>]", the references and literals in code spans; the sentence
--      comes from the format-neutral Aclida_Docgen.Constraints shared with the
--      man renderer.
--    * Typed values and entry parity (REQ-MKDN-009/010): an enumeration with
--      per-value details gets an "Allowed values for `<name>`:" list after its
--      table instead of the "allowed:" part; positionals and standalone
--      environment entries carry the same consolidated suffix as options
--      (required; kind; default (every value, ", " joined); allowed; case-
--      insensitive; env; sensitive value; deprecated; empty values allowed;
--      presence-mode) and are grouped by category.
--    * Root page only (REQ-MKDN-011): the value-precedence sentence closes the
--      Description; "## Shortcuts" (after Commands), "## Notes" (the epilogue)
--      and "## Metadata" (a Name | Value table), no YAML front matter.
--    * Topic commands (FUNC-MKDN-013): parsingMode "topic" commands are
--      first-class pages through the same pipeline, marked "(topic)" in the
--      parent Commands table.
--    * Conditional omission (FUNC-MKDN-019): a section whose facet is absent
--      is omitted entirely — no empty heading, table, or placeholder; only
--      Usage is unconditional.
--    * Determinism (FUNC-MKDN-018, §4.2): registration/dump order
--      everywhere; no sorting, wall clock, locale, process identity, or
--      unordered containers.  Two runs are byte-identical.
--    * Filename collision detection: two distinct commands deriving the same
--      page filename are a Failure (Kind K_Invalid_Dump; §7.2 exit 2).
--
--  Requirements Coverage:
--    * FUNC-MKDN-001..020 — the Markdown generation contract above.
--    * REQ-MKDN-008..012 — Constraints, typed values, positional and standalone
--      environment entry parity, root page application information and the
--      non-goals (@relation(REQ-MKDN-008) @relation(REQ-MKDN-009)
--      @relation(REQ-MKDN-010) @relation(REQ-MKDN-011) @relation(REQ-MKDN-012)).
--    * REQ-MKDN-013 — the documentation facts (@relation(REQ-MKDN-013)).
--    * REQ-MKDN-001 — sibling renderer over the one shared schema core; no
--      Aclida CLI.* import.
--    * REQ-MKDN-005 — backend-independent single golden set (plain String
--      bytes only; no String_Type/Character_Type at any boundary).
--    * REQ-MKDN-006 — selected by the shared format selector.
--
--  External Effects: None (pure derivation; file I/O belongs to Writer).
--  Thread Safety: Pure functions over immutable model data.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package Aclida_Docgen.Markdown_Renderer
  with SPARK_Mode => Off
is

   use Aclida_Docgen.Model;

   ---------------------------------------------------------------------------
   --  Section catalogue (fixed §4.3 order)
   ---------------------------------------------------------------------------

   --  The H2 section kinds a page can carry, in DECLARATION order = the
   --  fixed assembly order of §4.3.  H1 (the document title) is not a
   --  section; H3+ are reserved seams and are not emitted (§4.3).
   --  H_Custom_Sections stands for every custom section of the page, each
   --  headed by its title as declared (REQ-MKDN-013).
   type Heading_Kind is
     (H_Usage,
      H_Description,
      H_Options,
      H_Options_Inherited,
      H_Arguments,
      H_Constraints,
      H_Commands,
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
      H_License,
      H_See_Also);

   --  Positions 1..20 of the fixed §4.3 assembly order.
   type Order_Position is range 1 .. 20;

   Section_Order : constant array (Heading_Kind) of Order_Position :=
     [H_Usage             => 1,
      H_Description       => 2,
      H_Options           => 3,
      H_Options_Inherited => 4,
      H_Arguments         => 5,
      H_Constraints       => 6,
      H_Commands          => 7,
      H_Shortcuts         => 8,
      H_Environment       => 9,
      H_Files             => 10,
      H_Examples          => 11,
      H_Exit_Status       => 12,
      H_Standards         => 13,
      H_History           => 14,
      H_Notes             => 15,
      H_Bugs              => 16,
      H_Custom_Sections   => 17,
      H_Metadata          => 18,
      H_License           => 19,
      H_See_Also          => 20];

   --  True only for Usage, the single unconditional section (FUNC-MKDN-006);
   --  every other section is omitted when its facet is absent
   --  (FUNC-MKDN-019).
   --
   --  @relation(FUNC-MKDN-019)
   function Is_Mandatory (Kind : Heading_Kind) return Boolean
   is (Kind = H_Usage);

   --  The English H2 heading image of Kind ("Usage", "Description",
   --  "Options inherited from parent commands", "Exit status", ...).  THE
   --  single origin of the section headings (a future locale seam).
   --  H_Custom_Sections has no fixed heading (each custom section carries
   --  its declared title): "".
   --
   --  @relation(FUNC-MKDN-002)
   function Heading_Image (Kind : Heading_Kind) return String;

   ---------------------------------------------------------------------------
   --  Tree rendering
   ---------------------------------------------------------------------------

   --  Renders one Markdown page per non-hidden command (root and every
   --  non-hidden subcommand, FUNC-MKDN-004), depth-first in REGISTRATION
   --  order, sections assembled per the fixed §4.3 order.  Failures:
   --    * output-filename collision (two distinct commands, same derived
   --      page filename) -> Kind K_Invalid_Dump (§7.2 exit 2);
   --    * renderer invariants (e.g. an empty page name) -> Kind
   --      K_Invalid_Dump.
   --  Success carries the pages in depth-first registration order, ready
   --  for Writer.Write_Pages; bodies are UTF-8 with exactly one trailing LF
   --  per page (FUNC-MKDN-017/018).
   --
   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-002)
   --  @relation(FUNC-MKDN-004)
   --  @relation(FUNC-MKDN-005)
   --  @relation(FUNC-MKDN-006)
   --  @relation(FUNC-MKDN-007)
   --  @relation(FUNC-MKDN-008)
   --  @relation(FUNC-MKDN-009)
   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-011)
   --  @relation(FUNC-MKDN-012)
   --  @relation(FUNC-MKDN-013)
   --  @relation(FUNC-MKDN-014)
   --  @relation(FUNC-MKDN-015)
   --  @relation(FUNC-MKDN-016)
   --  @relation(FUNC-MKDN-017)
   --  @relation(FUNC-MKDN-018)
   --  @relation(FUNC-MKDN-019)
   --  @relation(REQ-MKDN-001)
   --  @relation(REQ-MKDN-005)
   --  @relation(REQ-MKDN-006)
   --  @relation(REQ-MKDN-013)
   function Render_Markdown_Tree
     (Document : Aclida_Docgen.Model.Document; Tool_Options : Aclida_Docgen.Options.Tool_Options)
      return Aclida_Docgen.Renderer.Render_Results.Result
   with
     Pre  => Document.Root /= null,
     Post =>
       (if Aclida_Docgen.Renderer.Render_Results.Is_Success (Render_Markdown_Tree'Result)
        then
          not Aclida_Docgen.Renderer.Page_Vectors.Is_Empty
                (Aclida_Docgen.Renderer.Render_Results.Get_Value (Render_Markdown_Tree'Result)));

end Aclida_Docgen.Markdown_Renderer;
