--------------------------------------------------------------------------------
--  Aclida.Defaults.Errors - Error Message Templates and Threshold Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Errors
--
--  Purpose:
--    Centralise every error-related default value: message templates,
--    suggestion thresholds, and capacity constants.  Downstream code
--    references these named constants instead of hard-coded values.
--
--  Responsibilities:
--    * Declare error message template string constants (FUNC-CONF-020)
--    * Declare suggestion threshold numeric constants (FUNC-CONF-021)
--    * Declare validation/execution capacity constants (FUNC-CONF-061)
--    * Provide an Error_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    String_Type constants are exposed as expression functions because
--    String_Type is a private type whose internal representation may not
--    be SPARK-visible for direct constant initialization.
--
--    Capacity bounds are the canonical declarations for the error and
--    validation system.  Feature packages reference them so that SPARK
--    container capacity types match their use site while still exposing
--    a centralised configuration surface.
--
--    The Error_Defaults record contains only the suggestion-threshold
--    and capacity fields (not the string templates) to match the pattern
--    established by Aclida.Defaults.Help.  String templates are
--    localisation concerns and are overridden by replacing the function,
--    not via a record field.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-020)
--    @relation(FUNC-CONF-021) @relation(FUNC-CONF-061)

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
   Default_Max_Levenshtein_Distance : constant Natural := 3;

   --  Maximum number of suggestions displayed per error
   Default_Max_Suggestions : constant Natural := 3;

   --  Maximum formatted error-message length in characters
   Default_Max_Error_Length : constant Natural := 2048;

   --  Maximum template substitutions in Format_With_Template
   Default_Max_Substitutions : constant Natural := 8;

   --  Maximum string length for Levenshtein comparison
   Default_Max_String_Length : constant Positive := 256;

   ---------------------------------------------------------------------------
   --  Capacity Constants  @relation(FUNC-CONF-061)
   ---------------------------------------------------------------------------

   --  Maximum validators in a validation chain
   Default_Max_Chain_Validators : constant Positive := 16;

   --  Maximum errors collected by Aggregate_Result
   Default_Max_Collected_Errors : constant Positive := 32;

   --  Maximum metadata entries per context
   Default_Max_Metadata : constant Positive := 16;

   --  Maximum options per context
   Default_Max_Options_Context : constant Positive := 64;

   --  Maximum pre/post hooks per engine
   Default_Max_Hooks : constant Positive := 16;

   --  Maximum middleware per engine
   Default_Max_Middleware : constant Positive := 16;

   --  Maximum handlers per engine
   Default_Max_Handlers : constant Positive := 256;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated error defaults for runtime override or generic
   --  instantiation.  String templates are localisation concerns and are
   --  not included in the record; override them by providing custom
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
