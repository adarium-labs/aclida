--------------------------------------------------------------------------------
--  Aclida.Defaults.Errors - Error Message Templates and Threshold Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Errors
--
--  Purpose:
--    Centralise every error-related default value: message templates, suggestion
--    thresholds, and re-exported capacity constants from Validation, Context,
--    and Execution packages.  Downstream code references these named constants
--    instead of hard-coded values.
--
--  Responsibilities:
--    * Declare error message template string constants (FUNC-CONF-020)
--    * Declare suggestion threshold numeric constants (FUNC-CONF-021)
--    * Re-export validation/execution capacity constants (FUNC-CONF-061)
--    * Provide an Error_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    String_Type constants are exposed as expression functions because
--    String_Type is a private type whose internal representation may not be
--    SPARK-visible for direct constant initialization.
--
--    Re-exported capacity constants (Max_Chain_Validators, Max_Collected_Errors,
--    etc.) are aliases of the canonical declarations in their original packages.
--    This package provides a convenient index for developers and enables future
--    refactoring toward configurable capacities.  The originals in
--    Aclida.CLI.Validation, Aclida.CLI.Context, and Aclida.CLI.Execution
--    remain authoritative.
--
--    The Error_Defaults record contains only the suggestion-threshold fields
--    (not the string templates) to match the pattern established by
--    Aclida.Defaults.Help.  String templates are localisation concerns
--    and are overridden by replacing the function, not via a record field.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-020)
--    @relation(FUNC-CONF-021) @relation(FUNC-CONF-061)

with Aclida.CLI.Errors;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Validation;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with String_Types; use String_Types;

package Aclida.Defaults.Errors
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Error Message Template Constants  @relation(FUNC-CONF-020)
   ---------------------------------------------------------------------------

   --  Template for unknown command errors; may contain {name} placeholder
   function Msg_Unknown_Command return String_Type
   is (To_String_Type ("Unknown command: "));

   --  Template for unknown option errors; may contain {name} placeholder
   function Msg_Unknown_Option return String_Type
   is (To_String_Type ("Unknown option: "));

   --  Template for missing required argument/option errors;
   --  may contain {name}, {is_option} placeholders
   function Msg_Missing_Required return String_Type
   is (To_String_Type ("Missing required: "));

   --  Template for invalid value errors;
   --  may contain {name}, {value}, {expected} placeholders
   function Msg_Invalid_Value return String_Type
   is (To_String_Type ("Invalid value: "));

   --  Template for relationship constraint violation errors;
   --  may contain {message}, {involved} placeholders
   function Msg_Relationship_Violation return String_Type
   is (To_String_Type ("Relationship violation: "));

   ---------------------------------------------------------------------------
   --  Suggestion Threshold Constants  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   --  Maximum edit distance for "did you mean?" suggestions
   --  (canonical: Aclida.CLI.Suggestions.Max_Distance)
   Default_Max_Levenshtein_Distance : constant Natural := Aclida.CLI.Suggestions.Max_Distance;

   --  Maximum number of suggestions displayed per error
   --  (canonical: Aclida.CLI.Errors.Max_Display_Suggestions,
   --   also Aclida.CLI.Suggestions.Max_Suggestions)
   Default_Max_Suggestions : constant Natural := Aclida.CLI.Errors.Max_Display_Suggestions;

   --  Maximum formatted error-message length in characters
   --  (canonical: Aclida.CLI.Errors.Max_Error_Length)
   Default_Max_Error_Length : constant Natural := Aclida.CLI.Errors.Max_Error_Length;

   --  Maximum template substitutions in Format_With_Template
   --  (canonical: Aclida.CLI.Errors.Max_Substitutions)
   Default_Max_Substitutions : constant Natural := Aclida.CLI.Errors.Max_Substitutions;

   --  Maximum string length for Levenshtein comparison
   --  (canonical: Aclida.CLI.Suggestions.Max_String_Length)
   Default_Max_String_Length : constant Positive := Aclida.CLI.Suggestions.Max_String_Length;

   ---------------------------------------------------------------------------
   --  Re-exported Capacity Constants  @relation(FUNC-CONF-061)
   --
   --  These are convenience aliases.  Canonical declarations remain in their
   --  original packages because SPARK container capacity types must match
   --  their use site.  The Defaults re-export provides a single discovery
   --  point for all error- and validation-related capacity bounds.
   ---------------------------------------------------------------------------

   --  Maximum validators in a validation chain
   --  (canonical: Aclida.CLI.Validation.Max_Chain_Validators)
   Default_Max_Chain_Validators : constant Positive := Aclida.CLI.Validation.Max_Chain_Validators;

   --  Maximum errors collected by Aggregate_Result
   --  (canonical: Aclida.CLI.Validation.Max_Collected_Errors)
   Default_Max_Collected_Errors : constant Positive := Aclida.CLI.Validation.Max_Collected_Errors;

   --  Maximum metadata entries per context
   --  (canonical: Aclida.CLI.Context.Max_Metadata)
   Default_Max_Metadata : constant Positive := Aclida.CLI.Context.Max_Metadata;

   --  Maximum options per context
   --  (canonical: Aclida.CLI.Context.Max_Options)
   Default_Max_Options_Context : constant Positive := Aclida.CLI.Context.Max_Options;

   --  Maximum pre/post hooks per engine
   --  (canonical: Aclida.CLI.Execution.Max_Hooks)
   Default_Max_Hooks : constant Positive := Aclida.CLI.Execution.Max_Hooks;

   --  Maximum middleware per engine
   --  (canonical: Aclida.CLI.Execution.Max_Middleware)
   Default_Max_Middleware : constant Positive := Aclida.CLI.Execution.Max_Middleware;

   --  Maximum handlers per engine
   --  (canonical: Aclida.CLI.Execution.Max_Handlers)
   Default_Max_Handlers : constant Positive := Aclida.CLI.Execution.Max_Handlers;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated error defaults for runtime override.
   --  Fields correspond one-to-one with the package-level numeric suggestion
   --  threshold constants.  String templates are localisation concerns and
   --  are not included in the record; override them by providing custom
   --  message functions rather than via record fields.
   type Error_Defaults is record
      Max_Levenshtein_Distance : Natural;
      Max_Suggestions          : Natural;
      Max_Error_Length         : Natural;
      Max_Substitutions        : Natural;
      Max_String_Length        : Positive;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Error_Config : constant Error_Defaults :=
     (Max_Levenshtein_Distance => Default_Max_Levenshtein_Distance,
      Max_Suggestions          => Default_Max_Suggestions,
      Max_Error_Length         => Default_Max_Error_Length,
      Max_Substitutions        => Default_Max_Substitutions,
      Max_String_Length        => Default_Max_String_Length);

end Aclida.Defaults.Errors;
