--------------------------------------------------------------------------------
--  Aclida.Defaults - Unified Defaults Configuration Surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults
--
--  Purpose:
--    Provide a single defaults package for runtime-overridable CLI layout,
--    formatting, error-message, completion, and built-in command settings.
--
--  Responsibilities:
--    * Declare all runtime default constants in one package
--    * Expose string default expression functions for user-overridable text
--    * Define the mutable Config surface for runtime customization
--    * Publish built-in exit-code constants
--
--  Design Notes:
--    Compile-time capacity bounds are intentionally excluded from this package.
--    They are provided through the Alire-generated Aclida_Cli_Config package so
--    that array bounds and container capacities remain true compile-time values.
--
--  External Effects: None during elaboration beyond Config initialization
--  Thread Safety: Config is mutable and not synchronized
--  SPARK Status: Hybrid; constants/functions are SPARK-compatible, Config is not
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-010)
--    @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
--    @relation(FUNC-CONF-020) @relation(FUNC-CONF-021)
--    @relation(FUNC-CONF-030) @relation(FUNC-CONF-051)
--    @relation(FUNC-CONF-052)

with Aclida.Style;
with String_Types; use String_Types;
with String_Types.Command_Line;
with Termicap.Dimensions;

package Aclida.Defaults
  with Elaborate_Body
is

   ---------------------------------------------------------------------------
   --  Default Categories  @relation(FUNC-CONF-002)
   ---------------------------------------------------------------------------

   --  Domain categories for defaults inventory and future introspection.
   type Defaults_Category is
     (Help_Category,
      Errors_Category,
      Completion_Category,
      Parsing_Category,
      Commands_Category,
      Hooks_Category,
      Prerequisites_Category);

   ---------------------------------------------------------------------------
   --  Terminal Width Configuration  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Discriminated configuration for the terminal width used by help and
   --  diagnostic rendering.  In Auto mode the framework consults Termicap at
   --  render time and falls back to Fallback when stdout is not a TTY.  In
   --  Forced mode the application supplies an explicit width that bypasses
   --  detection entirely.
   type Terminal_Width_Mode is (Auto, Forced);

   type Terminal_Width_Config (Mode : Terminal_Width_Mode := Auto) is record
      case Mode is
         when Auto =>
            Fallback : Positive;

         when Forced =>
            Value : Positive;
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Help Layout Defaults  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Default terminal-width configuration: auto-detect via Termicap with the
   --  Termicap fallback (DEFAULT_COLUMNS) used when stdout is not a TTY.
   Default_Terminal_Width : constant Terminal_Width_Config :=
     (Mode => Auto, Fallback => Termicap.Dimensions.DEFAULT_COLUMNS);

   Default_Indent              : constant Natural := 2;
   Default_Option_Width        : constant Natural := 24;
   Default_Definition_List_Gap : constant Natural := 2;
   Default_Width_Cap_Percent   : constant Natural := 40;
   --  Opt-in wide-layout column limit; callers preferring clap-rs-style width assign this value.
   Default_Wide_Terminal_Width : constant Positive := 100;

   --  Resolve the effective terminal width from Config.  In Forced mode the
   --  configured Value is returned verbatim.  In Auto mode the resolver
   --  consults Termicap and returns the detected column count when stdout is
   --  a TTY; otherwise it returns the configured Fallback.  Suitable as a
   --  default expression for parameters expecting a Positive width.
   function Resolved_Terminal_Width return Positive;

   ---------------------------------------------------------------------------
   --  Help String Defaults  @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
   ---------------------------------------------------------------------------

   function Title_Options_Default return String_Type;
   function Title_Arguments_Default return String_Type;
   function Title_Commands_Default return String_Type;
   function Title_Topics_Default return String_Type;  --  @relation(REQ-TOPIC-006)
   function Title_Environment_Default return String_Type;
   function Title_Exit_Status_Default return String_Type;  --  @relation(REQ-EXIT-007)
   function Title_Examples_Default return String_Type;
   function Title_See_Also_Default return String_Type;
   function Title_Inherited_Options_Default return String_Type;
   function Tag_Options_Default return String_Type;
   function Tag_Command_Default return String_Type;
   function Prefix_Usage_Default return String_Type;
   function Annotation_Default_Prefix_Default return String_Type;
   function Annotation_Default_Suffix_Default return String_Type;
   function Annotation_Allowed_Prefix_Default return String_Type;
   function Annotation_Env_Prefix_Default return String_Type;
   function Annotation_Env_Suffix_Default return String_Type;
   function Annotation_Env_Sensitive_Default return String_Type;
   function Annotation_Env_Allow_Empty_Default return String_Type;
   function Deprecated_Label_Default return String_Type;

   ---------------------------------------------------------------------------
   --  Error Threshold Defaults  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   Default_Max_Levenshtein_Distance : constant Natural := 3;
   Default_Max_Suggestions          : constant Natural := 3;
   Default_Max_Error_Length         : constant Natural := 2_048;
   Default_Max_Substitutions        : constant Natural := 8;
   Default_Max_String_Length        : constant Positive := 256;

   ---------------------------------------------------------------------------
   --  Error String Defaults  @relation(FUNC-CONF-020)
   ---------------------------------------------------------------------------

   function Msg_Unknown_Command_Default return String_Type;
   function Msg_Unknown_Option_Default return String_Type;
   function Msg_Missing_Required_Default return String_Type;
   function Msg_Invalid_Value_Default return String_Type;
   function Msg_Relationship_Violation_Default return String_Type;

   ---------------------------------------------------------------------------
   --  Completion Defaults  @relation(FUNC-CONF-030)
   ---------------------------------------------------------------------------

   Default_Max_Completion_Items : constant Natural := 256;

   ---------------------------------------------------------------------------
   --  Built-In Command String Defaults  @relation(FUNC-CONF-051)
   ---------------------------------------------------------------------------

   function Builtin_Help_Long_Default return String_Type;
   function Builtin_Help_Description_Default return String_Type;
   function Builtin_Version_Long_Default return String_Type;
   function Builtin_Version_Description_Default return String_Type;

   ---------------------------------------------------------------------------
   --  Exit Codes  @relation(FUNC-CONF-052)
   ---------------------------------------------------------------------------

   subtype Exit_Code is String_Types.Command_Line.Exit_Status;
   use type Exit_Code;

   Exit_Success       : constant Exit_Code := String_Types.Command_Line.Success;
   Exit_Failure       : constant Exit_Code := String_Types.Command_Line.Failure;
   Exit_Usage_Error   : constant Exit_Code := 2;
   Exit_Internal      : constant Exit_Code := 3;
   --  A hook rejection ends the run with its own declared status, distinct
   --  from the usage-error status (llr_3_hooks.14).  Under Style_Sysexits
   --  the framework reports 78 (EX_CONFIG) instead.
   Exit_Hook_Rejected : constant Exit_Code := 4;

   --  The framework-class exit codes are RESERVED: the run can emit them
   --  for its own reasons under every style, so an application must not
   --  redeclare them (they would silently shadow the guarantee
   --  llr_7_exit_codes.16).  The reserved set is:
   --    * 2  Exit_Usage_Error   (a usage error under the plain styles)
   --    * 3  Exit_Internal      (an internal error under every style)
   --    * 4  Exit_Hook_Rejected (a hook rejection under the plain styles)
   --    * 64 EX_USAGE           (a usage error under Style_Sysexits)
   --    * 78 EX_CONFIG          (a hook rejection under Style_Sysexits)
   --  0, 1 and 70 stay declarable: handlers return 0/1, and the internal
   --  error never maps to 70 (it stays Exit_Internal = 3).
   function Is_Reserved_Exit_Code (Code : Exit_Code) return Boolean
   is (Code = Exit_Usage_Error
       or else Code = Exit_Internal
       or else Code = Exit_Hook_Rejected
       or else Code = 64
       or else Code = 78);

   ---------------------------------------------------------------------------
   --  Runtime Configuration Surface  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   type String_Default_Func is access function return String_Type;

   type Defaults_Configuration is record
      --  Help layout
      Terminal_Width      : Terminal_Width_Config;
      Indent              : Natural;
      Option_Width        : Natural;
      Definition_List_Gap : Natural;
      Width_Cap_Percent   : Natural;

      --  Help strings
      Title_Options              : String_Default_Func;
      Title_Arguments            : String_Default_Func;
      Title_Commands             : String_Default_Func;
      Title_Topics               : String_Default_Func;  --  @relation(REQ-TOPIC-006)
      Title_Environment          : String_Default_Func;
      Title_Exit_Status          : String_Default_Func;
      Title_Examples             : String_Default_Func;
      Title_See_Also             : String_Default_Func;
      Title_Inherited_Options    : String_Default_Func;
      Tag_Options                : String_Default_Func;
      Tag_Command                : String_Default_Func;
      Prefix_Usage               : String_Default_Func;
      Annotation_Default_Prefix  : String_Default_Func;
      Annotation_Default_Suffix  : String_Default_Func;
      Annotation_Allowed_Prefix  : String_Default_Func;
      Annotation_Env_Prefix      : String_Default_Func;
      Annotation_Env_Suffix      : String_Default_Func;
      Annotation_Env_Sensitive   : String_Default_Func;
      Annotation_Env_Allow_Empty : String_Default_Func;
      Deprecated_Label           : String_Default_Func;

      --  Error thresholds
      Max_Levenshtein_Distance : Natural;
      Max_Suggestions          : Natural;
      Max_Error_Length         : Natural;
      Max_Substitutions        : Natural;
      Max_String_Length        : Positive;

      --  Error strings
      Msg_Unknown_Command        : String_Default_Func;
      Msg_Unknown_Option         : String_Default_Func;
      Msg_Missing_Required       : String_Default_Func;
      Msg_Invalid_Value          : String_Default_Func;
      Msg_Relationship_Violation : String_Default_Func;

      --  Completion threshold
      Max_Completion_Items : Natural;

      --  Built-in command strings
      Builtin_Help_Long           : String_Default_Func;
      Builtin_Help_Description    : String_Default_Func;
      Builtin_Version_Long        : String_Default_Func;
      Builtin_Version_Description : String_Default_Func;
   end record;

   Config : Defaults_Configuration;

   ---------------------------------------------------------------------------
   --  Help Styles Configuration
   ---------------------------------------------------------------------------

   --  Per-role style palette consumed by the default help renderer.  Every
   --  field defaults to Aclida.Style.Default_Style (plain text); call
   --  Default_Help_Styles to obtain the opinionated colour palette.
   --  Runtime-overridable: assign individual fields at application startup
   --  to retheme the help output without replacing the entire record.
   type Help_Styles_Configuration is record
      Section_Header        : Aclida.Style.Style_Type;
      Usage_Prefix          : Aclida.Style.Style_Type;
      Literal               : Aclida.Style.Style_Type;
      Placeholder           : Aclida.Style.Style_Type;
      Placeholder_Delimiter : Aclida.Style.Style_Type;
      Command_Name          : Aclida.Style.Style_Type;
      Argument_Name         : Aclida.Style.Style_Type;
      Required_Marker       : Aclida.Style.Style_Type;
      Default_Annotation    : Aclida.Style.Style_Type;
      Allowed_Annotation    : Aclida.Style.Style_Type;
      Env_Annotation        : Aclida.Style.Style_Type;
      Deprecated_Annotation : Aclida.Style.Style_Type;
      Number_Value          : Aclida.Style.Style_Type;
      String_Value          : Aclida.Style.Style_Type;
      Error_Message         : Aclida.Style.Style_Type;
      Error_Hint            : Aclida.Style.Style_Type;
      Suggestion_Valid      : Aclida.Style.Style_Type;
      Suggestion_Invalid    : Aclida.Style.Style_Type;
      Example_Code          : Aclida.Style.Style_Type;
      Hyperlink             : Aclida.Style.Style_Type;
   end record;

   --  Returns the opinionated default colour palette per the tech-spec.
   --  Users who want plain output may assign each field to
   --  Aclida.Style.Default_Style, or override Help_Styles field-by-field
   --  at application startup.
   function Default_Help_Styles return Help_Styles_Configuration;

   --  Runtime-overridable palette.  Mirrors the existing
   --  Config : Defaults_Configuration variable.
   Help_Styles : Help_Styles_Configuration;

end Aclida.Defaults;
