-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer - Command-Line Lexical Analyzer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Lexical analyzer for command-line argument tokenization.
--
--  @description
--  This package provides lexical analysis (tokenization) of command-line
--  arguments following POSIX/GNU conventions. The lexer processes input
--  character-by-character using a state machine and produces a sequence
--  of tokens that can be consumed by the parser.
--
--  Supported Syntax:
--    - Short options: -v, -f, -o (single character after single dash)
--    - Combined short options: -vf expands to -v -f
--    - Short option with value: -ovalue or -o value
--    - Long options: --verbose, --file, --output
--    - Long option with value: --output=file.txt or --output file.txt
--    - Delimiter: -- (forces all following arguments as positional)
--    - Variadic separator: ++ (terminates variadic argument value collection)
--    - Stdio marker: - (single dash indicating stdin/stdout)
--    - Positional arguments: any text not matching option patterns
--    - Quoted arguments: "hello world", 'single quoted'
--    - Escaped characters: \", \\, \n, etc.
--    - Delimiter-separated values: val1,val2 or val1:val2
--
--  The lexer is designed for SPARK Gold level verification with
--  preconditions, postconditions, and loop invariants where appropriate.
--
--  SPARK Verification Status (Task 3.4):
--    - 77 proof obligations verified
--    - Deferred proofs documented inline with "SPARK Proof Deferred:" comments
--    - Key limitations: Unbounded_String operations, loop termination
--    - Full verification targeted for Phase 8
--
--  Example:
--    Input: "--verbose -o output.txt -- extra"
--    Tokens: [Long_Option("verbose"), Short_Option("o"),
--             Option_Value("output.txt"), Delimiter("--"),
--             Argument("extra"), End_Of_Input]
--
--  Example with variadic separator:
--    Input: "files a b c ++ --output result.txt"
--    Tokens: [Argument("files"), Argument("a"), Argument("b"), Argument("c"),
--             Variadic_Sep("++"), Long_Option("output"),
--             Option_Value("result.txt"), End_Of_Input]
--
--  Tokenization Modes:
--
--  1. Heuristic Mode (Tokenize):
--     Uses pattern matching to distinguish combined flags from attached values.
--     Best for simple cases; may be ambiguous for numeric options.
--     Example: -vfo is split as flags -v -f -o
--     Example: -o123 is split as option -o with value "123"
--
--  2. Option-Aware Mode (Tokenize_Args_With_Options):
--     Uses option definitions for precise POSIX Guideline 5 compliance.
--     Required for unambiguous handling of numeric options.
--     Example: -12 with -1,-2 as flags → flags -1 -2
--     Example: -12 with -1 requiring value → option -1 with value "2"
--
--  Numeric Options and Negative Numbers:
--
--  Per POSIX, numeric characters (0-9) are valid short option names.
--  However, this creates ambiguity:
--    - "-12" could be flags -1 -2 or option -1 with value "2"
--    - "-2.5" could be option -2 with value ".5" or negative decimal
--
--  Resolution:
--    - Negative decimals (-X.Y pattern) are always treated as arguments
--    - Numeric option ambiguity requires option definitions to resolve
--    - Use Tokenize_Args_With_Options for numeric option support
--
--  Requirements Coverage:
--    - FUNC-PARSE-001: POSIX/GNU syntax support
--    - FUNC-PARSE-006: Ambiguity resolution (-- delimiter)
--    - FUNC-PARSE-017: POSIX short option attached values (-p1234)
--    - FUNC-PARSE-018: POSIX combined options with values (-vp1234)
--    - FUNC-PARSE-019: POSIX valid short option characters
--    - FUNC-PARSE-020: Variadic separator (++)
--
--  Architecture:
--    - ADR-0007: Lexer+Parser architecture rationale
--    - ADR-0012: POSIX Short Option Syntax Compliance

with Ada.Containers;
with Aclida.CLI.Parsing.Tokens;
with Aclida.Containers.String_Vectors;
with Aclida.Standard_String_Operations;

package Aclida.CLI.Parsing.Lexer with SPARK_Mode is

   use type Ada.Containers.Count_Type;

   package Tok renames Aclida.CLI.Parsing.Tokens;
   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  Lexer State Types
   ---------------------------------------------------------------------------

   --  Internal state of the lexer during tokenization
   type Lexer_State is
     (State_Start,           --  Initial state, ready for next argument
      State_In_Short_Opts,   --  Processing combined short options (-abc)
      State_In_Long_Opt,     --  Processing long option name
      State_In_Value,        --  Processing option value or argument
      State_In_Quoted,       --  Inside quoted string
      State_After_Delimiter, --  After "--", all args are positional
      State_Done);           --  Tokenization complete

   --  Quote character being processed
   type Quote_Kind is (No_Quote, Single_Quote, Double_Quote);

   ---------------------------------------------------------------------------
   --  Lexer Context Record
   ---------------------------------------------------------------------------

   --  Holds the current state of the lexer during tokenization.
   --  This record is passed through the tokenization process to maintain
   --  context between function calls.
   type Lexer_Context is record
      State           : Lexer_State;
      Current_Quote   : Quote_Kind;
      Escape_Next     : Boolean;       --  Next character is escaped
      Short_Opt_Index : Natural;       --  Position in combined short opts
      Current_Arg     : Ops.Unbounded_String;  --  Current argument being processed
   end record;

   --  Initial lexer context
   Initial_Context : constant Lexer_Context :=
     (State           => State_Start,
      Current_Quote   => No_Quote,
      Escape_Next     => False,
      Short_Opt_Index => 0,
      Current_Arg     => Ops.Null_Unbounded_String);

   ---------------------------------------------------------------------------
   --  Lexer Result Type
   ---------------------------------------------------------------------------

   --  Result of tokenization, includes success status
   type Tokenize_Status is (Status_Success, Status_Error);

   --  Result record for tokenization
   type Tokenize_Result is record
      Status         : Tokenize_Status;
      Tokens         : Tok.Token_Vector (Tok.Max_Tokens);
      Error_Message  : Ops.Unbounded_String;
      Error_Position : Natural;
   end record;

   --  Check if tokenization succeeded
   function Is_Success (Result : Tokenize_Result) return Boolean
   is (Result.Status = Status_Success);

   ---------------------------------------------------------------------------
   --  Main Tokenization Interface
   ---------------------------------------------------------------------------

   --  Tokenize a single command-line string into a sequence of tokens.
   --  The input string contains all arguments separated by whitespace.
   --
   --  @param Input The raw command-line string to tokenize
   --  @return Tokenize_Result containing tokens on success, or error info
   --
   --  Precondition: Input length must be within reasonable bounds
   --  Postcondition: On success, result contains at least End_Of_Input token
   function Tokenize (Input : String) return Tokenize_Result
   with
     Pre  => Input'Length <= 10_000,
     Post => (if Is_Success (Tokenize'Result)
              then Tok.Length (Tokenize'Result.Tokens) >= 1);

   --  Tokenize from a vector of individual argument strings.
   --  This is useful when arguments are already split (e.g., from main args).
   --
   --  @param Args Vector of individual argument strings
   --  @return Tokenize_Result containing tokens on success, or error info
   function Tokenize_Args
     (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result
   with
     Post => (if Is_Success (Tokenize_Args'Result)
              then Tok.Length (Tokenize_Args'Result.Tokens) >= 1);

   ---------------------------------------------------------------------------
   --  Token Classification Utilities
   ---------------------------------------------------------------------------

   --  Check if a string represents a long option (starts with "--")
   function Is_Long_Option_String (S : String) return Boolean
   is (S'Length >= 3
       and then S (S'First) = '-'
       and then S (S'First + 1) = '-'
       and then S (S'First + 2) /= '-')
   with Pre => S'Length >= 1;

   --  Check if a string represents a short option (starts with "-")
   function Is_Short_Option_String (S : String) return Boolean
   is (S'Length >= 2
       and then S (S'First) = '-'
       and then S (S'First + 1) /= '-'
       and then S (S'First + 1) /= ' ')
   with Pre => S'Length >= 1;

   --  Check if a string is the delimiter "--"
   function Is_Delimiter_String (S : String) return Boolean
   is (S'Length = 2
       and then S (S'First) = '-'
       and then S (S'First + 1) = '-');

   --  Check if a string is the variadic separator "++"
   function Is_Variadic_Sep_String (S : String) return Boolean
   is (S'Length = 2
       and then S (S'First) = '+'
       and then S (S'First + 1) = '+');

   --  Check if a string is the stdio marker "-"
   function Is_Stdio_String (S : String) return Boolean
   is (S'Length = 1 and then S (S'First) = '-');

   --  Check if a string looks like a negative number (e.g., -2.5, -123.456).
   --  These should be treated as arguments, not short options.
   --  Pattern: -DIGIT[DIGIT...].DIGIT[DIGIT...]
   function Looks_Like_Negative_Number (S : String) return Boolean;

   --  Check if a character is a valid option name character (for long options)
   function Is_Option_Char (C : Character) return Boolean
   is (C in 'a' .. 'z' or else C in 'A' .. 'Z'
       or else C in '0' .. '9' or else C = '-' or else C = '_');

   --  Check if a character is a valid short option character per POSIX.
   --  Per POSIX Utility Syntax Guidelines, short options accept any visible
   --  ASCII character (33-126) EXCEPT:
   --    - '-' (ASCII 45) — conflicts with long option prefix --
   --    - ':' (ASCII 58) — used in option string syntax for argument requirements
   --    - ';' (ASCII 59) — shell command separator
   --  This enables common special options like -?, -@, -+, -#, -!
   function Is_Valid_Short_Option_Char (C : Character) return Boolean
   is (C in '!' .. '~' and then C /= '-' and then C /= ':' and then C /= ';');

   --  Check if a character is whitespace
   function Is_Whitespace (C : Character) return Boolean
   is (C = ' ' or else C = ASCII.HT or else C = ASCII.LF or else C = ASCII.CR);

   ---------------------------------------------------------------------------
   --  Option-Aware Tokenization Support (POSIX Guideline 5)
   ---------------------------------------------------------------------------

   --  Maximum number of option definitions for option-aware tokenization
   Max_Option_Defs : constant := 100;

   --  Option definition for lexer tokenization decisions.
   --  Used to distinguish between combined flags (-abc) and options with
   --  attached values (-ovalue) per POSIX Utility Syntax Guidelines.
   type Lexer_Option_Def is record
      Short_Name     : Character;  --  Short option character (NUL if none)
      Requires_Value : Boolean;    --  True if option expects a value
   end record;

   --  Array of option definitions for tokenization
   type Lexer_Option_Def_Array is
     array (Positive range <>) of Lexer_Option_Def;

   --  Empty option definitions array
   No_Option_Defs : constant Lexer_Option_Def_Array (1 .. 0) :=
     (others => (ASCII.NUL, False));

   --  Tokenize from a vector of argument strings with option definitions.
   --  This enables correct POSIX Guideline 5 compliant tokenization of patterns:
   --    -ftext  (option f with value "text" when f requires value)
   --    -vp1234 (flag v + option p with value "1234")
   --    -abcovalue (flags a,b,c + option o with value)
   --
   --  Numeric Option Support:
   --  This function is REQUIRED for unambiguous handling of numeric options.
   --  Without option definitions, patterns like -12 are ambiguous:
   --    - With -1,-2 as flags: produces Short_Option("1") + Short_Option("2")
   --    - With -1 requiring value: produces Short_Option("1") + Option_Value("2")
   --
   --  Note: Negative decimals (e.g., -2.5) are always treated as positional
   --  arguments regardless of option definitions.
   --
   --  @param Args Vector of individual argument strings
   --  @param Option_Defs Array of option definitions for short options
   --  @return Tokenize_Result containing tokens on success, or error info
   function Tokenize_Args_With_Options
     (Args        : Aclida.Containers.String_Vectors.Vector;
      Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result
   with
     Post => (if Is_Success (Tokenize_Args_With_Options'Result)
              then Tok.Length (Tokenize_Args_With_Options'Result.Tokens) >= 1);

   ---------------------------------------------------------------------------
   --  Value Delimiter Support
   ---------------------------------------------------------------------------

   --  Delimiter characters for splitting multi-values (comma, colon per MVP)
   subtype Value_Delimiter is Character
     with Static_Predicate => Value_Delimiter in ',' | ':';

   --  Split a value string on delimiter characters into multiple tokens.
   --  Used for comma-separated or colon-separated value lists.
   --
   --  @param Value The value string to split
   --  @param Delimiter The delimiter character to split on
   --  @param Result Vector to append split values to
   procedure Split_Value
     (Value     : String;
      Delimiter : Value_Delimiter;
      Result    : in out Tok.Token_Vector)
   with
     Pre  => Value'Length > 0
             and then Natural (Tok.Length (Result)) < Tok.Max_Tokens - 100,
     Post => Tok.Length (Result) >= Tok.Length (Result'Old);

private

   ---------------------------------------------------------------------------
   --  Internal Tokenization Procedures
   ---------------------------------------------------------------------------

   --  Process a single argument string and add resulting tokens to vector.
   --  This is the core tokenization logic called for each argument.
   procedure Process_Argument
     (Arg            : String;
      Context        : in out Lexer_Context;
      Result_Tokens  : in out Tok.Token_Vector;
      Success        : out Boolean;
      Error_Msg      : out Ops.Unbounded_String)
   with
     Pre  => Arg'Length > 0
             and then Natural (Tok.Length (Result_Tokens)) < Tok.Max_Tokens - 10,
     Post => (if Success then
                Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens'Old));

   --  Process a long option argument (--name or --name=value)
   procedure Process_Long_Option
     (Arg            : String;
      Context        : in out Lexer_Context;
      Result_Tokens  : in out Tok.Token_Vector)
   with
     Pre  => Arg'Length >= 3
             and then Arg (Arg'First .. Arg'First + 1) = "--"
             and then Natural (Tok.Length (Result_Tokens)) < Tok.Max_Tokens - 5;

   --  Process short option(s) argument (-v or -vf or -ovalue)
   procedure Process_Short_Options
     (Arg            : String;
      Context        : in out Lexer_Context;
      Result_Tokens  : in out Tok.Token_Vector)
   with
     Pre  => Arg'Length >= 2
             and then Arg (Arg'First) = '-'
             and then Arg (Arg'First + 1) /= '-'
             and then Natural (Tok.Length (Result_Tokens)) < Tok.Max_Tokens - 50;

   --  Process short option(s) with option definitions for POSIX compliance.
   --  Uses option definitions to correctly tokenize patterns like -vp1234
   --  (flag v + option p with value "1234") per POSIX Guideline 5.
   procedure Process_Short_Options_With_Defs
     (Arg            : String;
      Context        : in Out Lexer_Context;
      Result_Tokens  : in Out Tok.Token_Vector;
      Option_Defs    : Lexer_Option_Def_Array)
   with
     Pre  => Arg'Length >= 2
             and then Arg (Arg'First) = '-'
             and then Arg (Arg'First + 1) /= '-'
             and then Natural (Tok.Length (Result_Tokens)) < Tok.Max_Tokens - 50;

   --  Process a quoted string, handling escapes
   procedure Process_Quoted_String
     (Input          : String;
      Start_Pos      : Positive;
      Quote_Char     : Character;
      End_Pos        : out Positive;
      Result_Value   : out Ops.Unbounded_String)
   with
     Pre  => Start_Pos <= Input'Last
             and then Start_Pos >= Input'First
             and then (Quote_Char = '"' or else Quote_Char = ''');

   --  Skip whitespace in input string, returns position of next non-whitespace
   function Skip_Whitespace (Input : String; Start : Positive) return Natural
   with
     Pre  => Start >= Input'First,
     Post => Skip_Whitespace'Result = 0
             or else (Skip_Whitespace'Result >= Start
                      and then Skip_Whitespace'Result <= Input'Last);

   --  Extract next word from input (delimited by whitespace or quotes)
   procedure Extract_Word
     (Input     : String;
      Start_Pos : Positive;
      End_Pos   : out Natural;
      Word      : out Ops.Unbounded_String)
   with
     Pre  => Start_Pos >= Input'First and then Start_Pos <= Input'Last;

end Aclida.CLI.Parsing.Lexer;
