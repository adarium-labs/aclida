-------------------------------------------------------------------------------
--  aclida_docgen - Model: the Command IR dump document model
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Model
--
--  Purpose:
--    The in-memory model of the Command IR JSON dump document (schema
--    "aclida-1") consumed by aclida-doc, plus the pure tree queries the
--    Renderer needs (ancestor chain for inherited-option derivation,
--    visible-child access, synopsis placeholder derivation).  Purpose-built
--    for the known superset shape and TOLERANT of unknown x-aclida-*
--    members (REQ-MAN-001); no Aclida CLI.* type appears here (REQ-MAN-002).
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Unicode,
--    Json_Reader, Writer, Filename, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * The dump document model (tech spec §3.2): Document envelope
--      (opencli/schema versions, info block, root-only x-aclida-authors),
--      access-chained Command_Node tree (arbitrary depth, registration
--      order), per-command options/arguments/exit codes with all consumed
--      x-aclida-* facets as explicit fields.
--    * All model text is FORMAT-NEUTRAL DECODED UTF-8 produced by the
--      reader (tech spec §3.2): JSON \uXXXX escapes (including surrogate
--      pairs) are decoded to the original characters; non-ASCII content
--      occupies its UTF-8 byte sequence; LF and HT are the only control
--      bytes.  Renderers own all output escaping: the man renderer
--      re-encodes to "\\"/"\[uXXXX]" (Roff_Escape.Protect_Output_Line), the
--      Markdown renderer applies CommonMark escaping (Markdown_Escape).
--    * Tree helpers: Chain_Of (root..node chain, inherited-option walks),
--      Visible_Subcommands (non-hidden children, registration order),
--      Option_Value_Placeholder / Argument_Placeholder (workbench-style
--      placeholder derivation).
--
--  Design Notes (container choice):
--    Model vectors are Ada.Containers.Vectors with Unbounded_String
--    elements (tech spec §3.2: "Ada.Containers, Unbounded elements").
--    libs/common's Aclida.Containers is deliberately NOT used: its formal
--    bounded vectors are String_Type (anystrings)-based, which would drag
--    the string backend into the tool's closure and impose fixed capacity
--    — both contrary to the schema-only, no-caps design (REQ-MAN-002, §3.2
--    "no registry caps").  Memory note: Command_Ptr keeps the document
--    alive for the whole run; dumps are small (tens of KB) and the tool is
--    a short-lived process (§1.1), so no storage management is performed.
--
--  Requirements Coverage:
--    * FUNC-MAN-004 — one page per command; tree walk (Visible_Subcommands,
--      Chain_Of).
--    * FUNC-MAN-010 — subcommand cross-references (child access in
--      registration order).
--    * FUNC-MAN-026 — inherited-options derivation source (ancestor chain).
--    * FUNC-MAN-006 / FUNC-MAN-008 — synopsis/option placeholder facts.
--    * FUNC-MKDN-004 — the Markdown page set walks the same tree
--      (Visible_Subcommands, registration order).
--      @relation(FUNC-MKDN-004)
--    * FUNC-MKDN-009 / FUNC-MKDN-010 — Arguments kind/type and
--      Commands category facets.
--      @relation(FUNC-MKDN-009)
--      @relation(FUNC-MKDN-010)
--    * FUNC-MKDN-015 — inherited-options derivation source for Markdown
--      (the same ancestor chain as the man renderer).
--      @relation(FUNC-MKDN-015)
--    * REQ-MKDN-001 — shared schema core model (one Model for both
--      renderers).
--      @relation(REQ-MKDN-001)
--    * Consumed dump facets: REQ-IRJSON-002 (envelope), REQ-IRJSON-003
--      (command tree fields + registration order), REQ-IRJSON-004
--      (exitCodes), REQ-IRJSON-005 (categories), REQ-IRJSON-006 (env facets
--      + envNames roll-up), REQ-IRJSON-011 (x-aclida-authors), REQ-MAN-007
--      (verbatim env names).
--
--  External Effects: None (passive data + pure queries).
--  Thread Safety: Read-only sharing of a built Document is safe.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Aclida_Docgen.Model
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Vector instantiations (Ada.Containers, Unbounded elements — §3.2)
   ---------------------------------------------------------------------------

   package String_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Unbounded_String);

   ---------------------------------------------------------------------------
   --  Node types (tech spec §3.2) — all text format-neutral decoded UTF-8
   --  (§3.2); escaping belongs to the renderers.
   ---------------------------------------------------------------------------

   --  Occurrence policy of an option or flag (dump facet
   --  x-aclida-occurrences, REQ-IRJSON-014 / ADR-0029): absent = Single,
   --  "last-wins" = Last_Wins, "repeatable" = Repeatable.  Only Repeatable
   --  is documented by the renderers (REQ-MAN-009 / FUNC-MKDN-008
   --  2026-09-28 amendment: "..." suffix + repeatable note).
   type Occurrence_Policy is (Policy_Single, Policy_Last_Wins, Policy_Repeatable);

   --  One x-aclida-allowed-details entry (REQ-IRJSON-012): an allowed
   --  value and its registered help text ("" = none).
   type Allowed_Detail_Node is record
      Value       : Unbounded_String;
      Description : Unbounded_String;
   end record;

   package Allowed_Detail_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Allowed_Detail_Node);

   --  One option of a command; fields mirror the consumed dump facets.
   --  Presence follows the document: a facet the producer omitted leaves
   --  the empty/False default (facets are omitted-when-empty per
   --  REQ-IRJSON-003/005/006).
   type Option_Node is record
      --  options[].name / options[].description (REQ-IRJSON-003).
      Name                  : Unbounded_String;
      Description           : Unbounded_String;
      --  options[].aliases (short spellings), registration order.
      Aliases               : String_Vectors.Vector;
      Required              : Boolean := False;  --  [required] annotation
      Hidden                : Boolean := False;  --  filtered from all sections
      --  x-aclida-inheritable (REQ-IRJSON-017): False when the option is
      --  not accepted at the descendants; such an ancestor option is left
      --  out of the inherited options (FUNC-MAN-026, FUNC-MKDN-015).
      Inheritable           : Boolean := True;
      --  options[].arguments value holder (§4.6 row 19): Has_Value True
      --  when the option carries a value holder; Value_Max is the holder
      --  arity maximum (> 1 = variadic).  Placeholder is the holder
      --  "name" (the display hint, e.g. TIMEOUT), fallback "VALUE".
      Has_Value             : Boolean := False;
      Value_Max             : Natural := 0;
      Placeholder           : Unbounded_String;
      --  x-aclida-occurrences (2026-09-28, ADR-0029): the holder arity
      --  above is PER OCCURRENCE; a repeatable option repeats the whole
      --  option.  An unknown facet value degrades to Policy_Single.
      Occurrences           : Occurrence_Policy := Policy_Single;
      --  x-aclida-note: x-aclida-no-negation facet (a flag rendered
      --  WITHOUT the --[no-] negation alias).
      No_Negation           : Boolean := False;
      --  x-aclida-allowed (2026-09-24 amendment, REQ-IRJSON-012): the
      --  single-line allowed-values description verbatim ("1 .. 65535"
      --  style range or comma enumeration); rendered in the entry tail
      --  after the default annotation (help §4.2.1 canonical order).
      --  A dump carrying only x-aclida-allowed-details gets the values
      --  joined with ", " (the help's enumeration spelling).
      Has_Allowed           : Boolean := False;
      Allowed_Text          : Unbounded_String;
      --  x-aclida-allowed-details (REQ-IRJSON-012), dump order: the
      --  per-value help of a constrained enumeration (read, not rendered:
      --  the pages render the single-line Allowed_Text, REQ-MAN-009).
      Allowed_Details       : Allowed_Detail_Vectors.Vector;
      --  x-aclida-category.name / .description (§4.6 row 21; empty =
      --  uncategorised).  The description renders under the .SS head
      --  (help-side parity, 2026-09-25 REQ-MAN-009 follow-up).
      Category_Name         : Unbounded_String;
      Category_Description  : Unbounded_String;
      --  x-aclida-env binding (§4.6 rows 22-23; REQ-MAN-007: name is the
      --  effective, prefix-resolved variable name, never re-derived here).
      Has_Env               : Boolean := False;
      Env_Name              : Unbounded_String;
      Env_Allow_Empty       : Boolean := False;
      --  x-aclida-sensitive (§4.6 row 24); x-aclida-deprecated + message
      --  (§4.6 row 26); x-aclida-default verbatim text (§4.6 row 25).
      Sensitive             : Boolean := False;
      Deprecated            : Boolean := False;
      Default_Value         : Unbounded_String;
      Deprecation_Message   : Unbounded_String;
      --  Option value surface (REQ-IRJSON-018, ADR-0031), read from the
      --  first value holder and the option object:
      --    Value_Optional        holder "required": false (optional value;
      --                          rendered --name[=META]) @relation(REQ-MAN-010, REQ-MKDN-007)
      --    Delimiters            x-aclida-delimiter then the
      --                          x-aclida-delimiter-alternatives, canonical
      --                          first ("" = none; rendered "values may be
      --                          separated by ...")
      --    Implicit_Value        x-aclida-implicit-value (read, not rendered)
      --    Word_Capture_Variadic x-aclida-word-capture = "variadic" (read,
      --                          not rendered)
      --    Default_Hint          x-aclida-default-hint: display-only default
      --                          text, rendered "[default: <hint>]" when
      --                          Default_Value is empty (FUNC-HELP-020)
      Value_Optional        : Boolean := False;
      Delimiters            : Unbounded_String;
      Implicit_Value        : Unbounded_String;
      Word_Capture_Variadic : Boolean := False;
      Default_Hint          : Unbounded_String;
   end record;

   --  One positional argument (dump arguments[]; REQ-IRJSON-003).
   type Argument_Node is record
      Name        : Unbounded_String;
      Description : Unbounded_String;
      Required    : Boolean := False;  --  arity minimum > 0
      Hidden      : Boolean := False;
      Arity_Min   : Natural := 0;
      Arity_Max   : Natural := 0;      --  > 1 = variadic ("..." suffix)
      --  Optional positional kind/type facet (tech spec §3.2, §8 R4):
      --  Has_Kind is True when a producer emits a kind/type key for the
      --  positional; the Markdown Arguments table renders it only when
      --  present (FUNC-MKDN-009).  No pinned dump carries one today.
      Has_Kind    : Boolean := False;
      Kind        : Unbounded_String;
      --  x-aclida-env binding on the positional (2026-09-24 amendment,
      --  REQ-IRJSON-012 annotation parity: the help pipeline documents a
      --  positional's env fallback in its entry tail).
      Has_Env     : Boolean := False;
      Env_Name    : Unbounded_String;
   end record;

   --  One standalone environment entity (2026-09-24 amendment,
   --  REQ-IRJSON-013; "x-aclida-environments[]" of its declaring command,
   --  registration order).  Its scope (FUNC-ENV-014) is the declaring
   --  command and, when Inheritable, every descendant: the help pipeline
   --  documents it on those commands' help, so the renderers surface it
   --  on the ENVIRONMENT section of those pages.
   type Environment_Node is record
      Name         : Unbounded_String;
      Description  : Unbounded_String;
      Default      : Unbounded_String;
      Allowed      : Unbounded_String;
      --  x-aclida-default-hint (REQ-IRJSON-018): rendered as the default
      --  when Default is empty (REQ-MAN-010, REQ-MKDN-007)
      Default_Hint : Unbounded_String;
      --  x-aclida-inheritable (REQ-IRJSON-017, FUNC-ENV-014): False when
      --  the entity stays off the descendants of its declaring command.
      Inheritable  : Boolean := True;
   end record;

   --  One declared exit code (dump exitCodes[]; REQ-IRJSON-004;
   --  declaration order preserved).  Code is signed: an application may
   --  declare a negative exit status.
   type Exit_Code_Node is record
      Code        : Integer;
      Description : Unbounded_String;
   end record;

   --  One usage example (dump examples[]; REQ-IRJSON-016; declaration
   --  order preserved): the command line verbatim and its caption.
   type Example_Node is record
      Command     : Unbounded_String;
      Description : Unbounded_String;
   end record;

   ---------------------------------------------------------------------------
   --  Node vectors + tree root
   ---------------------------------------------------------------------------

   package Option_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Option_Node);

   package Argument_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Argument_Node);

   package Exit_Code_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Exit_Code_Node);

   package Example_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Example_Node);

   package Environment_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Environment_Node);

   --  Command tree node.  Access-chained for arbitrary depth (no registry
   --  caps).  Child vectors keep REGISTRATION ORDER (REQ-IRJSON-003).  The
   --  child-command vector instantiates on the access-to-incomplete view
   --  before the full record (the standard recursive-type pattern; the
   --  provider element is a mere access value).
   type Command_Node;
   type Command_Ptr is access Command_Node;

   package Command_Ptr_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Command_Ptr);

   type Command_Node is record
      --  Standalone environment entries declared on this command
      --  (2026-09-24 amendment, REQ-IRJSON-013; "x-aclida-environments"
      --  of the node, FUNC-ENV-014); the renderers surface them on the
      --  ENVIRONMENT section of every page in their scope (parity: the
      --  help pipeline documents them on those commands' help).
      Environments         : Environment_Vectors.Vector;
      --  name / description / longDescription (REQ-IRJSON-003).
      Name                 : Unbounded_String;
      Description          : Unbounded_String;
      Long_Description     : Unbounded_String;
      Aliases              : String_Vectors.Vector;   --  registration order
      Hidden               : Boolean := False;     --  page excluded (§4.6 r10)
      Deprecated           : Boolean := False;
      Deprecation_Message  : Unbounded_String;
      --  parsingMode = "direct" / "topic" (Mode_Is_Topic pairs with
      --  Mode_Is_Direct False; §4.6 rows 12-13).
      Mode_Is_Direct       : Boolean := False;
      Mode_Is_Topic        : Boolean := False;
      --  x-aclida-category.name / .description of the command object
      --  (REQ-IRJSON-005): the command's OWN category, consumed by the
      --  Markdown Commands grouping (FUNC-MKDN-010); empty =
      --  uncategorised.  The x-aclida-categories[] roll-up is not read: it
      --  mixes the command's category with its options' categories.
      Category_Name        : Unbounded_String;
      Category_Description : Unbounded_String;
      Options              : Option_Vectors.Vector;   --  own, registration order
      Arguments            : Argument_Vectors.Vector; --  own, registration order
      Subcommands          : Command_Ptr_Vectors.Vector;  --  registration order
      Exit_Codes           : Exit_Code_Vectors.Vector;    --  declaration order
      Examples             : Example_Vectors.Vector;      --  declaration order (REQ-IRJSON-016)
      --  x-aclida-envNames roll-up, dump order (REQ-IRJSON-006,
      --  §4.6 row 38): ENVIRONMENT fallback entries.
      Env_Names            : String_Vectors.Vector;
      --  Tolerated unknown x-aclida-* members under this node (§3.5;
      --  surfaced by --verbose).
      Unknown_X_Count      : Natural := 0;
   end record;

   ---------------------------------------------------------------------------
   --  Document (envelope + info block + root)
   ---------------------------------------------------------------------------

   --  The whole dump document (tech spec §3.2).  Opencli_Version /
   --  Schema_Version are echoed strictly ("0.1" / "aclida-1"); the reader
   --  enforces the envelope gate (Json_Reader constants).  Authors carries
   --  the ROOT-ONLY info.x-aclida-authors facet (REQ-IRJSON-011,
   --  registration order, absent when the producer registered none)
   --  feeding FUNC-MAN-020.  Unknown_Member_Warnings collects the §3.5
   --  tolerated-content warnings ("unknown member at <path>" images) so
   --  the reader stays I/O-free; the caller prints them under --verbose.
   type Document is record
      Opencli_Version         : Unbounded_String;
      Schema_Version          : Unbounded_String;
      Title                   : Unbounded_String;   --  info.title (§4.6 row 1)
      Summary                 : Unbounded_String;   --  info.summary (row 2: unused)
      Version                 : Unbounded_String;   --  info.version (row 3)
      Env_Prefix_Present      : Boolean := False;  --  info.x-aclida-env-prefix
      --  (row 4: presence only)
      Authors                 : String_Vectors.Vector;
      Unknown_Member_Warnings : String_Vectors.Vector;
      Root                    : Command_Ptr := null;
   end record;

   ---------------------------------------------------------------------------
   --  Tree helpers (pure queries used by the Renderer; tech spec §3.2)
   ---------------------------------------------------------------------------

   --  Returns the root..node ancestor chain of Node inside Dump (root
   --  first, Node last).  When Node is not reachable from Dump.Root the
   --  result is empty.  This is the source of the inherited-option
   --  derivation: the renderer walks the chain nearest-ancestor-first and
   --  de-duplicates by option name, nearest wins (FUNC-MAN-026 gate
   --  reading: ALL transitive ancestor options; §4.3).
   --
   --  @relation(FUNC-MAN-026)
   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MKDN-015)
   function Chain_Of (Dump : Document; Node : Command_Ptr) return Command_Ptr_Vectors.Vector
   with Pre => Node /= null;

   --  Returns the non-hidden child commands of Node in registration order
   --  (the pages to generate and the SUBCOMMANDS/SEE ALSO references).
   --
   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-010)
   --  @relation(FUNC-MKDN-004)
   --  @relation(FUNC-MKDN-010)
   function Visible_Subcommands (Node : Command_Ptr) return Command_Ptr_Vectors.Vector
   with Pre => Node /= null, Post => (for all Child_Ptr of Visible_Subcommands'Result => not Child_Ptr.all.Hidden);

   --  Derives the SYNOPSIS/OPTIONS value placeholder for Option (§4.6 row
   --  19, §4.3 SYNOPSIS): the holder name stripped of non-name characters
   --  and upper-cased, or the "VALUE" fallback; brackets/ellipsis and the
   --  \fI..\fR wrapping are renderer decisions ("..." when Value_Max > 1).
   --
   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-008)
   --  @relation(FUNC-MKDN-006)
   --  @relation(FUNC-MKDN-008)
   function Option_Value_Placeholder (Option : Option_Node) return Unbounded_String;

   --  Derives the positional placeholder for Argument (§4.6 rows 30-32,
   --  §4.3 SYNOPSIS): same strip/upper/VALUE-fallback rule.  Bracketing
   --  (required <=> no brackets) and the variadic ellipsis are renderer
   --  decisions.
   --
   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MKDN-006)
   --  @relation(FUNC-MKDN-009)
   function Argument_Placeholder (Argument : Argument_Node) return Unbounded_String;

end Aclida_Docgen.Model;
