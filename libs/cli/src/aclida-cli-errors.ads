-------------------------------------------------------------------------------
--  Aclida.CLI.Errors - Comprehensive CLI Error Message System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Error message system with contextual information and actionable suggestions.
--
--  @description
--  This package provides a comprehensive error message system for the CLI:
--
--  **Error Categories**:
--    - Parsing_Error: Syntax errors in command line input
--    - Validation_Error: Value validation failures
--    - Unknown_Command: Unrecognized command name
--    - Unknown_Option: Unrecognized option flag
--    - Missing_Required: Required argument/option not provided
--    - Arity_Mismatch: Wrong number of values provided
--    - Invalid_Value: Value fails type or constraint validation
--    - Relationship_Violation: Inter-option constraint failure
--
--  **Features**:
--    - Contextual information (command path, argument/option name)
--    - Did-you-mean suggestions via typo suggestion integration
--    - Custom message templates with placeholder substitution
--    - Optional ANSI color support for terminal output
--
--  Requirements Coverage:
--    - FUNC-VAL-005: Contextual error messages with actionable suggestions @relation(FUNC-VAL-005)
--
--  Example:
--    Error : constant CLI_Error := Unknown_Command_Error
--      ("comit", (+"commit", +"checkout", +"cherry-pick"));
--    Put_Line (Format_Error (Error));
--    --  Output: error: unknown command 'comit' (a similar name exists: 'commit')

with Aclida.CLI.Suggestions;
with Aclida.CLI.Validation;
with Aclida.Style;
with String_Types; use String_Types;
with Aclida.Defaults;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Errors is

   package Sug renames Aclida.CLI.Suggestions;
   package Val renames Aclida.CLI.Validation;

   ---------------------------------------------------------------------------
   --  Error Category Enumeration
   ---------------------------------------------------------------------------

   type Error_Category is
     (Parsing_Error,                  --  Syntax error in command line input
      Validation_Error,               --  Value validation failure
      Unknown_Command,                --  Unrecognized command name
      Unknown_Option,                 --  Unrecognized option flag
      Missing_Required,               --  Required argument/option not provided
      Arity_Mismatch,                 --  Wrong number of values provided
      Invalid_Value,                  --  Value fails type/constraint validation
      Relationship_Violation,         --  Inter-option constraint failure
      Invalid_Env_Value,              --  Env-sourced value fails parse/validation @relation(FUNC-SHELL-002-D)
      Missing_Required_With_Env_Hint);  --  Required arg unsatisfied; includes env name hint @relation(FUNC-SHELL-002-F)

   ---------------------------------------------------------------------------
   --  CLI Error Type
   ---------------------------------------------------------------------------

   --  Maximum number of suggestions stored with error
   Max_Error_Suggestions : constant := Aclida.Defaults.Default_Max_Suggestions;

   --  Suggestion storage for errors
   subtype Suggestion_Storage is Sug.Suggestion_Array (1 .. Max_Error_Suggestions);

   --  Comprehensive error record with context and suggestions
   type CLI_Error is record
      --  Error classification
      Category : Error_Category;

      --  Primary error message
      Message : String_Type;

      --  Context information
      Command_Path   : String_Type;  --  e.g., "git commit"
      Argument_Name  : String_Type;  --  e.g., "--message" or "file"
      Provided_Value : String_Type;  --  Value that caused the error

      --  Expected values (for arity/constraint errors)
      Expected : String_Type;
      Got      : String_Type;

      --  Suggestions for typo corrections
      Suggestions      : Suggestion_Storage;
      Suggestion_Count : Natural;

      --  Custom message override
      Custom_Message : String_Type;
      Has_Custom     : Boolean;
   end record;

   --  Empty error constant
   No_Error : constant CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Construction
   ---------------------------------------------------------------------------

   --  Create a basic error with category and message
   function Make_Error (Category : Error_Category; Message : String_Type) return CLI_Error;

   --  Create error with context
   function Make_Error
     (Category     : Error_Category;
      Message      : String_Type;
      Command_Path : String_Type;
      Arg_Name     : String_Type := Empty_String) return CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Factory Functions (Convenience Constructors)
   ---------------------------------------------------------------------------

   --  Create unknown command error with suggestions
   --  Suggestions are computed with the default suggestion policy
   --  (Aclida.CLI.Suggestions.Default_Suggestion_Policy).
   --  @param Input The unknown command entered by user
   --  @param Valid_Commands Array of valid command names for suggestions
   --  @return CLI_Error with category Unknown_Command and suggestions
   function Unknown_Command_Error (Input : String_Type; Valid_Commands : Sug.String_Array) return CLI_Error;

   --  Create unknown option error with suggestions
   --  Suggestions are computed with the default suggestion policy
   --  (Aclida.CLI.Suggestions.Default_Suggestion_Policy).
   --  @param Input The unknown option entered by user
   --  @param Valid_Options Array of valid option names for suggestions
   --  @return CLI_Error with category Unknown_Option and suggestions
   function Unknown_Option_Error (Input : String_Type; Valid_Options : Sug.String_Array) return CLI_Error;

   --  Create missing required argument/option error
   --  @param Argument_Name Name of the missing argument/option
   --  @param Is_Option True if this is an option, False for positional argument
   --  @return CLI_Error with category Missing_Required
   function Missing_Required_Error (Argument_Name : String_Type; Is_Option : Boolean := False) return CLI_Error;

   --  Create arity mismatch error
   --  @param Argument_Name Name of the argument with wrong arity
   --  @param Expected Expected number or range description
   --  @param Got Actual number received
   --  @return CLI_Error with category Arity_Mismatch
   function Arity_Error (Argument_Name : String_Type; Expected : String_Type; Got : Natural) return CLI_Error;

   --  Create validation error
   --  @param Argument_Name Name of the argument that failed validation
   --  @param Value The value that failed
   --  @param Message Validation failure message
   --  @return CLI_Error with category Validation_Error
   function Validation_Error_Create
     (Argument_Name : String_Type; Value : String_Type; Message : String_Type) return CLI_Error;

   --  Create invalid value error (type conversion failure)
   --  @param Argument_Name Name of the argument
   --  @param Value The invalid value
   --  @param Expected_Type Description of expected type
   --  @return CLI_Error with category Invalid_Value
   function Invalid_Value_Error
     (Argument_Name : String_Type; Value : String_Type; Expected_Type : String_Type) return CLI_Error;

   --  Create relationship violation error
   --  @param Message Description of the violated relationship
   --  @param Involved_Args Names of arguments involved
   --  @return CLI_Error with category Relationship_Violation
   function Relationship_Error (Message : String_Type; Involved_Args : String_Type := Empty_String) return CLI_Error;

   --  Create parsing error
   --  @param Message Description of the parsing error
   --  @param Position Position in input where error occurred (optional)
   --  @return CLI_Error with category Parsing_Error
   function Parsing_Error_Create (Message : String_Type; Position : Natural := 0) return CLI_Error;

   ---------------------------------------------------------------------------
   --  Environment Variable Error Constructors (FUNC-SHELL-002)
   ---------------------------------------------------------------------------

   --  Create an error for a value sourced from an environment variable that
   --  failed parsing or validation (FUNC-SHELL-002-D, FUNC-SHELL-002-F).
   --
   --  Message template (sensitive = False):
   --    Invalid value for option '--<long>': environment variable
   --    <ENV_NAME>=<value> is not a <type_description>.
   --  When Sensitive = True, the value is replaced with "<redacted>".
   --
   --  @param Argument_Name   Long option/argument name (e.g., "database-url").
   --  @param Env_Name        Environment variable name (e.g., "MYAPP_DATABASE_URL").
   --  @param Value           The raw env-variable value that failed.
   --  @param Expected_Type   Description of the expected type (e.g., "integer").
   --  @param Sensitive       When True, Value is replaced with "<redacted>".
   --  @return CLI_Error with category Invalid_Env_Value.
   --  @relation(FUNC-SHELL-002-D)
   --  @relation(FUNC-SHELL-002-G)
   function Invalid_Env_Value_Error
     (Argument_Name : String_Type;
      Env_Name      : String_Type;
      Value         : String_Type;
      Expected_Type : String_Type;
      Sensitive     : Boolean := False) return CLI_Error;

   --  Create a missing-required-argument error that includes an environment
   --  variable name hint (FUNC-SHELL-002-F).
   --
   --  Message template (when Effective_Env_Name is non-empty):
   --    Missing required argument '<name>' (or set environment variable
   --    <ENV_NAME>).
   --  When Effective_Env_Name is empty the error degrades gracefully to the
   --  standard missing-required message with no env hint.
   --
   --  @param Argument_Name       Long option/argument name.
   --  @param Is_Option           True when the argument is an option.
   --  @param Effective_Env_Name  Env variable name to suggest; may be empty.
   --  @return CLI_Error with category Missing_Required_With_Env_Hint.
   --  @relation(FUNC-SHELL-002-F)
   function Missing_Required_With_Env_Hint_Error
     (Argument_Name : String_Type; Is_Option : Boolean := False; Effective_Env_Name : String_Type := Empty_String)
      return CLI_Error;

   ---------------------------------------------------------------------------
   --  Validation Integration
   ---------------------------------------------------------------------------

   --  Convert single validation result to CLI_Error
   --  @param Result The validation result (must be failure)
   --  @param Argument_Name Name of the validated argument
   --  @param Value The value that was validated
   --  @return CLI_Error with category Validation_Error
   function From_Validation_Result
     (Result : Val.Validation_Result; Argument_Name : String_Type; Value : String_Type := Empty_String)
      return CLI_Error;

   --  Convert aggregate validation result to array of CLI_Errors
   --  @param Result The aggregate result containing multiple errors
   --  @param Argument_Name Name of the validated argument
   --  @param Value The value that was validated
   --  @return Array of CLI_Errors (one per validation error)
   type CLI_Error_Array is array (Positive range <>) of CLI_Error;

   function From_Aggregate_Result
     (Result : Val.Aggregate_Result; Argument_Name : String_Type; Value : String_Type := Empty_String)
      return CLI_Error_Array;

   ---------------------------------------------------------------------------
   --  Custom Message Support (FUNC-VAL-005) @relation(FUNC-VAL-005)
   ---------------------------------------------------------------------------

   --  Set custom message on an error (overrides default formatting)
   --  @param Error The error to modify
   --  @param Message Custom message to use
   --  @return Modified error with custom message
   function Set_Custom_Message (Error : CLI_Error; Message : String_Type) return CLI_Error;

   --  Template substitution entry: a placeholder (e.g., "{name}") and its
   --  replacement value, both UTF-8. The storage is private.
   type Substitution is private;

   type Substitution_Array is array (Positive range <>) of Substitution;

   --  Create a substitution from a placeholder and its replacement value
   function Make_Sub (Placeholder, Value : Aclida.UTF_8.UTF_8_String) return Substitution;

   --  Placeholder text of a substitution, with lower bound 1
   function Placeholder (Sub : Substitution) return Aclida.UTF_8.UTF_8_String
   with Post => Placeholder'Result'First = 1;

   --  Replacement value of a substitution, with lower bound 1
   function Value (Sub : Substitution) return Aclida.UTF_8.UTF_8_String
   with Post => Value'Result'First = 1;

   --  Format a message template with substitutions
   --  Placeholders: {name}, {value}, {expected}, {got}
   --  @param Template Template text with placeholders
   --  @param Subs Array of substitutions to apply, in order
   --  @return Formatted text with substitutions applied
   function Format_With_Template
     (Template : Aclida.UTF_8.UTF_8_String; Subs : Substitution_Array) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Error Styles  @relation(FUNC-VAL-005)
   --
   --  Palette of the standalone error formatter (llr_19_config.14).  The
   --  formatter has no root command, so the palette is an explicit parameter
   --  with a default instead of a process global.
   ---------------------------------------------------------------------------

   type Error_Styles is record
      Error_Message : Aclida.Style.Style_Type;
      Command_Name  : Aclida.Style.Style_Type;
      Argument_Name : Aclida.Style.Style_Type;
      Suggestion    : Aclida.Style.Style_Type;
   end record;

   --  Returns the default error palette: red+bold Error_Message,
   --  bright-blue+bold Command_Name, bright magenta Argument_Name and green
   --  Suggestion.
   --  @return The default error palette
   function Default_Error_Styles return Error_Styles;

   ---------------------------------------------------------------------------
   --  Error Formatting
   ---------------------------------------------------------------------------

   --  Format error for display (plain text).
   --  @param Error The error to format
   --  @return User-friendly error message
   function Format_Error (Error : CLI_Error) return String_Type;

   --  Format error with ANSI colors for terminal.
   --  @param Error  The error to format
   --  @param Styles The error palette (defaults to Default_Error_Styles)
   --  @return Error message with ANSI color codes
   function Format_Error_Color (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return String_Type;

   --  Format suggestions for display.
   --  Returns "a similar name exists: 'X'" or "similar names exist: 'X', 'Y', 'Z'".
   --  @param Suggestions Array of suggestions to format
   --  @param Count Number of valid suggestions
   --  @param Styles The error palette (defaults to Default_Error_Styles)
   --  @return Formatted suggestion string, or empty if no suggestions
   function Format_Suggestions
     (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles := Default_Error_Styles)
      return String_Type;

   ---------------------------------------------------------------------------
   --  Error Inspection
   ---------------------------------------------------------------------------

   --  Check if error has suggestions
   function Has_Suggestions (Error : CLI_Error) return Boolean;

   --  Get suggestion count
   function Get_Suggestion_Count (Error : CLI_Error) return Natural;

   --  Check if error has custom message
   function Has_Custom_Message (Error : CLI_Error) return Boolean;

   --  Get error category
   function Get_Category (Error : CLI_Error) return Error_Category;

   --  Get error message (base message, not formatted).
   function Get_Message (Error : CLI_Error) return String_Type;

   --  Get command path context.
   function Get_Command_Path (Error : CLI_Error) return String_Type;

   --  Get argument/option name context.
   function Get_Argument_Name (Error : CLI_Error) return String_Type;

   ---------------------------------------------------------------------------
   --  Error Modification
   ---------------------------------------------------------------------------

   --  Add command path context
   function With_Command_Path (Error : CLI_Error; Path : String_Type) return CLI_Error;

   --  Add argument name context
   function With_Argument_Name (Error : CLI_Error; Name : String_Type) return CLI_Error;

private

   type Substitution is record
      Placeholder_Text : Aclida.UTF_8_Storage.Stored_String;
      Value_Text       : Aclida.UTF_8_Storage.Stored_String;
   end record;

   No_Error : constant CLI_Error :=
     (Category         => Parsing_Error,
      Message          => Empty_String,
      Command_Path     => Empty_String,
      Argument_Name    => Empty_String,
      Provided_Value   => Empty_String,
      Expected         => Empty_String,
      Got              => Empty_String,
      Suggestions      => [others => Sug.No_Suggestion],
      Suggestion_Count => 0,
      Custom_Message   => Empty_String,
      Has_Custom       => False);

end Aclida.CLI.Errors;
