--------------------------------------------------------------------------------
--  Aclida.Defaults.Help - Help Layout Defaults and Constants
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Help
--
--  Purpose:
--    Centralise every help-related default value, section title, usage-line
--    tag, annotation template, and IR capacity bound that help-rendering code
--    currently hard-codes inline.  Downstream code references these named
--    constants instead of magic numbers and magic strings.
--
--  Responsibilities:
--    * Declare help-layout dimension constants (terminal width, indent, etc.)
--    * Declare section title string constants (Options:, Arguments:, etc.)
--    * Declare usage-line tag string constants ([OPTIONS], [COMMAND], Usage:)
--    * Declare annotation format template string constants
--    * Declare IR capacity bounds (max sections, entries, groups, examples)
--    * Provide a Help_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    String_Type constants are exposed as expression functions returning
--    String_Type because String_Type is a private type whose internal
--    representation is not SPARK-visible for direct constant initialization.
--    Expression functions are pure, idempotent, and SPARK-compatible.
--
--    The Help_Defaults record is a plain Ada record (no access types,
--    no discriminants, no tagged types) to keep it SPARK-compatible
--    and avoid heap allocation.  The Default_Help_Config constant
--    aggregates all numeric layout defaults for a single-pass override.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-010)
--    @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
--    @relation(FUNC-CONF-060)

with String_Types; use String_Types;

package Aclida.Defaults.Help
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Help Layout Dimensions  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Default terminal width in characters for help output
   Default_Terminal_Width : constant Positive := 80;

   --  Default indentation level in spaces
   Default_Indent : constant Natural := 2;

   --  Default option column width in characters
   Default_Option_Width : constant Natural := 24;

   --  Default gap between definition-list columns
   Default_Definition_List_Gap : constant Natural := 2;

   --  Default width cap as a percentage of terminal width
   Default_Width_Cap_Percent : constant Natural := 40;

   ---------------------------------------------------------------------------
   --  Section Title String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   --  Title for the Options section
   function Title_Options return String_Type
   is (To_String_Type ("Options:"));

   --  Title for the Arguments section
   function Title_Arguments return String_Type
   is (To_String_Type ("Arguments:"));

   --  Title for the Commands section
   function Title_Commands return String_Type
   is (To_String_Type ("Commands:"));

   --  Title for the Environment Variables section
   function Title_Environment return String_Type
   is (To_String_Type ("Environment variables:"));

   --  Title for the Examples section
   function Title_Examples return String_Type
   is (To_String_Type ("Examples:"));

   --  Title for the See Also section
   function Title_See_Also return String_Type
   is (To_String_Type ("See Also:"));

   --  Title for the Inherited Options section
   function Title_Inherited_Options return String_Type
   is (To_String_Type ("Inherited Options:"));

   ---------------------------------------------------------------------------
   --  Usage-Line Tag String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   --  Tag placeholder for options in usage lines
   function Tag_Options return String_Type
   is (To_String_Type ("[OPTIONS]"));

   --  Tag placeholder for commands in usage lines
   function Tag_Command return String_Type
   is (To_String_Type ("[COMMAND]"));

   --  Prefix for usage lines (e.g., "Usage: myapp")
   function Prefix_Usage return String_Type
   is (To_String_Type ("Usage: "));

   ---------------------------------------------------------------------------
   --  Annotation Format Template Constants  @relation(FUNC-CONF-012)
   ---------------------------------------------------------------------------

   --  Prefix for default-value annotations, e.g. "[default: "
   function Annotation_Default_Prefix return String_Type
   is (To_String_Type ("[default: "));

   --  Suffix for default-value annotations, e.g. "]"
   function Annotation_Default_Suffix return String_Type
   is (To_String_Type ("]"));

   --  Prefix for allowed-values annotations, e.g. "Allowed: "
   function Annotation_Allowed_Prefix return String_Type
   is (To_String_Type ("Allowed: "));

   --  Prefix for environment-variable annotations, e.g. "[env: "
   function Annotation_Env_Prefix return String_Type
   is (To_String_Type ("[env: "));

   --  Suffix for environment-variable annotations, e.g. "]"
   function Annotation_Env_Suffix return String_Type
   is (To_String_Type ("]"));

   --  Sensitive marker for environment-variable annotations
   function Annotation_Env_Sensitive return String_Type
   is (To_String_Type (", sensitive"));

   --  Allow-empty marker for environment-variable annotations
   function Annotation_Env_Allow_Empty return String_Type
   is (To_String_Type (", empty value accepted"));

   --  Prefix for deprecated annotations, e.g. "(DEPRECATED: "
   function Annotation_Deprecated_Prefix return String_Type
   is (To_String_Type ("(DEPRECATED: "));

   --  Suffix for deprecated annotations, e.g. ")"
   function Annotation_Deprecated_Suffix return String_Type
   is (To_String_Type (")"));

   --  Bare deprecated marker when no reason is given
   function Annotation_Deprecated_Bare return String_Type
   is (To_String_Type ("(DEPRECATED)"));

   ---------------------------------------------------------------------------
   --  Help IR Capacity Bounds  @relation(FUNC-CONF-060)
   ---------------------------------------------------------------------------

   --  Maximum sections per help document
   Default_Max_Sections : constant Positive := 16;

   --  Maximum annotations per definition entry
   Default_Max_Annotations_Per_Entry : constant Positive := 8;

   --  Maximum definition entries per section
   Default_Max_Entries_Per_Section : constant Positive := 32;

   --  Maximum groups per section
   Default_Max_Groups_Per_Section : constant Positive := 8;

   --  Maximum usage examples per command
   Default_Max_Examples : constant Positive := 16;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated help layout defaults for runtime override.
   --  Fields correspond one-to-one with the package-level numeric constants.
   --  Pass a modified record to entry points that accept Help_Defaults to
   --  override framework defaults for the duration of the call.
   type Help_Defaults is record
      Terminal_Width      : Positive;
      Indent              : Natural;
      Option_Width        : Natural;
      Definition_List_Gap : Natural;
      Width_Cap_Percent   : Natural;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Help_Config : constant Help_Defaults :=
     (Terminal_Width      => Default_Terminal_Width,
      Indent              => Default_Indent,
      Option_Width        => Default_Option_Width,
      Definition_List_Gap => Default_Definition_List_Gap,
      Width_Cap_Percent   => Default_Width_Cap_Percent);

end Aclida.Defaults.Help;
