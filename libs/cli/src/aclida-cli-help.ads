-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Help Pipeline IR Types and Legacy Compatibility
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help
--
--  Purpose:
--    Central type definitions for the help pipeline introduced by
--    HELP-PIPELINE-REDESIGN.  Defines the typed Intermediate Representation
--    (IR) consumed by Help.Builder and Help.Renderer, plus a compatibility
--    surface retained for Help.Formatters and the legacy test suites.
--
--  Responsibilities:
--    * Define Section_Kind enum (14 canonical values â new pipeline IR)
--    * Define Annotation, Definition_Entry, Section_Content IR records
--    * Define Section_Group, Help_Section, Help_Document IR records
--    * Define Renderer_Func access type (shared by Root_Command and Renderer)
--    * Define Example_Entry, Command_Help_Data (consumed by both paths)
--    * Define Help_Format, Help_Config, Help_Text (legacy compatibility
--      surface used by Help.Formatters and the legacy `Generate_Help` below)
--    * Define Get_Arity_Description, Format_Argument, Format_Option_Or_Flag,
--      Format_Flag (live compatibility helpers: the Builder calls
--      Get_Arity_Description and the legacy test suite covers the rest)
--
--  Design Notes:
--    Legacy types (Help_Format, Help_Config, Help_Text, Command_Help_Data,
--    Example_Entry and the registry-based Generate_Help overload) are a live
--    compatibility renderer, NOT stubs: Generate_Help (aclida-cli-help.adb)
--    renders plain-text, terminal and markdown output from a raw
--    Command_Registry.  It has no production caller -- aclida-doc owns
--    man-page / markdown generation (ADR-0024/0025) and the active root help
--    path is Help.Builder + Help.Renderer.  Retained for Help.Formatters and
--    the legacy test suites; deleting it is a post-release design decision
--    (Track 2 / W2-RH, A7).
--
--    SPARK note: access types (Renderer_Func) are declared in this package
--    spec.  The SPARK_Mode aspect is applied at the package level; individual
--    declarations that are incompatible with SPARK are isolated in the private
--    section or omitted from proof goals per tech-spec Â§5.
--
--  External Effects: None (pure type / constant definitions)
--  Thread Safety: Not applicable (type definitions only)
--  SPARK Status: SPARK_Mode => On; Renderer_Func access type is a SPARK_Mode
--    island Off in callers (Help.Renderer) per tech-spec Â§5.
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
with Aclida.CLI.Command;
with Aclida.Defaults;
with Aclida_Cli_Config;
with String_Types; use String_Types;

package Aclida.CLI.Help
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Args renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package Cmd renames Aclida.CLI.Command;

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
      Section_Environment_Variables,  --  env-name â option summary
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
      Title       : String_Type;    --  "" â renderer chooses the implicit title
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

   package Section_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Help_Section, "=" => Help_Sections_Equal);

   subtype Section_Vector is Section_Vectors.Vector;

   type Help_Document is record
      Sections : Section_Vector (Max_Sections);  --  ordered
      Width    : Positive;                       --  target rendering width
      App_Name : String_Type;                    --  carried for renderer convenience
   end record;

   ---------------------------------------------------------------------------
   --  Renderer Function Type  @relation(FUNC-HELP-004)
   --
   --  Access-to-function for per-section renderer overrides.
   --  Declared here so Root_Command (stores the map) and Help.Renderer
   --  (calls the overrides) share the same type without a package cycle.
   --
   --  SPARK note: calls through Renderer_Func are inside SPARK_Mode => Off
   --  islands in Help.Renderer per tech-spec Â§5 (R4).
   ---------------------------------------------------------------------------

   type Renderer_Func is access function (Section : Help_Section; Width : Positive) return String_Type;

   ---------------------------------------------------------------------------
   --  Example Entry and Command Help Data
   --  Retained for the legacy Generate_Help overload used by Help.Formatters.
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

   --  Extended command help data (examples, see-also, extra description).
   type Command_Help_Data is record
      Examples   : Example_Vector (Max_Examples);
      See_Also   : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Extra_Desc : String_Type;
   end record;

   function Empty_Help_Data return Command_Help_Data;

   --  Add an example to help data.
   --  Precondition: the examples vector is not at capacity.
   procedure Add_Example (Data : in out Command_Help_Data; Description : String_Type; Command : String_Type)
   with
     Pre  => Example_Count (Data.Examples) < Max_Examples,
     Post => Example_Count (Data.Examples) = Example_Count (Data.Examples)'Old + 1;

   --  Add a see-also cross-reference.
   procedure Add_See_Also (Data : in out Command_Help_Data; Name : String_Type)
   with Pre => Natural (Cmd.Alias_Vectors.Length (Data.See_Also)) < Cmd.Max_Aliases;

   --  Set the extended description override.
   procedure Set_Extra_Description (Data : in out Command_Help_Data; Desc : String_Type);

   ---------------------------------------------------------------------------
   --  Legacy Surface â retained for Help.Formatters compatibility
   --  (Part 2 will remove these types and the registry-based Generate_Help)
   ---------------------------------------------------------------------------

   --  Help output format.  @relation(FUNC-HELP-002)
   type Help_Format is (Format_Terminal, Format_Terminal_Color, Format_Man_Page, Format_Markdown);

   --  Template configuration for help layout.
   --  @relation(FUNC-HELP-004)
   type Help_Template is record
      Section_Order    : Section_Vector (Max_Sections);
      Show_Name        : Boolean;
      Show_Synopsis    : Boolean;
      Show_Usage       : Boolean;
      Show_Description : Boolean;
      Show_Arguments   : Boolean;
      Show_Options     : Boolean;
      Show_Subcommands : Boolean;
      Show_Examples    : Boolean;
      Show_See_Also    : Boolean;
      Terminal_Width   : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Indent           : Natural := Aclida.Defaults.Config.Indent;
      Option_Width     : Natural := Aclida.Defaults.Config.Option_Width;
      Use_Colors       : Boolean;
   end record;

   --  Default template with standard section order.
   function Default_Template return Help_Template
   with
     Post =>
       Default_Template'Result.Show_Name
       and then Default_Template'Result.Show_Usage
       and then Default_Template'Result.Show_Options;

   --  Minimal template (name + usage + options only).
   function Minimal_Template return Help_Template
   with
     Post =>
       Minimal_Template'Result.Show_Name
       and then Minimal_Template'Result.Show_Usage
       and then Minimal_Template'Result.Show_Options
       and then not Minimal_Template'Result.Show_Examples;

   --  Legacy help configuration.
   type Help_Config is record
      Format   : Help_Format;
      Width    : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Template : Help_Template;
   end record;

   --  Default configuration (terminal format, default width).
   function Default_Config return Help_Config
   with Post => Default_Config'Result.Format = Format_Terminal;

   --  Create configuration for a specific format.
   function Make_Config
     (Format : Help_Format; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Help_Config;

   --  Legacy help text result (returned by legacy Generate_Help).
   type Help_Text is record
      Content : String_Type;
      Length  : Natural;
      Format  : Help_Format;
   end record;

   function To_String (Help : Help_Text) return String_Type
   is (Help.Content);

   function Get_Length (Help : Help_Text) return Natural
   is (Help.Length);

   function Get_Format (Help : Help_Text) return Help_Format
   is (Help.Format);

   function Is_Empty (Help : Help_Text) return Boolean
   is (Help.Length = 0);

   function Empty_Help return Help_Text
   with Post => Get_Length (Empty_Help'Result) = 0;

   ---------------------------------------------------------------------------
   --  Legacy registry-based Generate_Help
   --  Retained for Help.Formatters (aclida-cli-help-formatters.adb) and the
   --  legacy test suites.  Implemented (plain-text / terminal / markdown),
   --  not a stub; not on the active Root_Command help path (Help.Builder +
   --  Help.Renderer).
   ---------------------------------------------------------------------------

   --  2-argument overload retained for existing callers (integration tests).
   function Generate_Help (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   function Generate_Help
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Config    : Help_Config;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Legacy Formatting Helpers
   --  Retained for aclida-cli-commands-root_command.adb compatibility
   --  (Get_Arity_Description is referenced in the body outside the deleted
   --  Generate_Help_Internal block).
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

   --  Format a polymorphic argument for help display.  The default part
   --  reads Args.Get_Default_Display (declared default, else the default
   --  hint).
   --  @relation(FUNC-HELP-020)
   function Format_Argument
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type;

   --  Format an option or flag for help display.  The default part reads
   --  Args.Get_Default_Display (declared default, else the default hint);
   --  no bracket or delimiter form is added here.
   --  @relation(FUNC-HELP-020)
   function Format_Option_Or_Flag
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type;

   --  Format a flag for help display.
   function Format_Flag
     (Flag_Arg : Args.Flag_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type;

private

   --  Internal word-wrap helper (accessible to child packages: Help.Formatters).
   function Wrap_Text (Text : String_Type; Width : Positive; Indent : Natural := 0) return String_Type;

end Aclida.CLI.Help;
