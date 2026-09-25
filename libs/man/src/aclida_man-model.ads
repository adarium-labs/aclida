-------------------------------------------------------------------------------
--  aclida_man - Model: the Command IR dump document model
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Man.Model
--
--  Purpose:
--    The in-memory model of the Command IR JSON dump document (schema
--    "aclida-1") consumed by aclida-man, plus the pure tree queries the
--    Renderer needs (ancestor chain for inherited-option derivation,
--    visible-child access, synopsis placeholder derivation).  Purpose-built
--    for the known superset shape and TOLERANT of unknown x-aclida-*
--    members (REQ-MAN-001); no Aclida CLI.* type appears here (REQ-MAN-002).
--
--  Crate Note (there is no root package Aclida_Man):
--    The library-level unit Aclida_Man IS the main procedure
--    (src/aclida_man.adb; exec-crate precedent, tech spec §4.1), so no
--    aclida_man.ads exists; every child package carries this crate note.
--    The crate MUST NOT compile against any Aclida CLI.* unit (REQ-MAN-002);
--    only libs/common's Aclida.Results is used.  Sibling modules: Errors,
--    Options, Json_Reader, Roff_Escape, Roff, Renderer, Filename, Writer.
--
--  Responsibilities:
--    * The dump document model (tech spec §3.2): Document envelope
--      (opencli/schema versions, info block, root-only x-aclida-authors),
--      access-chained Command_Node tree (arbitrary depth, registration
--      order), per-command options/arguments/exit codes with all consumed
--      x-aclida-* facets as explicit fields.
--    * All model text is ROFF-PROTECTED ASCII produced by the reader's
--      escape-to-escape translation (tech spec §3.3): backslashes only as
--      "\\" (escaped literal) or "\[uXXXX]" (Unicode) heads; LF/HT as the
--      only control bytes.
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
--    * Consumed dump facets: REQ-IRJSON-002 (envelope), REQ-IRJSON-003
--      (command tree fields + registration order), REQ-IRJSON-004
--      (exitCodes), REQ-IRJSON-006 (env facets + envNames roll-up),
--      REQ-IRJSON-011 (x-aclida-authors), REQ-MAN-007 (verbatim env names).
--
--  External Effects: None (passive data + pure queries).
--  Thread Safety: Read-only sharing of a built Document is safe.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Aclida_Man.Model
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Vector instantiations (Ada.Containers, Unbounded elements — §3.2)
   ---------------------------------------------------------------------------

   package String_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Unbounded_String);

   ---------------------------------------------------------------------------
   --  Node types (tech spec §3.2) — all text ROFF-protected (§3.3)
   ---------------------------------------------------------------------------

   --  One option of a command; fields mirror the consumed dump facets.
   --  Presence follows the document: a facet the producer omitted leaves
   --  the empty/False default (facets are omitted-when-empty per
   --  REQ-IRJSON-003/005/006).
   type Option_Node is record
      --  options[].name / options[].description (REQ-IRJSON-003).
      Name           : Unbounded_String;
      Description    : Unbounded_String;
      --  options[].aliases (short spellings), registration order.
      Aliases        : String_Vectors.Vector;
      Required       : Boolean     := False;  --  [required] annotation
      Hidden         : Boolean     := False;  --  filtered from all sections
      --  options[].arguments value holder (§4.6 row 19): Has_Value True
      --  when the option carries a value holder; Value_Max is the holder
      --  arity maximum (> 1 = variadic).  Placeholder is the holder
      --  "name" (the display hint, e.g. TIMEOUT), fallback "VALUE".
      Has_Value      : Boolean     := False;
      Value_Max      : Natural     := 0;
      Placeholder    : Unbounded_String;
      --  x-aclida-note: x-aclida-no-negation facet (a flag rendered
      --  WITHOUT the --[no-] negation alias).
      No_Negation    : Boolean     := False;
      --  x-aclida-allowed (2026-09-24 amendment, REQ-IRJSON-012): the
      --  single-line allowed-values description verbatim ("1 .. 65535"
      --  style range or comma enumeration); rendered in the entry tail
      --  after the default annotation (help §4.2.1 canonical order).
      Has_Allowed    : Boolean     := False;
      Allowed_Text   : Unbounded_String;
      --  x-aclida-category.name / .description (§4.6 row 21; empty =
      --  uncategorised).  The description renders under the .SS head
      --  (help-side parity, 2026-09-25 REQ-MAN-009 follow-up).
      Category_Name        : Unbounded_String;
      Category_Description : Unbounded_String;
      --  x-aclida-env binding (§4.6 rows 22-23; REQ-MAN-007: name is the
      --  effective, prefix-resolved variable name, never re-derived here).
      Has_Env        : Boolean     := False;
      Env_Name       : Unbounded_String;
      Env_Allow_Empty : Boolean    := False;
      --  x-aclida-sensitive (§4.6 row 24); x-aclida-deprecated + message
      --  (§4.6 row 26); x-aclida-default verbatim text (§4.6 row 25).
      Sensitive      : Boolean     := False;
      Deprecated     : Boolean     := False;
      Default_Value  : Unbounded_String;
      Deprecation_Message : Unbounded_String;
   end record;

   --  One positional argument (dump arguments[]; REQ-IRJSON-003).
   type Argument_Node is record
      Name        : Unbounded_String;
      Description : Unbounded_String;
      Required    : Boolean := False;  --  arity minimum > 0
      Hidden      : Boolean := False;
      Arity_Min   : Natural := 0;
      Arity_Max   : Natural := 0;      --  > 1 = variadic ("..." suffix)
      --  x-aclida-env binding on the positional (2026-09-24 amendment,
      --  REQ-IRJSON-012 annotation parity: the help pipeline documents a
      --  positional's env fallback in its entry tail).
      Has_Env     : Boolean     := False;
      Env_Name    : Unbounded_String;
   end record;

   --  One standalone (root-declared) environment entity
   --  (2026-09-24 amendment, REQ-IRJSON-013; dump root
   --  "x-aclida-environments[]" registration order; the help pipeline
   --  documents these on every command's help, so the renderer surfaces
   --  them on every generated page's ENVIRONMENT section).
   type Environment_Node is record
      Name        : Unbounded_String;
      Description : Unbounded_String;
      Default     : Unbounded_String;
      Allowed     : Unbounded_String;
   end record;

   --  One declared exit code (dump exitCodes[]; REQ-IRJSON-004;
   --  declaration order preserved).
   type Exit_Code_Node is record
      Code        : Natural;
      Description : Unbounded_String;
   end record;

   ---------------------------------------------------------------------------
   --  Node vectors + tree root
   ---------------------------------------------------------------------------

   package Option_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Option_Node);

   package Argument_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Argument_Node);

   package Exit_Code_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Exit_Code_Node);

    package Environment_Vectors is new Ada.Containers.Vectors
      (Index_Type => Positive, Element_Type => Environment_Node);

   --  Command tree node.  Access-chained for arbitrary depth (no registry
   --  caps).  Child vectors keep REGISTRATION ORDER (REQ-IRJSON-003).  The
   --  child-command vector instantiates on the access-to-incomplete view
   --  before the full record (the standard recursive-type pattern; the
   --  provider element is a mere access value).
   type Command_Node;
   type Command_Ptr is access Command_Node;

   package Command_Ptr_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Command_Ptr);

   type Command_Node is record
       --  Standalone (root-declared) environment entries
       --  (2026-09-24 amendment, REQ-IRJSON-013); the DUMP carries
       --  them on the root command node ("x-aclida-environments")
       --  and the renderer surfaces them on every page's ENVIRONMENT
       --  section (parity: the help pipeline documents them on every
       --  command's help).
       Environments     : Environment_Vectors.Vector;
      --  name / description / longDescription (REQ-IRJSON-003).
      Name             : Unbounded_String;
      Description      : Unbounded_String;
      Long_Description : Unbounded_String;
      Aliases          : String_Vectors.Vector;   --  registration order
      Hidden           : Boolean    := False;     --  page excluded (§4.6 r10)
      Deprecated       : Boolean    := False;
      Deprecation_Message : Unbounded_String;
      --  parsingMode = "direct" / "topic" (Mode_Is_Topic pairs with
      --  Mode_Is_Direct False; §4.6 rows 12-13).
      Mode_Is_Direct   : Boolean    := False;
      Mode_Is_Topic    : Boolean    := False;
      Options          : Option_Vectors.Vector;   --  own, registration order
      Arguments        : Argument_Vectors.Vector; --  own, registration order
      Subcommands      : Command_Ptr_Vectors.Vector;  --  registration order
      Exit_Codes       : Exit_Code_Vectors.Vector;    --  declaration order
      --  x-aclida-envNames roll-up, dump order (REQ-IRJSON-006,
      --  §4.6 row 38): ENVIRONMENT fallback entries.
      Env_Names        : String_Vectors.Vector;
      --  Tolerated unknown x-aclida-* members under this node (§3.5;
      --  surfaced by --verbose).
      Unknown_X_Count  : Natural    := 0;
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
      Opencli_Version : Unbounded_String;
      Schema_Version  : Unbounded_String;
      Title           : Unbounded_String;   --  info.title (§4.6 row 1)
      Summary         : Unbounded_String;   --  info.summary (row 2: unused)
      Version         : Unbounded_String;   --  info.version (row 3)
      Env_Prefix_Present : Boolean := False;  --  info.x-aclida-env-prefix
                                              --  (row 4: presence only)
      Authors         : String_Vectors.Vector;
      Unknown_Member_Warnings : String_Vectors.Vector;
      Root            : Command_Ptr := null;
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
   function Chain_Of
     (Dump : Document; Node : Command_Ptr) return Command_Ptr_Vectors.Vector
   with Pre => Node /= null;

   --  Returns the non-hidden child commands of Node in registration order
   --  (the pages to generate and the SUBCOMMANDS/SEE ALSO references).
   --
   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-010)
   function Visible_Subcommands
     (Node : Command_Ptr) return Command_Ptr_Vectors.Vector
   with
     Pre  => Node /= null,
     Post => (for all Child_Ptr of Visible_Subcommands'Result =>
                not Child_Ptr.all.Hidden);

   --  Derives the SYNOPSIS/OPTIONS value placeholder for Option (§4.6 row
   --  19, §4.3 SYNOPSIS): the holder name stripped of non-name characters
   --  and upper-cased, or the "VALUE" fallback; brackets/ellipsis and the
   --  \fI..\fR wrapping are renderer decisions ("..." when Value_Max > 1).
   --
   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-008)
   function Option_Value_Placeholder
     (Option : Option_Node) return Unbounded_String;

   --  Derives the positional placeholder for Argument (§4.6 rows 30-32,
   --  §4.3 SYNOPSIS): same strip/upper/VALUE-fallback rule.  Bracketing
   --  (required <=> no brackets) and the variadic ellipsis are renderer
   --  decisions.
   --
   --  @relation(FUNC-MAN-006)
   function Argument_Placeholder
     (Argument : Argument_Node) return Unbounded_String;

end Aclida_Man.Model;
