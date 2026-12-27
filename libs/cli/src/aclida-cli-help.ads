-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Help Pipeline Public Facade and IR Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help
--
--  Purpose:
--    Public pull facade over a built help document plus the type definitions
--    of the help pipeline introduced by HELP-PIPELINE-REDESIGN.  A custom
--    section renderer receives the owning Help_Document handle and a section
--    position, and pulls the content through the total query functions below;
--    the IR records themselves are private (Track 2 A23 / ADR-0036).
--
--  Responsibilities:
--    * Define Section_Kind enum (14 canonical values - new pipeline IR)
--    * Define the public Annotation and Definition_Entry readers (their
--      constructors are private, decision C) and the
--      section/group/entry index subtypes
--    * Define the public query facade (Section_Count, Kind_Of, Title_Of,
--      Group_Count, Entry_At, ...) over a built document
--    * Define the opaque, heap-owning Help_Document handle
--    * Define the v2 Renderer_Func access type (shared by Root_Command and
--      Renderer) returning an Aclida.Terminal.Terminal_Buffer
--    * Define Example_Entry and the example vector shared with Root_Command
--    * Define Get_Arity_Description and Get_Option_Arity_Description, the
--      arity-annotation composers consulted by Help.Builder
--    * Define Help_Layout and Help_Styles, the per-root layout and palette
--      the builder copies into the document, and Default_Help_Layout /
--      Default_Help_Styles
--    * Expose Layout_Of / Styles_Of, the snapshot queries a custom section
--      renderer reads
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
--    private part, its child bodies, the private child
--    Aclida.CLI.Help.List_Layout and the test-project seams
--    (Aclida.CLI.Help.Test_Seam, Aclida.CLI.Help.Builder.Test_Seam), which
--    are compiled by the test project and never shipped (ADR-0036).
--
--    The document snapshots the root's Help_Layout and Help_Styles and the
--    current terminal capabilities when it is built (llr_19_config.3 / .13,
--    plan P3/P9): Layout_Of and Styles_Of return the copies, and the
--    renderer lays out and styles from the document, never from a fresh
--    capability read or a process-global palette.
--
--    The IR records (Help_Section, Section_Content, Section_Group, Group_List,
--    Definition_List) and the definition-list layout primitives are private
--    (llr_12_help.28): an application reads a built document only through the
--    query functions below, so nothing larger than a Definition_Entry (at
--    most 8 KiB, llr_12_help.27) crosses a public help contract.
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
--    island Off in callers (Help.Renderer) per tech-spec section 5.  The
--    query functions carry the Pre/Post contracts of tech-spec section 5.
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
--    ADR-0045: UTF-8 string representation (UTF_8_String)
--    ADR-0036: Help extension contract as a pull facade over the owning handle

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.Defaults;
with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with Aclida_Cli_Config;
private with Aclida.UTF_8_Storage;
private with Termicap.Capabilities;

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

   --  The UTF-8 text of an annotation is private (ADR-0045 A9), in a nested
   --  package as for Allowed_Value_Detail: clients reach it through Text_Of,
   --  Env_Name_Of; their constructors are private (decision C).
   package Annotation_Texts is
      type Annotation_Text is private;

      function Make_Text (Value : Aclida.UTF_8.UTF_8_String) return Annotation_Text;

      function Value_Of (Item : Annotation_Text) return Aclida.UTF_8.UTF_8_String;

   private

      type Annotation_Text is record
         Value : Aclida.UTF_8_Storage.Stored_String;
      end record;

      function Make_Text (Value : Aclida.UTF_8.UTF_8_String) return Annotation_Text
      is ((Value => Aclida.UTF_8_Storage.To_Stored (Value)));

      function Value_Of (Item : Annotation_Text) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Value));

   end Annotation_Texts;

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
            Text : Annotation_Texts.Annotation_Text;

         when Annot_Allowed_Values_Detailed =>
            --  Structured per-value help text for constrained enumerations that
            --  register at least one value description (FUNC-CE-002).  Carried
            --  through the IR as a vector of (Label, Description) pairs rather
            --  than a pre-formatted multi-line string, so each renderer aligns
            --  and styles the block itself.
            Details : Aclida.CLI.Arguments.Allowed_Value_Details;

         when Annot_Env =>
            Env_Name     : Annotation_Texts.Annotation_Text;
            Is_Sensitive : Boolean;
            Allow_Empty  : Boolean;
            --  When True, renderers omit "env: NAME" from the annotation text
            --  (used in the Environment_Variables section where the name is
            --  already displayed in the left column).
            Hide_Name    : Boolean := False;
      end case;
   end record;

   --  The text of a text annotation (every kind but Annot_Env and
   --  Annot_Allowed_Values_Detailed).
   --
   --  @param Item The annotation to read
   --  @return The UTF-8 text of Item
   function Text_Of (Item : Annotation) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind /= Annot_Env and then Item.Kind /= Annot_Allowed_Values_Detailed;

   --  The environment variable name of an Annot_Env annotation.
   --
   --  @param Item The annotation to read
   --  @return The UTF-8 environment variable name of Item
   function Env_Name_Of (Item : Annotation) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Annot_Env;

   --  Element-by-element comparison of two detail vectors (Label + Description).
   --  The Post is the logical characterisation: the formal-vector instance
   --  below needs "=" on Annotation to be an equivalence relation, and that
   --  property is carried through this function.
   function Details_Equal (Left, Right : Aclida.CLI.Arguments.Allowed_Value_Details) return Boolean
   with
     Post =>
       Details_Equal'Result
       = (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Length (Left)
          = Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Length (Right)
          and then (for all I in 1 .. Natural (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Length (Left)) =>
                      Aclida.CLI.Arguments.Label_Of
                        (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Element (Left, I))
                      = Aclida.CLI.Arguments.Label_Of
                          (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Element (Right, I))
                      and then Aclida.CLI.Arguments.Description_Of
                                 (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Element (Left, I))
                               = Aclida.CLI.Arguments.Description_Of
                                   (Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Element (Right, I))));

   function Annotations_Equal (Left, Right : Annotation) return Boolean
   is (Left.Kind = Right.Kind
       and then (case Left.Kind is
                   when Annot_Env                     =>
                     Env_Name_Of (Left) = Env_Name_Of (Right)
                     and then Left.Is_Sensitive = Right.Is_Sensitive
                     and then Left.Allow_Empty = Right.Allow_Empty
                     and then Left.Hide_Name = Right.Hide_Name,
                   when Annot_Allowed_Values_Detailed => Details_Equal (Left.Details, Right.Details),
                   when others                        => Text_Of (Left) = Text_Of (Right)));

   Max_Annotations_Per_Entry : constant := Aclida_Cli_Config.Max_Annotations_Per_Entry;

   package Annotation_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Annotation, "=" => Annotations_Equal);

   subtype Annotation_List is Annotation_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Definition Entry  @relation(FUNC-HELP-001)
   --
   --  One row in a definition list (option, argument, subcommand, env var).
   --  It stays a public value: it is the unit a custom renderer formats, it
   --  is at most 8 KiB on every backend (llr_12_help.27), and Entry_At
   --  returns it by value.
   ---------------------------------------------------------------------------

   --  The two column texts of a definition entry are private UTF-8 (ADR-0045
   --  A9), in a nested package as for Allowed_Value_Detail.
   package Entry_Texts is
      type Entry_Columns is private;

      function Make_Columns (Left_Column, Right_Column : Aclida.UTF_8.UTF_8_String) return Entry_Columns;

      function Left_Of (Item : Entry_Columns) return Aclida.UTF_8.UTF_8_String;

      function Right_Of (Item : Entry_Columns) return Aclida.UTF_8.UTF_8_String;

   private

      type Entry_Columns is record
         Left_Column  : Aclida.UTF_8_Storage.Stored_String;
         Right_Column : Aclida.UTF_8_Storage.Stored_String;
      end record;

      function Make_Columns (Left_Column, Right_Column : Aclida.UTF_8.UTF_8_String) return Entry_Columns
      is ((Left_Column  => Aclida.UTF_8_Storage.To_Stored (Left_Column),
           Right_Column => Aclida.UTF_8_Storage.To_Stored (Right_Column)));

      function Left_Of (Item : Entry_Columns) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Left_Column));

      function Right_Of (Item : Entry_Columns) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Right_Column));

   end Entry_Texts;

   type Definition_Entry is record
      Columns       :
        Entry_Texts.Entry_Columns;  --  Left and Right column texts, read through Left_Column_Of / Right_Column_Of
      Annotations   : Annotation_List (Max_Annotations_Per_Entry);
      Is_Deprecated : Boolean;
      Is_Hidden     : Boolean;        --  filtered by builder; carried for completeness
   end record;

   --  The left column text of Entry (e.g. "-v, --[no-]verbose <VALUE>").
   --
   --  @param Entry The entry to read
   --  @return The UTF-8 left column text
   function Left_Column_Of (Item : Definition_Entry) return Aclida.UTF_8.UTF_8_String;

   --  The right column text of Entry (the raw, unwrapped description).
   --
   --  @param Entry The entry to read
   --  @return The UTF-8 right column text
   function Right_Column_Of (Item : Definition_Entry) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Help bounds  @relation(FUNC-HELP-001)
   --
   --  Configuration bounds that also bound the Post of every query below.
   --  Max_Sections is declared here (not with the private IR) because the
   --  public Section_Index subtype constrains to it.
   ---------------------------------------------------------------------------

   Max_Entries_Per_Section : constant := Aclida_Cli_Config.Max_Entries_Per_Section;
   Max_Groups_Per_Section  : constant := Aclida_Cli_Config.Max_Groups_Per_Section;
   Max_Sections            : constant := Aclida_Cli_Config.Max_Sections;

   ---------------------------------------------------------------------------
   --  Section Content Kind
   --
   --  The shape of a section's content.  Kept public for renderers that care
   --  about the distinction (e.g. to print a sub-heading only for real groups).
   ---------------------------------------------------------------------------

   type Section_Content_Kind is (Content_Free_Text, Content_Definition_List, Content_Group_List);

   ---------------------------------------------------------------------------
   --  Index subtypes  @relation(FUNC-HELP-004)
   --
   --  A position is the identity a custom renderer is handed: unique, and
   --  every query precondition is a bound check provable from Section_Count's
   --  Post (tech spec section 4.2).
   ---------------------------------------------------------------------------

   subtype Section_Index is Positive range 1 .. Max_Sections;            --  position of a section in a document
   subtype Group_Index is Positive range 1 .. Max_Groups_Per_Section;  --  position of a group in a section
   subtype Entry_Index is Positive range 1 .. Max_Entries_Per_Section; --  position of an entry in a group

   --  Number of entries of a group: the configuration bound is carried by the
   --  subtype, so that it holds of every result without a postcondition
   --  conjunct that the provers would have to derive from the heap IR.
   subtype Entry_Total is Natural range 0 .. Max_Entries_Per_Section;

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
   --  package's private part, its child bodies (Builder, Renderer), the
   --  private child Aclida.CLI.Help.List_Layout and the test-project seams
   --  Aclida.CLI.Help.Test_Seam / Aclida.CLI.Help.Builder.Test_Seam, which
   --  are compiled by the test project (libs/cli/tests/src) and are never
   --  shipped in the library.
   --
   --  The document-sized Section_Vector and its formal-vector instance are
   --  also declared in the private part below (Track 2 / A23, W2-RL-005):
   --  an application can neither declare nor name them, so a 12-31 MB help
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
   --  Help Layout  @relation(FUNC-HELP-001)
   --
   --  Range-constrained layout knobs (llr_19_config.3): one Help_Layout per
   --  root command, copied into the help document when the document is built,
   --  so a layout set afterwards does not affect that document.
   ---------------------------------------------------------------------------

   subtype Help_Indent is Natural range 0 .. 16;
   subtype Help_Column_Gap is Positive range 1 .. 8;
   subtype Help_Cap_Percent is Positive range 10 .. 90;

   type Help_Layout is record
      Indent                  : Help_Indent := Aclida.Defaults.Default_Indent;
      Column_Gap              : Help_Column_Gap := Aclida.Defaults.Default_Column_Gap;
      Left_Column_Cap_Percent : Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent;
   end record;

   --  The framework default help layout: indent 2, column gap 2 and a
   --  left-column cap of 40 percent of the help width.
   Default_Help_Layout : constant Help_Layout := (others => <>);

   ---------------------------------------------------------------------------
   --  Help Styles  @relation(FUNC-HELP-001)
   --
   --  The thirteen help style roles (llr_19_config.13): one Help_Styles per
   --  root command, copied into the help document when the document is built.
   ---------------------------------------------------------------------------

   type Help_Styles is record
      Section_Header        : Aclida.Style.Style_Type;
      Usage_Prefix          : Aclida.Style.Style_Type;
      Literal               : Aclida.Style.Style_Type;
      Placeholder           : Aclida.Style.Style_Type;
      Placeholder_Delimiter : Aclida.Style.Style_Type;
      Command_Name          : Aclida.Style.Style_Type;
      Required_Marker       : Aclida.Style.Style_Type;
      Default_Annotation    : Aclida.Style.Style_Type;
      Allowed_Annotation    : Aclida.Style.Style_Type;
      Env_Annotation        : Aclida.Style.Style_Type;
      Deprecated_Annotation : Aclida.Style.Style_Type;
      Number_Value          : Aclida.Style.Style_Type;
      String_Value          : Aclida.Style.Style_Type;
   end record;

   --  Returns the default help palette: bold Section_Header and Usage_Prefix;
   --  bright-blue+bold Literal and Command_Name; bright magenta Placeholder;
   --  bright yellow Placeholder_Delimiter; yellow+bold Required_Marker and
   --  Deprecated_Annotation; dim Default_/Allowed_/Env_Annotation; yellow
   --  Number_Value; green String_Value.
   --  @return The default help palette
   function Default_Help_Styles return Help_Styles
   with Global => null;

   ---------------------------------------------------------------------------
   --  Document-level queries (pull facade)  @relation(FUNC-HELP-004)
   --
   --  Total read-only accessors over a built document, the surface a custom
   --  section renderer (Renderer_Func) pulls its content through.  Each
   --  function is total under its precondition and has no side effect.
   ---------------------------------------------------------------------------

   --  Number of sections in a built document (hidden sections are not in the
   --  document: the builder drops them).
   --
   --  @param Document The built handle to read
   --  @return The number of sections, at most Max_Sections
   --  @relation(FUNC-HELP-004)
   function Section_Count (Document : Help_Document) return Natural
   with Pre => Is_Built (Document), Post => Section_Count'Result <= Max_Sections;

   --  Target rendering width the document was built for.
   --
   --  @param Document The built handle to read
   --  @return The positive rendering width
   --  @relation(FUNC-HELP-004)
   function Document_Width (Document : Help_Document) return Positive
   with Pre => Is_Built (Document);

   --  Program name carried by the document (Root_Command.Get_Name).
   --
   --  @param Document The built handle to read
   --  @return The application name
   --  @relation(FUNC-HELP-004)
   function Application_Name (Document : Help_Document) return Aclida.UTF_8.UTF_8_String
   with Pre => Is_Built (Document);

   --  Layout the document was built with, copied from the root command when
   --  the document was built (llr_12_help.22, llr_19_config.3).
   --
   --  @param Document The built handle to read
   --  @return The layout copied from the root command
   --  @relation(FUNC-HELP-004)
   function Layout_Of (Document : Help_Document) return Help_Layout
   with Pre => Is_Built (Document);

   --  Style palette the document was built with, copied from the root command
   --  when the document was built (llr_12_help.22, llr_19_config.13).
   --
   --  @param Document The built handle to read
   --  @return The palette copied from the root command
   --  @relation(FUNC-HELP-004)
   function Styles_Of (Document : Help_Document) return Help_Styles
   with Pre => Is_Built (Document);

   --  Kind of the section at Section (declared before Find_Section: its Post
   --  uses this function).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The kind of the section at Section
   --  @relation(FUNC-HELP-004)
   function Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Kind
   with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

   --  Position of the first section of kind Kind, 0 when the document has
   --  none.
   --
   --  @param Document The built handle to read
   --  @param Kind     The section kind to locate
   --  @return The position of the first section of kind Kind, or 0
   --  @relation(FUNC-HELP-004)
   function Find_Section (Document : Help_Document; Kind : Section_Kind) return Natural
   with
     Pre  => Is_Built (Document),
     Post =>
       Find_Section'Result <= Section_Count (Document)
       and then (Find_Section'Result = 0 or else Kind_Of (Document, Find_Section'Result) = Kind);

   --  True exactly when the document has a section of kind Kind.
   --
   --  @param Document The built handle to read
   --  @param Kind     The section kind to test
   --  @return True when Find_Section (Document, Kind) is non-zero
   --  @relation(FUNC-HELP-004)
   function Has_Section (Document : Help_Document; Kind : Section_Kind) return Boolean
   is (Find_Section (Document, Kind) > 0)
   with Pre => Is_Built (Document);

   ---------------------------------------------------------------------------
   --  Section-level queries (pull facade)  @relation(FUNC-HELP-004)
   --
   --  Total read-only accessors for the section at a position not greater
   --  than Section_Count (Document).  Each function is total under its
   --  precondition and has no side effect.
   ---------------------------------------------------------------------------

   --  Title stored by the builder, already translated through the i18n seam
   --  (empty for Header / Usage / Description / Epilogue).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The section title, or the empty string when none is stored
   --  @relation(FUNC-HELP-004)
   function Title_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String
   with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

   --  Optional pre-list explanatory text (empty when none).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The section description, or the empty string when none
   --  @relation(FUNC-HELP-004)
   function Description_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String
   with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

   --  Visibility flag.  The renderer never calls an override for an invisible
   --  section; a renderer reaching another section through Find_Section
   --  checks it.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The section's visibility flag
   --  @relation(FUNC-HELP-004)
   function Is_Visible (Document : Help_Document; Section : Section_Index) return Boolean
   with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

   --  The shape of the section's content.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The content kind of the section at Section
   --  @relation(FUNC-HELP-004)
   function Content_Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Content_Kind
   with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

   --  Free-text content, as stored (the renderer wraps it when
   --  Is_Wrapped_On_Render; epilogue-style sections are preserved verbatim).
   --
   --  @param Document The built handle to read
   --  @param Section  A free-text position, 1 .. Section_Count (Document)
   --  @return The stored free text
   --  @relation(FUNC-HELP-004)
   function Text_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Content_Kind_Of (Document, Section) = Content_Free_Text;

   --  Whether the default renderer word-wraps the section's free text.
   --
   --  @param Document The built handle to read
   --  @param Section  A free-text position, 1 .. Section_Count (Document)
   --  @return True when the renderer wraps the free text
   --  @relation(FUNC-HELP-004)
   function Is_Wrapped_On_Render (Document : Help_Document; Section : Section_Index) return Boolean
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Content_Kind_Of (Document, Section) = Content_Free_Text;

   --  Groups of a list section (normalised model, tech spec section 4.5):
   --  0 for a free-text section, 1 for a definition-list section, at most
   --  Max_Groups_Per_Section for a group-list section.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @return The number of groups the section exposes
   --  @relation(FUNC-HELP-004)
   function Group_Count (Document : Help_Document; Section : Section_Index) return Natural
   with
     Pre  => Is_Built (Document) and then Section <= Section_Count (Document),
     Post =>
       (case Content_Kind_Of (Document, Section) is
          when Content_Free_Text       => Group_Count'Result = 0,
          when Content_Definition_List => Group_Count'Result = 1,
          when Content_Group_List      => Group_Count'Result <= Max_Groups_Per_Section);

   ---------------------------------------------------------------------------
   --  Group-level queries (pull facade)  @relation(FUNC-HELP-004)
   --
   --  Total read-only accessors for a group position not greater than
   --  Group_Count (Document, Section).  A definition-list section exposes one
   --  untitled group holding its entries (tech spec section 4.5).  Each
   --  function is total under its precondition and has no side effect.
   ---------------------------------------------------------------------------

   --  Group title (empty for the virtual group of a definition-list section).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return The stored group title
   --  @relation(FUNC-HELP-004)
   --  The empty title of a definition-list section is Empty_String itself.
   --  Callers cannot derive Length = 0 from that until anystring gives
   --  Empty_String a Length (Empty_String) = 0 contract (follow-up).
   function Group_Title
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Aclida.UTF_8.UTF_8_String
   with
     Pre  =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section),
     Post => (if Content_Kind_Of (Document, Section) = Content_Definition_List then Group_Title'Result = "");

   --  Group description (empty when none).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return The stored group description
   --  @relation(FUNC-HELP-004)
   function Group_Description
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section);

   --  Group display priority (lower sorts earlier; 0 for the virtual group of
   --  a definition-list section).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return The stored group display priority
   --  @relation(FUNC-HELP-004)
   function Group_Display_Priority
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Integer
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section);

   --  Entries the builder dropped at capacity (the "... N more" marker).
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return The number of dropped entries
   --  @relation(FUNC-HELP-004)
   function Group_Overflow_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section);

   --  True for the builder's explicit overflow group.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return True when the group is the builder's overflow group
   --  @relation(FUNC-HELP-004)
   function Is_Overflow_Group (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Boolean
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section);

   --  Number of entries of the group, at most Max_Entries_Per_Section.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @return The number of entries in the group
   --  @relation(FUNC-HELP-004)
   function Entry_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Entry_Total
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section);

   ---------------------------------------------------------------------------
   --  Entry-level query (pull facade)  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  The entry at Position in Group, by value (at most 8 KiB on every
   --  backend, llr_12_help.27).  Hidden entries are carried as the builder
   --  left them, in the builder's order.
   --
   --  @param Document The built handle to read
   --  @param Section  A position, 1 .. Section_Count (Document)
   --  @param Group    A position, 1 .. Group_Count (Document, Section)
   --  @param Position A position, 1 .. Entry_Count (Document, Section, Group)
   --  @return The stored definition entry
   --  @relation(FUNC-HELP-004)
   function Entry_At
     (Document : Help_Document; Section : Section_Index; Group : Group_Index; Position : Entry_Index)
      return Definition_Entry
   with
     Pre =>
       Is_Built (Document)
       and then Section <= Section_Count (Document)
       and then Group <= Group_Count (Document, Section)
       and then Position <= Entry_Count (Document, Section, Group);

   ---------------------------------------------------------------------------
   --  Renderer Function Type  @relation(FUNC-HELP-004)
   --
   --  Access-to-function for per-section renderer overrides (FUNC-HELP-004),
   --  v2.  Declared here so Root_Command (stores the map) and Help.Renderer
   --  (calls the overrides) share the same type without a package cycle.
   --
   --  Called by Help.Renderer for the visible section at position Section of
   --  a BUILT document, instead of the default layout.  The callback PULLS
   --  the section's content through the query functions of this package and
   --  returns the section's rendered text as a styled buffer whose Text never
   --  contains ANSI escape bytes (ADR-0019); the pipeline materialises styles
   --  against the terminal capabilities.  Document_Width (Document) is the
   --  rendering width.  The handle is valid for the duration of the call only
   --  (mode `in` on a limited type: it cannot be freed, rebuilt, copied or
   --  retained).  Only `'Unchecked_Access` could retain it, and that is
   --  outside the contract.
   --
   --  @param Document The built document handle, valid for this call only
   --  @param Section  The position of the section being rendered
   --  @return The rendered section as a styled, ANSI-free buffer
   --  @relation(FUNC-HELP-004)
   type Renderer_Func is
     access function (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;

   ---------------------------------------------------------------------------
   --  Example Entries
   --
   --  The example entry is part of the Help IR and is shared with
   --  Root_Command (Add_Example).  Examples are read back one at a time
   --  through Root_Command.Example_Count / Example_At, never as a collection
   --  (help extension contract v2, A8).  The production Builder renders them
   --  into Section_Examples.
   ---------------------------------------------------------------------------

   --  An example: both texts are private UTF-8 (ADR-0045 A9).
   type Example_Entry is private;

   Max_Examples : constant := Aclida_Cli_Config.Max_Examples;

   --  The description text of an example.
   --
   --  @param Item The example to read
   --  @return The UTF-8 description of Item
   function Description_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String;

   --  The command text of an example.
   --
   --  @param Item The example to read
   --  @return The UTF-8 command of Item
   function Command_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String;

   --  Create an example entry.
   --  @relation(FUNC-HELP-003)
   function Make_Example
     (Description : Aclida.UTF_8.UTF_8_String; Command : Aclida.UTF_8.UTF_8_String) return Example_Entry
   with Post => Description_Of (Make_Example'Result) = Description and then Command_Of (Make_Example'Result) = Command;

   ---------------------------------------------------------------------------
   --  Arity Annotation Composer
   --
   --  Consulted by Help.Builder (Get_Option_Arity_Description for options,
   --  Get_Arity_Description for positionals and environment entities).
   ---------------------------------------------------------------------------

   --  Returns human-readable arity description (positional arguments and
   --  environment entities: the arity counts the total value count).
   --
   --  Side_Effects: the "(required)" marker is styled through the detecting
   --  Aclida.Style.Render form, so the call fills the termicap capability
   --  cache and the style background-detection cache (KI-039).  SPARK code
   --  calls it only as the right-hand side of an assignment.
   --
   --  @param Arity           The arity to describe
   --  @param Required_Marker The style of the required marker (default: the
   --                         default palette's role)
   --  @return The arity annotation text
   --  @relation(FUNC-HELP-005)
   function Get_Arity_Description
     (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type := Default_Help_Styles.Required_Marker)
      return Aclida.UTF_8.UTF_8_String
   with Side_Effects;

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
   --  Side_Effects: same caches as Get_Arity_Description (KI-039).
   --
   --  @param Arity    The option's per-occurrence arity
   --  @param Required The option's Required declaration (Args.Is_Required)
   --  @return The annotation text, or Empty_String when none applies
   --  @relation(FUNC-HELP-005)
   function Get_Option_Arity_Description (Arity : Ari.Arity; Required : Boolean) return Aclida.UTF_8.UTF_8_String
   with Side_Effects;

private

   ---------------------------------------------------------------------------
   --  Constructors of the annotation and definition entry values (private)
   --
   --  Private since decision C (human, 2026-12-27): the public surface keeps
   --  the readers Text_Of, Env_Name_Of, Left_Column_Of and Right_Column_Of.
   --  Reachable only from this package, its child bodies (Help.Builder) and
   --  the test-project seam Aclida.CLI.Help.Test_Seam.
   ---------------------------------------------------------------------------

   --  A text annotation of Kind (Annot_Default_Value ... Annot_Sensitive).
   --
   --  @param Kind  The text annotation kind
   --  @param Value The UTF-8 text of the annotation
   --  @return The annotation of Kind carrying Value
   function Make_Annotation (Kind : Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation
   with
     Pre  => Kind /= Annot_Env and then Kind /= Annot_Allowed_Values_Detailed,
     Post => Make_Annotation'Result.Kind = Kind and then Text_Of (Make_Annotation'Result) = Value;

   --  An Annot_Env annotation for the environment variable Env_Name.
   --
   --  @param Env_Name     The UTF-8 environment variable name
   --  @param Is_Sensitive True when the value is redacted in help and errors
   --  @param Allow_Empty  True when an empty value is accepted
   --  @param Hide_Name    True when renderers omit "env: NAME"
   --  @return The Annot_Env annotation
   function Make_Env_Annotation
     (Env_Name : Aclida.UTF_8.UTF_8_String; Is_Sensitive, Allow_Empty : Boolean; Hide_Name : Boolean := False)
      return Annotation
   with
     Post =>
       Make_Env_Annotation'Result.Kind = Annot_Env
       and then Env_Name_Of (Make_Env_Annotation'Result) = Env_Name
       and then Make_Env_Annotation'Result.Is_Sensitive = Is_Sensitive
       and then Make_Env_Annotation'Result.Allow_Empty = Allow_Empty
       and then Make_Env_Annotation'Result.Hide_Name = Hide_Name;

   --  An entry with the given columns, no annotation, and neither flag set.
   --
   --  @param Left_Column  The UTF-8 left column text
   --  @param Right_Column The UTF-8 right column text
   --  @return The entry carrying the two columns
   function Make_Definition_Entry
     (Left_Column : Aclida.UTF_8.UTF_8_String; Right_Column : Aclida.UTF_8.UTF_8_String) return Definition_Entry
   with
     Post =>
       Left_Column_Of (Make_Definition_Entry'Result) = Left_Column
       and then Right_Column_Of (Make_Definition_Entry'Result) = Right_Column
       and then not Make_Definition_Entry'Result.Is_Deprecated
       and then not Make_Definition_Entry'Result.Is_Hidden;

   ---------------------------------------------------------------------------
   --  Example vector (private)
   --
   --  Moved out of the visible part by the help extension contract v2 (A8,
   --  llr_12_help.18/.27): Root_Command.Example_Count / Example_At read
   --  examples back one Example_Entry at a time, and no public operation
   --  returns an Example_Vector (10,248 B on vss at Max_Examples = 64).
   --  Reachable only from this package and the test-project seams.
   ---------------------------------------------------------------------------

   type Example_Entry is record
      Description : Aclida.UTF_8_Storage.Stored_String;
      Command     : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function Description_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Description));

   function Command_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Command));

   function Examples_Equal (Left, Right : Example_Entry) return Boolean
   is (Command_Of (Left) = Command_Of (Right));

   package Example_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Example_Entry, "=" => Examples_Equal);

   subtype Example_Vector is Example_Vectors.Vector;

   function Example_Count (Examples : Example_Vector) return Natural
   is (Natural (Example_Vectors.Length (Examples)));

   ---------------------------------------------------------------------------
   --  Definition list (private)
   --
   --  Moved out of the visible part by the help extension contract v2
   --  (ADR-0036, llr_12_help.28): no public operation takes a Definition_List
   --  any more, and its 47-121 KB size must not cross an application
   --  contract.  Reachable only from this package, its child bodies, the
   --  private child Aclida.CLI.Help.List_Layout and the test-project seams.
   ---------------------------------------------------------------------------

   function Definition_Entries_Equal (Left, Right : Definition_Entry) return Boolean
   is (Left_Column_Of (Left) = Left_Column_Of (Right)
       and then Left.Is_Deprecated = Right.Is_Deprecated
       and then Left.Is_Hidden = Right.Is_Hidden);

   package Definition_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Definition_Entry,
        "="          => Definition_Entries_Equal);

   subtype Definition_List is Definition_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Section Group (private)  @relation(FUNC-HELP-009) @relation(FUNC-HELP-012)
   --
   --  Definition entries grouped under a sub-header (used for category
   --  grouping inside Options / Subcommands sections).
   --
   --  Ordering policy: builder sorts groups by (Display_Priority ascending,
   --  Title ascending).  The uncategorised group (Title = "") is placed
   --  first regardless of priority (clap-like order).
   --
   --  Entries is aliased so an internal routine can take a reference into a
   --  group list it receives (ADR-0036, decision P5).
   ---------------------------------------------------------------------------

   type Section_Group is record
      Title            : Aclida.UTF_8_Storage.Stored_String;       --  e.g. "Package Commands:" or "" uncategorised
      Description      : Aclida.UTF_8_Storage.Stored_String;       --  category description (FUNC-HELP-012)
      Display_Priority : Integer := 0;      --  group-ordering hint, lower = earlier
      Entries          : aliased Definition_List (Max_Entries_Per_Section);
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
   is (Aclida.UTF_8_Storage.Value (Left.Title) = Aclida.UTF_8_Storage.Value (Right.Title));

   package Group_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Section_Group,
        "="          => Section_Groups_Equal);

   subtype Group_List is Group_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Section Content (private, discriminated)
   --
   --  A section carries one of three content shapes.  Discriminated records
   --  let the renderer dispatch on shape rather than on Section_Kind
   --  heuristics.  The list components are aliased (ADR-0036, decision P5)
   --  so internal routines can take a reference into them.
   ---------------------------------------------------------------------------

   type Section_Content (Kind : Section_Content_Kind := Content_Free_Text) is record
      case Kind is
         when Content_Free_Text =>
            Text           : Aclida.UTF_8_Storage.Stored_String;  --  preserved as-is; renderer wraps if Wrap_On_Render
            Wrap_On_Render : Boolean := False;  --  False = epilogue-style preservation

         when Content_Definition_List =>
            Entries : aliased Definition_List (Max_Entries_Per_Section);

         when Content_Group_List =>
            Groups : aliased Group_List (Max_Groups_Per_Section);
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Help Section (private)  @relation(FUNC-HELP-001)
   --
   --  One section in the new pipeline IR.  Kind and Visible carry defaults so
   --  a default-initialised seed section is fully initialised (ADR-0036,
   --  decision P4).
   ---------------------------------------------------------------------------

   type Help_Section is record
      Kind        : Section_Kind := Section_Custom;
      Title       : Aclida.UTF_8_Storage.Stored_String;    --  "" -> renderer chooses the implicit title
      Description : Aclida.UTF_8_Storage.Stored_String;    --  optional pre-list explanatory text
      Visible     : Boolean := True;  --  Hide_Section flips this to False
      Content     : Section_Content;
   end record;

   function Help_Sections_Equal (Left, Right : Help_Section) return Boolean
   is (Left.Kind = Right.Kind);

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
   --  the only application-visible part.  Sections is aliased so the builder
   --  can fill a section in place through Section_Vectors.Reference (ADR-0036,
   --  decision P4/P5).
   --
   --  The three Seed_* components let the builder append a default-initialised
   --  section and switch its content shape without a large by-value section
   --  temporary (ADR-0036, decision P4): Seed_Section is a blank section,
   --  Seed_Entries an empty definition-list content, Seed_Groups an empty
   --  group-list content.
   ---------------------------------------------------------------------------

   type Help_Document_IR is record
      Sections     : aliased Section_Vector (Max_Sections);  --  ordered
      Width        : Positive;                               --  target rendering width
      App_Name     : Aclida.UTF_8_Storage.Stored_String;                            --  carried for renderer convenience
      Layout       : Help_Layout;                            --  snapshot of the root's help layout
      Styles       : Help_Styles;                            --  snapshot of the root's help palette
      Caps         : Termicap.Capabilities.Terminal_Capabilities;  --  terminal capabilities snapshot
      Seed_Section : Help_Section;                           --  builder seed, never rendered
      Seed_Entries : Section_Content (Content_Definition_List);  --  builder seed, never rendered
      Seed_Groups  : Section_Content (Content_Group_List);       --  builder seed, never rendered
   end record;

   type Help_Document_IR_Access is access Help_Document_IR;

   type Help_Document is limited record
      IR : Help_Document_IR_Access := null;
   end record;

   ---------------------------------------------------------------------------
   --  Rendering Context
   --
   --  One private bundle of the layout, palette and capabilities a built
   --  document snapshots, threaded to the renderer and the private child
   --  List_Layout instead of separate Indent / Gap / styles / caps values
   --  (plan P10).
   ---------------------------------------------------------------------------

   type Rendering_Context is record
      Layout : Help_Layout;
      Styles : Help_Styles;
      Caps   : Termicap.Capabilities.Terminal_Capabilities;
   end record;

   --  Rendering context of a built document.
   --
   --  @param Document The built handle to read
   --  @return The document's layout, palette and capabilities
   function Context_Of (Document : Help_Document) return Rendering_Context
   with Pre => Is_Built (Document);

   --  Caps-explicit arity composer core (plan P3): the public
   --  Get_Arity_Description calls it with the live terminal capabilities, the
   --  builder calls it with the document's snapshot.  Its body is excluded
   --  from proof (SPARK_Mode => Off island) because it styles; the
   --  declaration is Side_Effects so that SPARK code may call it (KI-039).
   --
   --  @param Arity           The arity to describe
   --  @param Required_Marker The style of the required marker
   --  @param Caps            The terminal capabilities to style with
   --  @return The arity annotation text (a definite value: SPARK takes it by assignment)
   function Arity_Description
     (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type; Caps : Termicap.Capabilities.Terminal_Capabilities)
      return Annotation_Texts.Annotation_Text
   with Side_Effects;

   --  Completion of the visible Is_Built declaration (ADR-0036, decision P8):
   --  an expression function in the private part, after the full type.
   function Is_Built (Document : Help_Document) return Boolean
   is (Document.IR /= null);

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

   procedure Note_Document_Allocated
   with SPARK_Mode => Off;
   procedure Note_Document_Freed
   with SPARK_Mode => Off;
   procedure Note_Merged_List_Allocated
   with SPARK_Mode => Off;
   procedure Note_Merged_List_Freed
   with SPARK_Mode => Off;

end Aclida.CLI.Help;
