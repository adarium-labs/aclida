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
--    "aclida-2") consumed by aclida-doc, plus the pure tree queries the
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
--      (exitCodes), REQ-IRJSON-005 (categories), REQ-IRJSON-006 (env facets;
--      the env-name list is derived, ADR-0033), REQ-IRJSON-011
--      (x-aclida-authors), REQ-IRJSON-019 (typed values, arity, defaults),
--      REQ-MAN-007 (verbatim env names), REQ-IRJSON-022 (documentation
--      facts, ADR-0035).  @relation(REQ-IRJSON-022)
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

   --  One value of a typed enumeration (x-aclida-type.values[], ADR-0033
   --  §5): the input spelling, the Ada image, the aliases and the
   --  registered help text ("" = none).
   type Type_Value_Node is record
      Value       : Unbounded_String;
      Image       : Unbounded_String;
      Aliases     : String_Vectors.Vector;
      Description : Unbounded_String;
   end record;

   package Type_Value_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Type_Value_Node);

   --  The typed-value facts of a value holder, a positional or a
   --  standalone environment entry (x-aclida-type / "type", ADR-0033 §5).
   --  Has_Type is False for an untyped entity or a flag (no object in the
   --  dump).  Rendered: the enumeration value details (Values, REQ-MAN-013),
   --  Case_Insensitive, the kind of a positional or an environment entry
   --  (REQ-MAN-014) and Presence_Means of a boolean_presence variable;
   --  Minimum and Maximum are read, not rendered (the Allowed text carries
   --  the effective bounds).
   type Type_Facts is record
      Has_Type         : Boolean := False;
      Kind             : Unbounded_String;
      Minimum          : Unbounded_String;
      Maximum          : Unbounded_String;
      Values           : Type_Value_Vectors.Vector;
      --  "caseInsensitive" (REQ-MAN-013 / REQ-MKDN-009).
      Case_Insensitive : Boolean := False;
      --  "presenceMeans" (boolean_presence kind, REQ-MAN-014).
      Presence_Means   : Boolean := False;
   end record;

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
      --  Base "recursive" (REQ-IRJSON-017, ADR-0033 §4): True when the
      --  option is accepted at the descendants; an ancestor option without
      --  it is left out of the inherited options (FUNC-MAN-026,
      --  FUNC-MKDN-015).  The reader sets it from the dump (absent =
      --  False, the base default); the True default serves hand-built
      --  models only.
      Inheritable           : Boolean := True;
      --  x-aclida-builtin (ADR-0033 §4): a framework-generated option
      --  (--help, --version).  A built-in recursive option (--help) is
      --  listed by the reader among the own options of every descendant
      --  (the renderers' treatment of the per-command --help, §10.12).
      Builtin               : Boolean := False;
      --  options[].arguments value holder (§4.6 row 19): Has_Value True
      --  when the option carries a value holder; Value_Max is the holder
      --  arity maximum (> 1 = variadic; Natural'Last = unbounded, the
      --  dump omits the maximum).  Placeholder is the holder "name" (the
      --  display hint, e.g. TIMEOUT), fallback "VALUE".
      Has_Value             : Boolean := False;
      Value_Max             : Natural := 0;
      Placeholder           : Unbounded_String;
      --  Holder "acceptedValues" (input spellings of a finite value set):
      --  read, not rendered (REQ-MAN-016).  "x-aclida-type" (ADR-0033 §5):
      --  the enumeration value details and the case-insensitivity are
      --  rendered (REQ-MAN-013), the rest is read, not rendered.
      Accepted_Values       : String_Vectors.Vector;
      Value_Type            : Type_Facts;
      --  x-aclida-occurrences (2026-09-28, ADR-0029): the holder arity
      --  above is PER OCCURRENCE; a repeatable option repeats the whole
      --  option.  An unknown facet value degrades to Policy_Single.
      Occurrences           : Occurrence_Policy := Policy_Single;
      --  x-aclida-note: x-aclida-no-negation facet (a flag rendered
      --  WITHOUT the --[no-] negation alias).
      No_Negation           : Boolean := False;
      --  x-aclida-allowed (2026-09-24 amendment, REQ-IRJSON-012): the
      --  help's "Allowed:" text verbatim ("[1 .. 65535]" style range or
      --  comma enumeration); rendered in the entry tail after the default
      --  annotation (help §4.2.1 canonical order).  The per-value help of
      --  an enumeration lives in Value_Type.Values (ADR-0033 §4).
      Has_Allowed           : Boolean := False;
      Allowed_Text          : Unbounded_String;
      --  x-aclida-completion-hint (lowercase value-hint name) and
      --  x-aclida-completion-provider (ADR-0033 §4): read, not rendered.
      Completion_Hint       : Unbounded_String;
      Completion_Provider   : Boolean := False;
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
      --  (§4.6 row 26); x-aclida-default (§4.6 row 25, ADR-0033 §4: a
      --  string or an array of strings): Default_Values holds every value,
      --  Default_Value the first one ("" = none or an explicit empty default);
      --  the renderers print every value joined by ", " (Default_Text).
      Sensitive             : Boolean := False;
      Deprecated            : Boolean := False;
      Default_Value         : Unbounded_String;
      Default_Values        : String_Vectors.Vector;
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
      Name                 : Unbounded_String;
      Description          : Unbounded_String;
      Required             : Boolean := False;  --  arity minimum > 0
      Hidden               : Boolean := False;
      --  Arity (ADR-0033 §8, §10.4): an absent arity object is the base
      --  default {1, 1}; inside it, an absent maximum is unbounded
      --  (Natural'Last).
      Arity_Min            : Natural := 0;
      Arity_Max            : Natural := 0;      --  > 1 = variadic ("..." suffix)
      --  Positional kind (FUNC-MKDN-009): Has_Kind is True when the
      --  positional carries "x-aclida-type" (ADR-0033 §6); Kind is its
      --  "kind" ("integer", "enumeration", "string", ...).  The Markdown
      --  Arguments table renders it.
      Has_Kind             : Boolean := False;
      Kind                 : Unbounded_String;
      --  x-aclida-env binding on the positional (2026-09-24 amendment,
      --  REQ-IRJSON-012 annotation parity: the help pipeline documents a
      --  positional's env fallback in its entry tail).
      Has_Env              : Boolean := False;
      Env_Name             : Unbounded_String;
      --  The other value facets of a positional (ADR-0033 §6), rendered in
      --  the entry tail like an option's (REQ-MAN-014, REQ-MKDN-010);
      --  Accepted_Values, Completion_Hint and Completion_Provider are read,
      --  not rendered (REQ-MAN-016).
      Default_Values       : String_Vectors.Vector;
      Default_Hint         : Unbounded_String;
      Allowed_Text         : Unbounded_String;
      Accepted_Values      : String_Vectors.Vector;
      Value_Type           : Type_Facts;
      Completion_Hint      : Unbounded_String;
      Completion_Provider  : Boolean := False;
      Sensitive            : Boolean := False;
      Deprecated           : Boolean := False;
      Deprecation_Message  : Unbounded_String;
      Category_Name        : Unbounded_String;
      Category_Description : Unbounded_String;
   end record;

   --  One standalone environment entity (2026-09-24 amendment,
   --  REQ-IRJSON-013; "x-aclida-environments[]" of its declaring command,
   --  registration order).  Its scope (FUNC-ENV-014) is the declaring
   --  command and, when Inheritable, every descendant: the help pipeline
   --  documents it on those commands' help, so the renderers surface it
   --  on the ENVIRONMENT section of those pages.
   --  Entry shape (ADR-0033 §6): name, description, default (string or
   --  array: Default_Values holds every value, Default the first one),
   --  defaultHint,
   --  allowed, type, sensitive, allowEmpty, required, hidden, category,
   --  recursive.  A Hidden entry is skipped by the renderers.
   type Environment_Node is record
      Name                 : Unbounded_String;
      Description          : Unbounded_String;
      Default              : Unbounded_String;
      Default_Values       : String_Vectors.Vector;
      Allowed              : Unbounded_String;
      --  "defaultHint" (REQ-IRJSON-018): rendered as the default when
      --  Default is empty (REQ-MAN-010, REQ-MKDN-007)
      Default_Hint         : Unbounded_String;
      --  "recursive" (REQ-IRJSON-017, FUNC-ENV-014): True when the entity
      --  reaches the descendants of its declaring command.  The reader
      --  sets it from the dump (absent = False); the True default serves
      --  hand-built models only.
      Inheritable          : Boolean := True;
      Hidden               : Boolean := False;
      --  Rendered in the entry suffix (REQ-MAN-014, REQ-MKDN-010).
      Sensitive            : Boolean := False;
      Allow_Empty          : Boolean := False;
      Required             : Boolean := False;
      Value_Type           : Type_Facts;
      Category_Name        : Unbounded_String;
      Category_Description : Unbounded_String;
   end record;

   --  One declared exit code (dump exitCodes[]; REQ-IRJSON-004;
   --  declaration order preserved).  Code is signed: an application may
   --  declare a negative exit status.
   type Exit_Code_Node is record
      Code        : Integer;
      Description : Unbounded_String;
   end record;

   --  One usage example (dump x-aclida-examples[]; REQ-IRJSON-016;
   --  declaration order preserved): the command line verbatim and its
   --  caption.
   type Example_Node is record
      Command     : Unbounded_String;
      Description : Unbounded_String;
   end record;

   --  One root metadata pair (base "metadata", ADR-0033 §3): rendered as a
   --  name / value entry on the root page (REQ-MAN-015, REQ-MKDN-011).
   type Metadata_Node is record
      Name  : Unbounded_String;
      Value : Unbounded_String;
   end record;

   ---------------------------------------------------------------------------
   --  Constraints (x-aclida-constraints, ADR-0033 §9, §10.5, §10.6, ADR-0034;
   --  REQ-IRJSON-021): the facts only; the English reading is the
   --  format-neutral Aclida_Docgen.Constraints.
   ---------------------------------------------------------------------------

   --  An argument reference {name, command?}: Name is the spelling the help
   --  prints, Command the space-separated path of the owning command below
   --  the root ("" = the root).
   type Constraint_Ref is record
      Name    : Unbounded_String;
      Command : Unbounded_String;
   end record;

   package Ref_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Constraint_Ref);

   --  A condition or effect node of a when / then tree.  Op is the dump's
   --  kebab-case operator, kept verbatim (an unknown one is described as
   --  "(not describable)", never guessed).  Arg_Present is False when no
   --  "arg" object was carried.
   type Constraint_Tree;
   type Tree_Ptr is access Constraint_Tree;

   package Tree_Ptr_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Tree_Ptr);

   type Constraint_Tree is record
      Op          : Unbounded_String;
      Arg_Present : Boolean := False;
      Arg         : Constraint_Ref;
      Args        : Ref_Vectors.Vector;
      Value       : Unbounded_String;
      Minimum     : Unbounded_String;
      Maximum     : Unbounded_String;
      Values      : String_Vectors.Vector;
      --  "message" of a fail effect: read, not rendered (the constraint's
      --  own message is the "Reported as" line).
      Message     : Unbounded_String;
      Of_Nodes    : Tree_Ptr_Vectors.Vector;
   end record;

   --  The severity of one constraint entry (the dump's "severity" member).
   --  Absent = Error (the framework default); "warning" and "fatal" are the
   --  other two framework levels (Track 2 A14 / RRJ-F3).
   type Constraint_Severity is (Severity_Warning, Severity_Error, Severity_Fatal);

   --  One x-aclida-constraints entry.  Kind is the dump's kind
   --  (mutually-exclusive, at-least-one, exactly-one, co-occurring, requires,
   --  implies, conflicts, value, rule); Severity is the severity member
   --  (absent or "error" = Severity_Error); When_Tree / Then_Tree are null
   --  when absent.
   --  Inheritable is "recursive" (ADR-0034): the constraint also applies to
   --  the descendants of the command that carries it (absent = False, the
   --  base default).
   type Constraint_Node is record
      Kind        : Unbounded_String;
      Id          : Unbounded_String;
      Message     : Unbounded_String;
      Severity    : Constraint_Severity := Severity_Error;
      Inheritable : Boolean := False;
      Members     : Ref_Vectors.Vector;
      When_Tree   : Tree_Ptr := null;
      Then_Tree   : Tree_Ptr := null;
   end record;

   --  One static shortcut (info.x-aclida-shortcuts.providers[].entries[]):
   --  the alias and the argv tokens it expands to.
   type Shortcut_Entry_Node is record
      Alias     : Unbounded_String;
      Expansion : String_Vectors.Vector;
   end record;

   package Shortcut_Entry_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Shortcut_Entry_Node);

   --  One shortcut provider, in chain order.  Entries is empty for a provider
   --  whose entries the API cannot enumerate (a dynamic provider).
   type Shortcut_Provider_Node is record
      Name    : Unbounded_String;
      Entries : Shortcut_Entry_Vectors.Vector;
   end record;

   package Shortcut_Provider_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Shortcut_Provider_Node);

   ---------------------------------------------------------------------------
   --  Documentation facts (ADR-0035, REQ-IRJSON-022): rendered by the man
   --  (REQ-MAN-017) and Markdown (REQ-MKDN-013) renderers.
   ---------------------------------------------------------------------------

   --  One x-aclida-files entry: the path and its description ("" = none).
   type File_Node is record
      Path        : Unbounded_String;
      Description : Unbounded_String;
   end record;

   package File_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => File_Node);

   --  One x-aclida-custom-sections entry: the title as declared, the text.
   type Custom_Section_Node is record
      Title   : Unbounded_String;
      Content : Unbounded_String;
   end record;

   package Custom_Section_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Custom_Section_Node);

   --  info.license (base OpenCLI): Present when the dump carries the object;
   --  Identifier (SPDX) and Url are "" when not declared.
   type License_Facts is record
      Present    : Boolean := False;
      Name       : Unbounded_String;
      Identifier : Unbounded_String;
      Url        : Unbounded_String;
   end record;

   --  info.contact (base OpenCLI): Present when the dump carries the object;
   --  each member is "" when not declared (at least one is declared).
   type Contact_Facts is record
      Present : Boolean := False;
      Name    : Unbounded_String;
      Url     : Unbounded_String;
      Email   : Unbounded_String;
   end record;

   --  A man section of the dump, 0 = not declared.
   subtype Declared_Man_Section is Natural range 0 .. 9;

   --  info.x-aclida-man: the man-page header defaults the application
   --  declared (Section 0 / "" = not declared).  aclida-doc options override
   --  them; they override the derived defaults (ADR-0035).
   type Man_Defaults is record
      Section : Declared_Man_Section := 0;
      Title   : Unbounded_String;
      Source  : Unbounded_String;
      Manual  : Unbounded_String;
   end record;

   ---------------------------------------------------------------------------
   --  Node vectors + tree root
   ---------------------------------------------------------------------------

   package Option_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Option_Node);

   package Argument_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Argument_Node);

   package Exit_Code_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Exit_Code_Node);

   package Example_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Example_Node);

   package Environment_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Environment_Node);

   package Metadata_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Metadata_Node);

   package Constraint_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Constraint_Node);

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
      --  name / description / x-aclida-long-description (REQ-IRJSON-003).
      Name                 : Unbounded_String;
      Description          : Unbounded_String;
      Long_Description     : Unbounded_String;
      Aliases              : String_Vectors.Vector;   --  registration order
      Hidden               : Boolean := False;     --  page excluded (§4.6 r10)
      --  x-aclida-deprecated / x-aclida-deprecation-message (ADR-0033 §3).
      Deprecated           : Boolean := False;
      Deprecation_Message  : Unbounded_String;
      --  x-aclida-parsing-mode = "direct" / "hybrid" / "topic" (absent =
      --  normal; at most one is True; §4.6 rows 12-13).
      Mode_Is_Direct       : Boolean := False;
      Mode_Is_Hybrid       : Boolean := False;
      Mode_Is_Topic        : Boolean := False;
      --  x-aclida-builtin (ADR-0033 §3): a framework-generated command
      --  (help, version, completion, shortcut, __complete); the renderers
      --  keep their treatment of these pages (§10.12).
      Builtin              : Boolean := False;
      --  x-aclida-category.name / .description of the command object
      --  (REQ-IRJSON-005): the command's OWN category, consumed by the
      --  Markdown Commands grouping (FUNC-MKDN-010); empty =
      --  uncategorised.
      Category_Name        : Unbounded_String;
      Category_Description : Unbounded_String;
      Options              : Option_Vectors.Vector;   --  own, registration order
      Arguments            : Argument_Vectors.Vector; --  own, registration order
      Subcommands          : Command_Ptr_Vectors.Vector;  --  "commands", registration order
      Exit_Codes           : Exit_Code_Vectors.Vector;    --  declaration order
      Examples             : Example_Vectors.Vector;      --  declaration order (REQ-IRJSON-016)
      --  Base "metadata" (root, ADR-0033 §3): rendered on the root page
      --  (REQ-MAN-015).
      Metadata             : Metadata_Vectors.Vector;
      --  x-aclida-constraints declared on this command (ADR-0033 §9,
      --  ADR-0034): registration order; documented on the pages of the
      --  commands in their scope by Aclida_Docgen.Constraints (REQ-MAN-012).
      Constraints          : Constraint_Vectors.Vector;
      --  The effective env names of the command's own options (hidden ones
      --  included) and positionals, own-option order then positional order:
      --  DERIVED by the reader from the x-aclida-env facets (the dump
      --  carries no roll-up, ADR-0033 §3); the renderers list the names no
      --  other ENVIRONMENT row covers (REQ-IRJSON-006, §4.6 row 38).
      Env_Names            : String_Vectors.Vector;
      --  Documentation facts of this command's page (ADR-0035,
      --  REQ-IRJSON-022), registration order, never inherited:
      --    See_Also        x-aclida-see-also: "name(section)" or "name",
      --                    kept verbatim (the renderers parse them with
      --                    Parse_Page_Reference)
      --    Files           x-aclida-files
      --    Standards       x-aclida-standards
      --    Bugs, History   x-aclida-bugs, x-aclida-history ("" = none)
      --    Custom_Sections x-aclida-custom-sections
      --    Builtin_Role    x-aclida-builtin-role of a framework-generated
      --                    command (help, version, completion, complete,
      --                    shortcut; "" = none): read, not rendered
      See_Also             : String_Vectors.Vector;
      Files                : File_Vectors.Vector;
      Standards            : String_Vectors.Vector;
      Bugs                 : Unbounded_String;
      History              : Unbounded_String;
      Custom_Sections      : Custom_Section_Vectors.Vector;
      Builtin_Role         : Unbounded_String;
      --  Tolerated unknown x-aclida-* members under this node (§3.5;
      --  surfaced by --verbose).
      Unknown_X_Count      : Natural := 0;
   end record;

   ---------------------------------------------------------------------------
   --  Document (envelope + info block + root)
   ---------------------------------------------------------------------------

   --  The whole dump document (tech spec §3.2).  Opencli_Version /
   --  Schema_Version are echoed strictly ("0.1" / "aclida-2"); the reader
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
      --  info.x-aclida-epilogue (ADR-0033 §7): the Notes of the root page
      --  (REQ-MAN-015).
      Epilogue                : Unbounded_String;
      --  info.x-aclida-value-providers: provider names, precedence order
      --  (the value-precedence sentence, REQ-MAN-015).
      Value_Providers         : String_Vectors.Vector;
      --  info.x-aclida-shortcuts.providers[], chain order (REQ-MAN-015).
      Shortcut_Providers      : Shortcut_Provider_Vectors.Vector;
      --  Documentation facts of info (ADR-0035, REQ-IRJSON-022):
      --  "description" (base OpenCLI; the root long description, already
      --  rendered as the root page description), "license", "contact" and
      --  "x-aclida-man" (man-only header defaults).
      Description             : Unbounded_String;
      License                 : License_Facts;
      Contact                 : Contact_Facts;
      Man                     : Man_Defaults;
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

   --  The default text of an entity (REQ-MAN-014, REQ-MKDN-010): every
   --  declared default of Values joined by ", " (several values), else Single
   --  (the first value; also serves a hand-built model that fills only it),
   --  else the display-only Hint; "" when there is none.  An explicit empty
   --  default ("") with no hint is "" too.  The help prints the same text
   --  (FUNC-HELP-007).
   --
   --  @relation(REQ-MAN-014)
   --  @relation(REQ-MKDN-010)
   function Default_Text
     (Single : Unbounded_String; Values : String_Vectors.Vector; Hint : Unbounded_String) return Unbounded_String;

   --  Parses a page reference "NAME(S)" (S a decimal man section in 1..9,
   --  Section := S) or a bare "NAME" (Section := 0, no section).  False for
   --  an empty spelling, an empty name, an empty / non-decimal / out-of-range
   --  section or text after the closing parenthesis.  The one parser of the
   --  --see-also values and of the x-aclida-see-also entries (ADR-0035).
   --
   --  @relation(FUNC-MAN-019)
   --  @relation(REQ-MAN-017)
   --  @relation(REQ-IRJSON-022)
   function Parse_Page_Reference
     (Spec : String; Name : out Unbounded_String; Section : out Declared_Man_Section) return Boolean;

   --  True for the x-aclida-builtin-role values ADR-0035 defines (the
   --  reader keeps any other value, with a warning).
   --
   --  @relation(REQ-IRJSON-022)
   function Is_Known_Builtin_Role (Role : String) return Boolean
   is (Role = "help"
       or else Role = "version"
       or else Role = "completion"
       or else Role = "complete"
       or else Role = "shortcut");

end Aclida_Docgen.Model;
