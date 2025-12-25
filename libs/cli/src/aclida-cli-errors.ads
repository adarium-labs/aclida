-------------------------------------------------------------------------------
--  Aclida.CLI.Errors - Comprehensive CLI Error Message System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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
--    - FUNC-VAL-005: Contextual error messages with actionable suggestions
--
--  Example:
--    Error : constant CLI_Error := Unknown_Command_Error
--      ("comit", (+"commit", +"checkout", +"cherry-pick"));
--    Put_Line (Format_Error (Error));
--    --  Output: Unknown command 'comit'. Did you mean 'commit'?

with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Validation;

package Aclida.CLI.Errors is

   package Sug renames Aclida.CLI.Suggestions;
   package Val renames Aclida.CLI.Validation;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of suggestions to display
   Max_Display_Suggestions : constant := 3;

   --  Maximum length for formatted error messages
   Max_Error_Length : constant := 2048;

   --  Maximum number of template substitutions
   Max_Substitutions : constant := 8;

   ---------------------------------------------------------------------------
   --  Error Category Enumeration
   ---------------------------------------------------------------------------

   type Error_Category is
     (Parsing_Error,           --  Syntax error in command line input
      Validation_Error,        --  Value validation failure
      Unknown_Command,         --  Unrecognized command name
      Unknown_Option,          --  Unrecognized option flag
      Missing_Required,        --  Required argument/option not provided
      Arity_Mismatch,          --  Wrong number of values provided
      Invalid_Value,           --  Value fails type/constraint validation
      Relationship_Violation); --  Inter-option constraint failure

   ---------------------------------------------------------------------------
   --  CLI Error Type
   ---------------------------------------------------------------------------

   --  Maximum number of suggestions stored with error
   Max_Error_Suggestions : constant := Sug.Max_Suggestions;

   --  Suggestion storage for errors
   subtype Suggestion_Storage is Sug.Suggestion_Array (1 .. Max_Error_Suggestions);

   --  Comprehensive error record with context and suggestions
   type CLI_Error is record
      --  Error classification
      Category : Error_Category;

      --  Primary error message
      Message : Unbounded_String;

      --  Context information
      Command_Path   : Unbounded_String;  --  e.g., "git commit"
      Argument_Name  : Unbounded_String;  --  e.g., "--message" or "file"
      Provided_Value : Unbounded_String;  --  Value that caused the error

      --  Expected values (for arity/constraint errors)
      Expected : Unbounded_String;
      Got      : Unbounded_String;

      --  Suggestions for typo corrections
      Suggestions     : Suggestion_Storage;
      Suggestion_Count : Natural;

      --  Custom message override
      Custom_Message : Unbounded_String;
      Has_Custom     : Boolean;

      --  Optional: show help hint
      Show_Help_Hint : Boolean;
   end record;

   --  Empty error constant
   No_Error : constant CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Construction
   ---------------------------------------------------------------------------

   --  Create a basic error with category and message
   function Make_Error
     (Category : Error_Category;
      Message  : String) return CLI_Error;

   --  Create error with context
   function Make_Error
     (Category     : Error_Category;
      Message      : String;
      Command_Path : String;
      Arg_Name     : String := "") return CLI_Error;

   ---------------------------------------------------------------------------
   --  Error Factory Functions (Convenience Constructors)
   ---------------------------------------------------------------------------

   --  Create unknown command error with suggestions
   --  @param Input The unknown command entered by user
   --  @param Valid_Commands Array of valid command names for suggestions
   --  @return CLI_Error with category Unknown_Command and suggestions
   function Unknown_Command_Error
     (Input          : String;
      Valid_Commands : Sug.String_Array) return CLI_Error;

   --  Create unknown option error with suggestions
   --  @param Input The unknown option entered by user
   --  @param Valid_Options Array of valid option names for suggestions
   --  @return CLI_Error with category Unknown_Option and suggestions
   function Unknown_Option_Error
     (Input         : String;
      Valid_Options : Sug.String_Array) return CLI_Error;

   --  Create missing required argument/option error
   --  @param Argument_Name Name of the missing argument/option
   --  @param Is_Option True if this is an option, False for positional argument
   --  @return CLI_Error with category Missing_Required
   function Missing_Required_Error
     (Argument_Name : String;
      Is_Option     : Boolean := False) return CLI_Error;

   --  Create arity mismatch error
   --  @param Argument_Name Name of the argument with wrong arity
   --  @param Expected Expected number or range description
   --  @param Got Actual number received
   --  @return CLI_Error with category Arity_Mismatch
   function Arity_Error
     (Argument_Name : String;
      Expected      : String;
      Got           : Natural) return CLI_Error;

   --  Create validation error
   --  @param Argument_Name Name of the argument that failed validation
   --  @param Value The value that failed
   --  @param Message Validation failure message
   --  @return CLI_Error with category Validation_Error
   function Validation_Error_Create
     (Argument_Name : String;
      Value         : String;
      Message       : String) return CLI_Error;

   --  Create invalid value error (type conversion failure)
   --  @param Argument_Name Name of the argument
   --  @param Value The invalid value
   --  @param Expected_Type Description of expected type
   --  @return CLI_Error with category Invalid_Value
   function Invalid_Value_Error
     (Argument_Name : String;
      Value         : String;
      Expected_Type : String) return CLI_Error;

   --  Create relationship violation error
   --  @param Message Description of the violated relationship
   --  @param Involved_Args Names of arguments involved
   --  @return CLI_Error with category Relationship_Violation
   function Relationship_Error
     (Message       : String;
      Involved_Args : String := "") return CLI_Error;

   --  Create parsing error
   --  @param Message Description of the parsing error
   --  @param Position Position in input where error occurred (optional)
   --  @return CLI_Error with category Parsing_Error
   function Parsing_Error_Create
     (Message  : String;
      Position : Natural := 0) return CLI_Error;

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
      Argument_Name : String;
      Value         : String := "") return CLI_Error;

   --  Convert aggregate validation result to array of CLI_Errors
   --  @param Result The aggregate result containing multiple errors
   --  @param Argument_Name Name of the validated argument
   --  @param Value The value that was validated
   --  @return Array of CLI_Errors (one per validation error)
   type CLI_Error_Array is array (Positive range <>) of CLI_Error;

   function From_Aggregate_Result
     (Result        : Val.Aggregate_Result;
      Argument_Name : String;
      Value         : String := "") return CLI_Error_Array;

   ---------------------------------------------------------------------------
   --  Custom Message Support (FUNC-VAL-005)
   ---------------------------------------------------------------------------

   --  Set custom message on an error (overrides default formatting)
   --  @param Error The error to modify
   --  @param Message Custom message to use
   --  @return Modified error with custom message
   function Set_Custom_Message
     (Error   : CLI_Error;
      Message : String) return CLI_Error;

   --  Template substitution entry
   type Substitution is record
      Placeholder : Unbounded_String;  --  e.g., "{name}"
      Value       : Unbounded_String;  --  Replacement value
   end record;

   type Substitution_Array is array (Positive range <>) of Substitution;

   --  Format a message template with substitutions
   --  Placeholders: {name}, {value}, {expected}, {got}
   --  @param Template Template string with placeholders
   --  @param Subs Array of substitutions to apply
   --  @return Formatted string with substitutions applied
   function Format_With_Template
     (Template : String;
      Subs     : Substitution_Array) return String;

   --  Create substitution from key-value pair
   function Make_Sub (Key, Value : String) return Substitution;

   ---------------------------------------------------------------------------
   --  Error Formatting
   ---------------------------------------------------------------------------

   --  Format error for display (plain text)
   --  @param Error The error to format
   --  @return User-friendly error message string
   function Format_Error (Error : CLI_Error) return String;

   --  Format error with ANSI colors for terminal
   --  @param Error The error to format
   --  @return Error message with ANSI color codes
   function Format_Error_Color (Error : CLI_Error) return String;

   --  Format suggestions for display
   --  Returns "Did you mean 'X'?" or "Did you mean one of: 'X', 'Y', 'Z'?"
   --  @param Suggestions Array of suggestions to format
   --  @param Count Number of valid suggestions
   --  @return Formatted suggestion string, or empty if no suggestions
   function Format_Suggestions
     (Suggestions : Suggestion_Storage;
      Count       : Natural) return String;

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

   --  Get error message (base message, not formatted)
   function Get_Message (Error : CLI_Error) return String;

   --  Get command path context
   function Get_Command_Path (Error : CLI_Error) return String;

   --  Get argument/option name context
   function Get_Argument_Name (Error : CLI_Error) return String;

   ---------------------------------------------------------------------------
   --  Error Modification
   ---------------------------------------------------------------------------

   --  Add command path context
   function With_Command_Path
     (Error : CLI_Error;
      Path  : String) return CLI_Error;

   --  Add argument name context
   function With_Argument_Name
     (Error : CLI_Error;
      Name  : String) return CLI_Error;

   --  Enable/disable help hint
   function With_Help_Hint
     (Error : CLI_Error;
      Show  : Boolean) return CLI_Error;

private

   No_Error : constant CLI_Error :=
     (Category         => Parsing_Error,
      Message          => Null_Unbounded_String,
      Command_Path     => Null_Unbounded_String,
      Argument_Name    => Null_Unbounded_String,
      Provided_Value   => Null_Unbounded_String,
      Expected         => Null_Unbounded_String,
      Got              => Null_Unbounded_String,
      Suggestions      => [others => Sug.No_Suggestion],
      Suggestion_Count => 0,
      Custom_Message   => Null_Unbounded_String,
      Has_Custom       => False,
      Show_Help_Hint   => True);

end Aclida.CLI.Errors;
