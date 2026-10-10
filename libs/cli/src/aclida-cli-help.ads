-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Help Pipeline IR Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help
--
--  Purpose:
--    Central type definitions for the help pipeline introduced by
--    HELP-PIPELINE-REDESIGN.  Defines the typed Intermediate Representation
--    (IR) consumed by Help.Builder and Help.Renderer.
--
--  Responsibilities:
--    * Define Section_Kind enum (14 canonical values - new pipeline IR)
--    * Define Annotation, Definition_Entry, Section_Content IR records
--    * Define Section_Group, Help_Section IR records and the opaque,
--      heap-owning Help_Document handle
--    * Define Renderer_Func access type (shared by Root_Command and Renderer)
--    * Define Example_Entry and the example vector shared with Root_Command
--    * Define Get_Arity_Description and Get_Option_Arity_Description, the
--      arity-annotation composers consulted by Help.Builder
--
--  Design Notes:
--    The legacy surface (Help.Format Formatters, Help_Format, Help_Template,
--    Help_Config, Help_Text, the registry-based Generate_Help overloads and
--    the Format_Argument / Format_Option_Or_Flag / Format_Flag helpers) was
--    deleted by Track 2 / W2-RL (A20): its by-value 12-31 MB IR temporaries
--    overflowed an 8 MiB caller stack.  The production path is
--    Root_Command.Generate_Help -> Help.Builder + Help.Renderer, and the
--    man-page / Markdown exporters live in aclida-doc (ADR-0024/0025).
--
--    The document type is an opaque limited owning handle (Track 2 / A22):
--    the 12-31 MB IR lives on the heap behind it, `Help.Free` releases it
--    exactly once, and the full IR is reachable only from this package's
--    private part, its child bodies and Aclida.CLI.Help.Test_Seam.
--
--    SPARK note: access types (Renderer_Func, the handle's IR pointer) are
--    declared in this package spec.  The SPARK_Mode aspect is applied at the
--    package level; individual declarations that are incompatible with SPARK
--    (Help.Free, the allocation in Help.Builder) are isolated with
--    SPARK_Mode => Off per tech-spec section 5.
--
--  External Effects: Help.Free deallocates the owned IR; type definitions
--    otherwise have none.
--  Thread Safety: Not applicable (single-owner handle, type definitions)
--  SPARK Status: SPARK_Mode => On; Renderer_Func access type is a SPARK_Mode
--    island Off in callers (Help.Renderer) per tech-spec section 5.
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-015)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)
--    @relation(FUNC-HELP-010)
--    @relation(FUNC-HELP-012)
--    @relation(FUNC-SHELL-002-E)
--    @relation(FUNC-ENV-010)
--    @relation(FUNC-ENV-011)
--
--  ADR References:
--    ADR-0003: SPARK Gold target for core
--    ADR-0006: Generic string abstraction (String_Type mandate)

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida_Cli_Config;
with String_Types; use String_Types;

package Aclida.CLI.Help
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Args renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;

   ---------------------------------------------------------------------------
   --  Section Kind Enumeration (14 canonical values)
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004) @relation(REQ-TOPIC-005)
   --
   --  These are the section types of the new pipeline IR.
   --  Section_Header and Section_Usage are mandatory.  All others are
   --  optional and may be hidden via Root_Command.Hide_Section.
   ---------------------------------------------------------------------------

   type Section_Kind is
     (Section_Header,                 --  app + version + authors (root only)
      Section_Usage,                  --  "Usage: path [OPTIONS] [COMMAND]"
      Section_Description,            --  short or long description (long preferred)
      Section_Positional_Arguments,   --  table of positional arguments
      Section_Options,                --  table of own options/flags (with categories)
      Section_Inherited_Options,      --  table of inheritable options from ancestors
      Section_Subcommands,            --  table of subcommands grouped by category
      Section_Topics,                 --  help-only topics (when any) @relation(REQ-TOPIC-005)
      Section_Environment_Variables,  --  env-name -> option summary
      Section_Exit_Codes,             --  declared exit codes, ascending by code @relation(REQ-EXIT-006)
      Section_Examples,               --  optional examples block (when present)
      Section_See_Also,               --  optional cross-reference block (when present)
      Section_Epilogue,               --  free-form text at bottom (root only)
      Section_Custom);                --  user-injected section

   ---------------------------------------------------------------------------
   --  Annotation Types
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008) @relation(FUNC-SHELL-002-E)
   --
   --  Discriminated records so renderers can reorder, suppress, or restyle
   --  annotations without re-parsing pre-formatted strings.
   ---------------------------------------------------------------------------

   --  Canonical build order of an entry's annotations (FUNC-HELP-021):
   --  Arity, Repeatable, Delimiters, Default, Allowed, Env, Deprecated.
   --  Annot_Default_Value also carries a display-only default hint
   --  (Get_Default_Display, FUNC-HELP-020).
   --  @relation(FUNC-ENV-011) @relation(FUNC-HELP-015) @relation(FUNC-HELP-020) @relation(FUNC-HELP-021)
   type Annotation_Kind is
     (Annot_Default_Value,           --  [default: 8080] / [default: <hint>]
      Annot_Arity,                   --  (required, 1 or more values)
      Annot_Repeatable,              --  (repeatable)  -- FUNC-HELP-015
      Annot_Delimiters,              --  (values separated by ',' or ';')  -- FUNC-HELP-021
      Annot_Allowed_Values,          --  Allowed: foo|bar|baz
      Annot_Allowed_Values_Detailed, --  Allowed: (aligned per-value + descriptions)
      Annot_Env,                     --  [env: VAR, sensitive, empty value accepted]
      Annot_Deprecated,              --  (DEPRECATED: use --new-flag)
      Annot_Sensitive);              --  [sensitive] (value is redacted in help/errors)

   type Annotation (Kind : Annotation_Kind := Annot_Default_Value) is record
      case Kind is
         when Annot_Default_Value
            | Annot_Arity
            | Annot_Repeatable
            | Annot_Delimiters
            | Annot_Allowed_Values
            | Annot_Deprecated
            | Annot_Sensitive
         =>
            --  Annot_Delimiters: the raw declared delimiter set (canonical
            --  first); renderers quote and join it (FUNC-HELP-021)
            Text : String_Type;

         when Annot_Allowed_Values_Detailed =>
            --  Structured per-value help text for constrained enumerations that
            --  register at least one value description (FUNC-CE-002).  Carried
            --  through the IR as a vector of (Label, Description) pairs rather
            --  than a pre-formatted multi-line string, so each renderer aligns
            --  and styles the block itself.
            Details : Aclida.CLI.Arguments.Allowed_Value_Details;

         when Annot_Env =>
            Env_Name     : String_Type;
            Is_Sensitive : Boolean;
            Allow_Empty  : Boolean;
            --  When True, renderers omit "env: NAME" from the annotation text
            --  (used in the Environment_Variables section where the name is
            --  already displayed in the left column).
            Hide_Name    : Boolean := False;
      end case;
   end record;

   --  Element-by-element comparison of two detail vectors (Label + Description).
   function Details_Equal (Left, Right : Aclida.CLI.Arguments.Allowed_Value_Details) return Boolean;

   function Annotations_Equal (Left, Right : Annotation) return Boolean
   is (Left.Kind = Right.Kind
       and then (case Left.Kind is
                   when Annot_Env                     =>
                     Left.Env_Name = Right.Env_Name
                     and then Left.Is_Sensitive = Right.Is_Sensitive
                     and then Left.Allow_Empty = Right.Allow_Empty
                     and then Left.Hide_Name = Right.Hide_Name,
                   when Annot_Allowed_Values_Detailed => Details_Equal (Left.Details, Right.Details),
                   when others                        => Left.Text = Right.Text));

   Max_Annotations_Per_Entry : constant := Aclida_Cli_Config.Max_Annotations_Per_Entry;

   package Annotation_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Annotation, "=" => Annotations_Equal);

   subtype Annotation_List is Annotation_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Definition Entry  @relation(FUNC-HELP-001)
   --
   --  One row in a definition list (option, argument, subcommand, env var).
   ---------------------------------------------------------------------------

   type Definition_Entry is record
      Left_Column   : String_Type;    --  e.g. "-v, --[no-]verbose <VALUE>"
      Right_Column  : String_Type;    --  description (raw, unwrapped)
      Annotations   : Annotation_List (Max_Annotations_Per_Entry);
      Is_Deprecated : Boolean;
      Is_Hidden     : Boolean;        --  filtered by builder; carried for completeness
   end record;

   function Definition_Entries_Equal (Left, Right : Definition_Entry) return Boolean
   is (Left.Left_Column = Right.Left_Column
       and then Left.Is_Deprecated = Right.Is_Deprecated
       and then Left.Is_Hidden = Right.Is_Hidden);

   Max_Entries_Per_Section : constant := Aclida_Cli_Config.Max_Entries_Per_Section;

   package Definition_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Definition_Entry,
        "="          => Definition_Entries_Equal);

   subtype Definition_List is Definition_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Section Group  @relation(FUNC-HELP-009) @relation(FUNC-HELP-012)
   --
   --  Definition entries grouped under a sub-header (used for category
   --  grouping inside Options / Subcommands sections).
   --
   --  Ordering policy: builder sorts groups by (Display_Priority ascending,
   --  Title ascending).  The uncategorised group (Title = "") is placed
   --  first regardless of priority (clap-like order).
   ---------------------------------------------------------------------------

   type Section_Group is record
      Title            : String_Type;       --  e.g. "Package Commands:" or "" uncategorised
      Description      : String_Type;       --  category description (FUNC-HELP-012)
      Display_Priority : Integer := 0;      --  group-ordering hint, lower = earlier
      Entries          : Definition_List (Max_Entries_Per_Section);
      --  Entries dropped once Entries is at capacity.  The builder reserves
      --  the last slot for a visible "... N more" marker and keeps this
      --  count so the marker shows the exact number (C12).  Equality of
      --  groups ignores it (Section_Groups_Equal).
      Overflow_Count   : Natural := 0;
      --  Non-display identity of the explicit overflow group (Q13).  The
      --  builder looks the overflow group up by this flag, never by its
      --  (translated) title, so an application category whose title equals
      --  the overflow title stays a normal category.
      Is_Overflow      : Boolean := False;
   end record;

   function Section_Groups_Equal (Left, Right : Section_Group) return Boolean
   is (Left.Title = Right.Title);

   Max_Groups_Per_Section : constant := Aclida_Cli_Config.Max_Groups_Per_Section;

   package Group_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Section_Group,
        "="          => Section_Groups_Equal);

   subtype Group_List is Group_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Section Content (discriminated)
   --
   --  A section carries one of three content shapes.  Discriminated records
   --  let the renderer dispatch on shape rather than on Section_Kind heuristics.
   ---------------------------------------------------------------------------

   type Section_Content_Kind is (Content_Free_Text, Content_Definition_List, Content_Group_List);

   --  Content_Group_List: definition lists grouped under a sub-header; used
   --  for category grouping inside Options / Subcommands (FUNC-HELP-009).

   type Section_Content (Kind : Section_Content_Kind := Content_Free_Text) is record
      case Kind is
         when Content_Free_Text =>
            Text           : String_Type;  --  preserved as-is; renderer wraps if Wrap_On_Render
            Wrap_On_Render : Boolean;      --  False = epilogue-style preservation

         when Content_Definition_List =>
            Entries : Definition_List (Max_Entries_Per_Section);

         when Content_Group_List =>
            Groups : Group_List (Max_Groups_Per_Section);
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Help Section  @relation(FUNC-HELP-001)
   --
   --  One section in the new pipeline IR.
   ---------------------------------------------------------------------------

   type Help_Section is record
      Kind        : Section_Kind;
      Title       : String_Type;    --  "" -> renderer chooses the implicit title
      Description : String_Type;    --  optional pre-list explanatory text
      Visible     : Boolean;        --  Hide_Section flips this to False
      Content     : Section_Content;
   end record;

   function Help_Sections_Equal (Left, Right : Help_Section) return Boolean
   is (Left.Kind = Right.Kind);

   ---------------------------------------------------------------------------
   --  Help Document (root of the IR)  @relation(FUNC-HELP-001)
   --
   --  Fully self-contained: once built, neither the renderer nor a section-
   --  renderer override needs to touch Root_Command or Command_Registry.
   ---------------------------------------------------------------------------

   Max_Sections : constant := Aclida_Cli_Config.Max_Sections;

   ---------------------------------------------------------------------------
   --  Help Document Handle (opaque)  @relation(FUNC-HELP-001)
   --
   --  Application-visible type for a help document.  It is a SMALL limited
   --  handle that owns the heap-allocated IR: an application can neither
   --  copy it (limited) nor see its components, and cannot declare the
   --  12-31 MB IR on its stack by accident.  The builder allocates the IR,
   --  and exactly one Free releases it (Track 2 / A22, W2-RL2).
   --
   --  Ownership contract:
   --    * Build_Help_Document fills the handle and allocates its IR;
   --    * Free (Document) deallocates the IR and leaves the handle empty,
   --      so calling it twice is harmless (idempotent);
   --    * copying a handle is impossible by construction; passing it to
   --      Builder / Renderer passes the handle, never the IR by copy.
   --
   --  The full IR view (Help_Document_IR) is reachable only inside this
   --  package's body, its child bodies (Builder, Renderer) and the internal
   --  test seam Aclida.CLI.Help.Test_Seam, which is compiled by the test
   --  project (libs/cli/tests/src) and is never shipped in the library.
   --
   --  The document-sized Section_Vector and its formal-vector instance are
   --  declared in the private part below (Track 2 / A23, W2-RL-005): an
   --  application can neither declare nor name them, so a 12-31 MB help
   --  document cannot be placed on an application stack by accident.
   ---------------------------------------------------------------------------

   type Help_Document is limited private;

   --  True when Document owns a built help IR; False for a never-built or
   --  already-freed handle.  Operations that read the IR (Help.Renderer.
   --  Render first) declare `Pre => Is_Built (Document)` so an invalid
   --  handle fails an assertion instead of dereferencing null.
   --
   --  @param Document The handle to inspect
   --  @return True when the handle owns a built IR
   function Is_Built (Document : Help_Document) return Boolean;

   --  Release the heap IR owned by Document.  Idempotent: a handle with no
   --  IR (never built, or already freed) is left unchanged, and after the
   --  call Is_Built (Document) is False (asserted by the release tests).
   --
   --  @param Document The owning handle to release
   procedure Free (Document : in out Help_Document)
     with SPARK_Mode => Off;

   ---------------------------------------------------------------------------
   --  Renderer Function Type  @relation(FUNC-HELP-004)
   --
   --  Access-to-function for per-section renderer overrides.
   --  Declared here so Root_Command (stores the map) and Help.Renderer
   --  (calls the overrides) share the same type without a package cycle.
   --
   --  SPARK note: calls through Renderer_Func are inside SPARK_Mode => Off
   --  islands in Help.Renderer per tech-spec section 5 (R4).
   ---------------------------------------------------------------------------

   type Renderer_Func is access function (Section : Help_Section; Width : Positive) return String_Type;

   ---------------------------------------------------------------------------
   --  Example Entries
   --
   --  The example vector is part of the Help IR and is shared with
   --  Root_Command (Add_Example / Get_Examples).  The production Builder
   --  renders it into Section_Examples.
   ---------------------------------------------------------------------------

   type Example_Entry is record
      Description : String_Type;
      Command     : String_Type;
   end record;

   function Examples_Equal (Left, Right : Example_Entry) return Boolean
   is (Left.Command = Right.Command);

   Max_Examples : constant := Aclida_Cli_Config.Max_Examples;

   package Example_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Example_Entry, "=" => Examples_Equal);

   subtype Example_Vector is Example_Vectors.Vector;

   function Example_Count (Examples : Example_Vector) return Natural
   is (Natural (Example_Vectors.Length (Examples)));

   --  Create an example entry.
   --  @relation(FUNC-HELP-003)
   function Make_Example (Description : String_Type; Command : String_Type) return Example_Entry
   with
     Post =>
       To_Latin_1 (Make_Example'Result.Description) = To_Latin_1 (Description)
       and then To_Latin_1 (Make_Example'Result.Command) = To_Latin_1 (Command);

   ---------------------------------------------------------------------------
   --  Arity Annotation Composer
   --
   --  Consulted by Help.Builder (Get_Option_Arity_Description for options,
   --  Get_Arity_Description for positionals and environment entities).
   ---------------------------------------------------------------------------

   --  Returns human-readable arity description (positional arguments and
   --  environment entities: the arity counts the total value count).
   --  @relation(FUNC-HELP-005)
   function Get_Arity_Description (Arity : Ari.Arity) return String_Type;

   --  Returns the help arity annotation of an OPTION (FUNC-HELP-005).
   --
   --  For options the arity is the value count of one occurrence and the
   --  presence requirement is the separate Required declaration, so the
   --  annotation combines both:
   --    * Required cases reuse the existing required wording (bare
   --      "(required)" for exactly one value).
   --    * A non-required option taking exactly one value yields Empty_String
   --      (no annotation).
   --    * Other non-required cases use the per-occurrence wordings
   --      "(exactly {0} values)", "(1 or more values)", "(at least {0}
   --      values)" and "({0} to {1} values)" (ctxt "annotation").
   --  Minimum-0 arities are unreachable for options (factory precondition);
   --  they fall back to Get_Arity_Description for totality.
   --
   --  @param Arity    The option's per-occurrence arity
   --  @param Required The option's Required declaration (Args.Is_Required)
   --  @return The annotation text, or Empty_String when none applies
   --  @relation(FUNC-HELP-005)
   function Get_Option_Arity_Description (Arity : Ari.Arity; Required : Boolean) return String_Type;

private

   ---------------------------------------------------------------------------
   --  Section vector (private)
   --
   --  A Section_Vector holds Max_Sections full Help_Section records: 12 MB on
   --  the standard backend, 31 MB on vss.  It is the document-sized object
   --  that must never be declarable by an application, so the formal-vector
   --  instance and its subtype live here, not in the visible part (Track 2 /
   --  A23, W2-RL-005).  Only the owning handle, Help.Builder, Help.Renderer
   --  and the test-project seam can name it.
   ---------------------------------------------------------------------------

   package Section_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Help_Section, "=" => Help_Sections_Equal);

   subtype Section_Vector is Section_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Full IR (private)
   --
   --  The actual document record.  Its size is 12-31 MB depending on the
   --  anystrings backend, so it only ever lives on the heap; the handle is
   --  the only application-visible part.  Sections is aliased so the internal
   --  test seam can hand the public vector type to the tests by reference.
   ---------------------------------------------------------------------------

   type Help_Document_IR is record
      Sections : aliased Section_Vector (Max_Sections);  --  ordered
      Width    : Positive;                               --  target rendering width
      App_Name : String_Type;                            --  carried for renderer convenience
   end record;

   type Help_Document_IR_Access is access Help_Document_IR;

   type Help_Document is limited record
      IR : Help_Document_IR_Access := null;
   end record;

   --  Live-document counter observed by the internal test seam.  It is
   --  incremented when the builder allocates an IR and decremented by Free,
   --  so the exception-safety test can prove no document survives a raising
   --  section renderer (W2-RL2 R1).
   Live_Help_Documents : Natural := 0;

   --  Live merged-definition-list counter (Track 2 / A23).  The renderer
   --  builds one temporary Definition_List per entries section / group to
   --  merge annotations into the right column; the seam observes the counter
   --  so the tests can prove the list is released on the normal path and on
   --  a raising custom section renderer.  The list object is document-group
   --  sized (tens of KB), so it is heap-allocated and released explicitly.
   Live_Merged_Lists : Natural := 0;

   procedure Note_Document_Allocated with SPARK_Mode => Off;
   procedure Note_Document_Freed with SPARK_Mode => Off;
   procedure Note_Merged_List_Allocated with SPARK_Mode => Off;
   procedure Note_Merged_List_Freed with SPARK_Mode => Off;

end Aclida.CLI.Help;
