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
--  **Text** (ADR-0045): every text crosses this API as Aclida.UTF_8.UTF_8_String.
--  The texts of an error and its suggestions are stored privately.
--
--  Requirements Coverage:
--    - FUNC-VAL-005: Contextual error messages with actionable suggestions @relation(FUNC-VAL-005)
--
--  Example:
--    Valid_Commands : Aclida.Containers.String_Vectors.Vector :=
--      Aclida.Containers.String_Vectors.Empty_Vector (3);
--    --  Append "commit", "checkout" and "cherry-pick" to Valid_Commands.
--    Error : constant CLI_Error := Unknown_Command_Error ("comit", Valid_Commands);
--    Put_Line (Format_Error (Error));
--    --  Output: error: unknown command 'comit' (a similar name exists: 'commit')

with Aclida.CLI.Suggestions;
with Aclida.CLI.Validation;
with Aclida.Containers.String_Vectors;
with Aclida.Style;
with Aclida.UTF_8;
with Aclida.Defaults;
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

   --  A suggestion stored with an error: a UTF-8 name and its distance.
   type Error_Suggestion is private;

   --  Create a suggestion from a name and its distance
   function Make_Suggestion (Name : Aclida.UTF_8.UTF_8_String; Distance : Natural) return Error_Suggestion;

   --  Name of a suggestion, with lower bound 1
   function Name (Item : Error_Suggestion) return Aclida.UTF_8.UTF_8_String
   with Post => Name'Result'First = 1;

   --  Distance of a suggestion to the input
   function Distance (Item : Error_Suggestion) return Natural;

   --  Suggestion storage for errors
   type Suggestion_Storage is array (1 .. Max_Error_Suggestions) of Error_Suggestion;

   --  The texts and the suggestions of an error (private storage)
   type Error_Content is private;

   --  Comprehensive error record: the category, the custom-message flag and
   --  the texts (message, context, expected and got values, suggestions)
   type CLI_Error is record
      Category   : Error_Category;
      Has_Custom : Boolean;
      Content    : Error_Content;
   end record;

   --  Empty error constant
   No_Error : constant CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Construction
   ---------------------------------------------------------------------------

   --  Create a basic error with category and message
   function Make_Error (Category : Error_Category; Message : Aclida.UTF_8.UTF_8_String) return CLI_Error;

   --  Create error with context
   function Make_Error
     (Category     : Error_Category;
      Message      : Aclida.UTF_8.UTF_8_String;
      Command_Path : Aclida.UTF_8.UTF_8_String;
      Arg_Name     : Aclida.UTF_8.UTF_8_String := "") return CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Factory Functions (Convenience Constructors)
   ---------------------------------------------------------------------------

   --  Create unknown command error with suggestions
   --  Suggestions are computed with the default suggestion policy
   --  (Aclida.CLI.Suggestions.Default_Suggestion_Policy).
   --  @param Input The unknown command entered by user
   --  @param Valid_Commands Array of valid command names for suggestions
   --  @return CLI_Error with category Unknown_Command and suggestions
   function Unknown_Command_Error
     (Input : Aclida.UTF_8.UTF_8_String; Valid_Commands : Aclida.Containers.String_Vectors.Vector) return CLI_Error;

   --  Create unknown option error with suggestions
   --  Suggestions are computed with the default suggestion policy
   --  (Aclida.CLI.Suggestions.Default_Suggestion_Policy).
   --  @param Input The unknown option entered by user
   --  @param Valid_Options Array of valid option names for suggestions
   --  @return CLI_Error with category Unknown_Option and suggestions
   function Unknown_Option_Error
     (Input : Aclida.UTF_8.UTF_8_String; Valid_Options : Aclida.Containers.String_Vectors.Vector) return CLI_Error;

   --  Create missing required argument/option error
   --  @param Argument_Name Name of the missing argument/option
   --  @param Is_Option True if this is an option, False for positional argument
   --  @return CLI_Error with category Missing_Required
   function Missing_Required_Error
     (Argument_Name : Aclida.UTF_8.UTF_8_String; Is_Option : Boolean := False) return CLI_Error;

   --  Create arity mismatch error
   --  @param Argument_Name Name of the argument with wrong arity
   --  @param Expected Expected number or range description
   --  @param Got Actual number received
   --  @return CLI_Error with category Arity_Mismatch
   function Arity_Error
     (Argument_Name : Aclida.UTF_8.UTF_8_String; Expected : Aclida.UTF_8.UTF_8_String; Got : Natural) return CLI_Error;

   --  Create validation error
   --  @param Argument_Name Name of the argument that failed validation
   --  @param Value The value that failed
   --  @param Message Validation failure message
   --  @return CLI_Error with category Validation_Error
   function Validation_Error_Create
     (Argument_Name : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String)
      return CLI_Error;

   --  Create invalid value error (type conversion failure)
   --  @param Argument_Name Name of the argument
   --  @param Value The invalid value
   --  @param Expected_Type Description of expected type
   --  @return CLI_Error with category Invalid_Value
   function Invalid_Value_Error
     (Argument_Name : Aclida.UTF_8.UTF_8_String;
      Value         : Aclida.UTF_8.UTF_8_String;
      Expected_Type : Aclida.UTF_8.UTF_8_String) return CLI_Error;

   --  Create relationship violation error
   --  @param Message Description of the violated relationship
   --  @param Involved_Args Names of arguments involved
   --  @return CLI_Error with category Relationship_Violation
   function Relationship_Error
     (Message : Aclida.UTF_8.UTF_8_String; Involved_Args : Aclida.UTF_8.UTF_8_String := "") return CLI_Error;

   --  Create parsing error
   --  @param Message Description of the parsing error
   --  @param Position Position in input where error occurred (optional)
   --  @return CLI_Error with category Parsing_Error
   function Parsing_Error_Create (Message : Aclida.UTF_8.UTF_8_String; Position : Natural := 0) return CLI_Error;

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
     (Argument_Name : Aclida.UTF_8.UTF_8_String;
      Env_Name      : Aclida.UTF_8.UTF_8_String;
      Value         : Aclida.UTF_8.UTF_8_String;
      Expected_Type : Aclida.UTF_8.UTF_8_String;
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
     (Argument_Name      : Aclida.UTF_8.UTF_8_String;
      Is_Option          : Boolean := False;
      Effective_Env_Name : Aclida.UTF_8.UTF_8_String := "") return CLI_Error;

   ---------------------------------------------------------------------------
   --  Validation Integration
   ---------------------------------------------------------------------------

   --  Convert single validation result to CLI_Error
   --  @param Result The validation result (must be failure)
   --  @param Argument_Name Name of the validated argument
   --  @param Value The value that was validated
   --  @return CLI_Error with category Validation_Error
   function From_Validation_Result
     (Result        : Val.Validation_Result;
      Argument_Name : Aclida.UTF_8.UTF_8_String;
      Value         : Aclida.UTF_8.UTF_8_String := "") return CLI_Error;

   --  Convert aggregate validation result to array of CLI_Errors
   --  @param Result The aggregate result containing multiple errors
   --  @param Argument_Name Name of the validated argument
   --  @param Value The value that was validated
   --  @return Array of CLI_Errors (one per validation error)
   type CLI_Error_Array is array (Positive range <>) of CLI_Error;

   function From_Aggregate_Result
     (Result : Val.Aggregate_Result; Argument_Name : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String := "")
      return CLI_Error_Array;

   ---------------------------------------------------------------------------
   --  Custom Message Support (FUNC-VAL-005) @relation(FUNC-VAL-005)
   ---------------------------------------------------------------------------

   --  Set custom message on an error (overrides default formatting)
   --  @param Error The error to modify
   --  @param Message Custom message to use
   --  @return Modified error with custom message
   function Set_Custom_Message (Error : CLI_Error; Message : Aclida.UTF_8.UTF_8_String) return CLI_Error;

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
   function Format_Error (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String;

   --  Format error with ANSI colors for terminal.
   --  @param Error  The error to format
   --  @param Styles The error palette (defaults to Default_Error_Styles)
   --  @return Error message with ANSI color codes
   function Format_Error_Color
     (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return Aclida.UTF_8.UTF_8_String;

   --  Format suggestions for display.
   --  Returns "a similar name exists: 'X'" or "similar names exist: 'X', 'Y', 'Z'".
   --  @param Suggestions Array of suggestions to format
   --  @param Count Number of valid suggestions
   --  @param Styles The error palette (defaults to Default_Error_Styles)
   --  @return Formatted suggestion string, or empty if no suggestions
   function Format_Suggestions
     (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles := Default_Error_Styles)
      return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Error Inspection
   ---------------------------------------------------------------------------

   --  Check if error has suggestions
   function Has_Suggestions (Error : CLI_Error) return Boolean;

   --  Get suggestion count (at most Max_Error_Suggestions)
   function Get_Suggestion_Count (Error : CLI_Error) return Natural
   with Post => Get_Suggestion_Count'Result <= Max_Error_Suggestions;

   --  Get the suggestion at Index (1 .. Get_Suggestion_Count), in suggestion order
   function Get_Suggestion (Error : CLI_Error; Index : Positive) return Error_Suggestion
   with Pre => Index <= Get_Suggestion_Count (Error);

   --  Check if error has custom message
   function Has_Custom_Message (Error : CLI_Error) return Boolean;

   --  Get error category
   function Get_Category (Error : CLI_Error) return Error_Category;

   --  Get error message (base message, not formatted), with lower bound 1.
   function Get_Message (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Message'Result'First = 1;

   --  Get command path context, with lower bound 1 (empty when absent).
   function Get_Command_Path (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Command_Path'Result'First = 1;

   --  Get argument/option name context, with lower bound 1 (empty when absent).
   function Get_Argument_Name (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Argument_Name'Result'First = 1;

   --  Get the value that caused the error, with lower bound 1 (empty when absent).
   function Get_Provided_Value (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Provided_Value'Result'First = 1;

   --  Get the expected description, with lower bound 1 (empty when absent).
   function Get_Expected (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Expected'Result'First = 1;

   --  Get the got description, with lower bound 1 (empty when absent).
   function Get_Got (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Got'Result'First = 1;

   --  Get the custom message, with lower bound 1 (empty when absent).
   function Get_Custom_Message (Error : CLI_Error) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Custom_Message'Result'First = 1;

   ---------------------------------------------------------------------------
   --  Error Modification
   ---------------------------------------------------------------------------

   --  Add command path context
   function With_Command_Path (Error : CLI_Error; Path : Aclida.UTF_8.UTF_8_String) return CLI_Error;

   --  Add argument name context
   function With_Argument_Name (Error : CLI_Error; Name : Aclida.UTF_8.UTF_8_String) return CLI_Error;

private

   type Error_Suggestion is record
      Name_Text      : Aclida.UTF_8_Storage.Stored_String;
      Distance_Value : Natural := Natural'Last;
   end record;

   Empty_Suggestion : constant Error_Suggestion :=
     (Name_Text => Aclida.UTF_8_Storage.To_Stored (""), Distance_Value => Natural'Last);

   subtype Suggestion_Count_Range is Natural range 0 .. Max_Error_Suggestions;

   type Error_Content is record
      Message          : Aclida.UTF_8_Storage.Stored_String;
      Command_Path     : Aclida.UTF_8_Storage.Stored_String;
      Argument_Name    : Aclida.UTF_8_Storage.Stored_String;
      Provided_Value   : Aclida.UTF_8_Storage.Stored_String;
      Expected         : Aclida.UTF_8_Storage.Stored_String;
      Got              : Aclida.UTF_8_Storage.Stored_String;
      Custom_Message   : Aclida.UTF_8_Storage.Stored_String;
      Suggestions      : Suggestion_Storage;
      Suggestion_Count : Suggestion_Count_Range;
   end record;

   type Substitution is record
      Placeholder_Text : Aclida.UTF_8_Storage.Stored_String;
      Value_Text       : Aclida.UTF_8_Storage.Stored_String;
   end record;

   No_Error : constant CLI_Error :=
     (Category   => Parsing_Error,
      Has_Custom => False,
      Content    =>
        (Message          => <>,
         Command_Path     => <>,
         Argument_Name    => <>,
         Provided_Value   => <>,
         Expected         => <>,
         Got              => <>,
         Custom_Message   => <>,
         Suggestions      => [others => Empty_Suggestion],
         Suggestion_Count => 0));

end Aclida.CLI.Errors;
