-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer - Command-Line Lexical Analyzer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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
--    - Combined short options: -vf expands to -v -f.  Without declared
--      definitions the lexer cannot know which short options take a value,
--      so it treats every valid short-option character of a cluster as a
--      short option (the declaration-free rule): -n5 gives -n -5, matching
--      Tokenize_Args_With_Options for flags.  Only '=' separates an attached
--      value (-o=value, -o=); a declaration-aware tokenizer gives a
--      value-taking option the rest of its cluster
--    - Long options: --verbose, --file, --output
--    - Long option with value: --output=file.txt or --output file.txt
--    - Delimiter: -- (forces all following arguments as positional)
--    - Variadic separator: ++ (terminates variadic argument value collection)
--    - Stdio marker: - (single dash indicating stdin/stdout)
--    - Positional arguments: any text not matching option patterns
--    - Quoted arguments: "hello world", 'single quoted'
--    - Escaped characters: \", \\, \n, etc.
--    - Empty argv element: an Argument token holding "" (FUNC-PARSE-030)
--    - Short option with attached value: -ovalue and -o=value both give
--      "value" (one leading '=' stripped; -o= gives ""); the parser decides
--      whether a missing attached value takes the next word (required value)
--      or is a bare occurrence (optional value, FUNC-PARSE-029)
--
--  Delimiter-separated values are NOT split here: the binder splits each
--  value on the option's declared delimiters (FUNC-PARSE-015, ADR-0031).

with Ada.Containers;
with Aclida_Cli_Config;
with Aclida.CLI.Parsing.Tokens;
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with String_Types; use String_Types;
private with Aclida.CLI.Boundary_Cuts;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Parsing.Lexer
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Tok renames Aclida.CLI.Parsing.Tokens;

   ---------------------------------------------------------------------------
   --  Lexer Result Type
   ---------------------------------------------------------------------------

   type Tokenize_Status is (Status_Success, Status_Error);

   --  A discriminated result: the tokens are always present, the diagnostic
   --  only in the error variant (ADR-0030 amendment, Track 2 W1-RD).  The
   --  discriminant has a default, so the object is mutable; the capacity
   --  failure reports Kind => Error_Too_Many_Arguments.
   type Tokenize_Result (Status : Tokenize_Status := Status_Success) is record
      Tokens : Tok.Token_Vector (Tok.Max_Tokens);
      case Status is
         when Status_Error =>
            Error : Parse_Diagnostic;

         when Status_Success =>
            null;
      end case;
   end record;

   function Is_Success (Result : Tokenize_Result) return Boolean
   is (Result.Status = Status_Success);

   function Is_Error (Result : Tokenize_Result) return Boolean
   is (Result.Status = Status_Error);

   --  The diagnostic of a failed tokenization; callers must not read a field
   --  of the wrong variant.
   function Error_Of (Result : Tokenize_Result) return Parse_Diagnostic
   with Pre => Is_Error (Result);

   ---------------------------------------------------------------------------
   --  Token Classification Utilities
   ---------------------------------------------------------------------------

   function Is_Long_Option_String (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (S'Length >= 3 and then S (S'First) = '-' and then S (S'First + 1) = '-' and then S (S'First + 2) /= '-')
   with Pre => S'Length >= 1;

   function Is_Short_Option_String (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (S'Length >= 2 and then S (S'First) = '-' and then S (S'First + 1) /= '-' and then S (S'First + 1) /= ' ')
   with Pre => S'Length >= 1;

   function Is_Delimiter_String (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (S'Length = 2 and then S (S'First) = '-' and then S (S'First + 1) = '-');

   --  @relation(FUNC-PARSE-020)
   function Is_Variadic_Sep_String (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (S'Length = 2 and then S (S'First) = '+' and then S (S'First + 1) = '+');

   function Is_Stdio_String (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (S'Length = 1 and then S (S'First) = '-');

   --  True when S is a signed decimal with a fractional part ("-1.5"): such a
   --  word is an argument, not a short cluster.
   function Looks_Like_Negative_Number (S : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Long option names accept any Unicode letter, decimal digit, '-' or '_'.
   --  Backed by anystrings' classification primitives so a name like "café"
   --  tokenizes on every backend (Latin-1 on standard, full Unicode on vss).
   function Is_Option_Char (C : Character_Type) return Boolean
   is (Is_Letter (C) or else Is_Digit (C) or else C = '-' or else C = '_');

   --  @relation(FUNC-PARSE-019)
   function Is_Valid_Short_Option_Char (C : Character_Type) return Boolean
   is (C in '!' .. '~' and then C /= '-' and then C /= ':' and then C /= ';');

   --  Whitespace recognised by the lexer: SP / HT / LF / CR. We intentionally
   --  keep this narrower than String_Types.Is_Whitespace (which also accepts
   --  VT/FF and Unicode space separators) so token boundaries stay stable.
   function Is_Whitespace (C : Character_Type) return Boolean
   is (C = ' '
       or else C = Character_Type'Val (9)
       or else C = Character_Type'Val (10)
       or else C = Character_Type'Val (13));

   ---------------------------------------------------------------------------
   --  Option-Aware Tokenization Support (POSIX Guideline 5)
   ---------------------------------------------------------------------------

   Max_Option_Defs : constant := Aclida_Cli_Config.Max_Option_Defs;

   type Lexer_Option_Def is record
      Short_Name     : Character_Type;
      Requires_Value : Boolean;
   end record;

   type Lexer_Option_Def_Array is array (Positive range <>) of Lexer_Option_Def;

   No_Option_Defs : constant Lexer_Option_Def_Array (1 .. 0) := [others => (Character_Type'Val (0), False)];

   ---------------------------------------------------------------------------
   --  Classification by Command Level (FUNC-PARSE-027, amended)
   ---------------------------------------------------------------------------

   --  A lexer definition declared at a command level (0 = root); Inherited
   --  makes it visible at the levels below.
   type Leveled_Option_Def is record
      Def       : Lexer_Option_Def;
      Level     : Natural := 0;
      Inherited : Boolean := True;
   end record;

   type Leveled_Option_Def_Array is array (Positive range <>) of Leveled_Option_Def;

   --  Command level of each argv element, indexed like the argv vector.
   type Level_Array is array (Positive range <>) of Natural;

   --  Tokenize_Args_With_Options, reading each element with the definitions
   --  visible at its level (Levels (I) is the level of argv element I; Levels
   --  is as long as Args):
   --  the definition of the greatest level <= that level, own level or
   --  inherited.  Every token records its level (Tok.Token.Level).
   --  An empty element yields an Argument token holding "" (whole-element
   --  location); a value-taking short option strips one leading '=' from
   --  the rest of its cluster.
   --  @relation(FUNC-PARSE-027) @relation(FUNC-DIAG-001) @relation(FUNC-PARSE-030)
   function Tokenize_Args_Leveled
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Leveled_Option_Def_Array; Levels : Level_Array)
      return Tokenize_Result
   with
     Pre  => Levels'First = 1 and then Levels'Length = Natural (Aclida.Containers.String_Vectors.Length (Args)),
     Post => (if Is_Success (Tokenize_Args_Leveled'Result) then Tok.Length (Tokenize_Args_Leveled'Result.Tokens) >= 1);

   --  Value splitting is not a lexer concern (ADR-0031 §3): the binder splits
   --  each value word on the option's declared delimiters
   --  (Aclida.CLI.Arguments.Split_Option_Value); Split_Value and the
   --  Value_Delimiter subtype were removed.

private

   ---------------------------------------------------------------------------
   --  Lexer State Types (internal, W1-RD)
   ---------------------------------------------------------------------------

   --  The lexer is a state machine; only State_Start and
   --  State_After_Delimiter are reached by the current tokenizers.
   type Lexer_State is
     (State_Start,
      State_In_Short_Opts,
      State_In_Long_Opt,
      State_In_Value,
      State_In_Quoted,
      State_After_Delimiter,
      State_Done);

   --  Cross-element lexer state.  It is not public API (W1-RD): callers use
   --  Tokenize_Args_Leveled directly.
   type Lexer_Context is record
      State : Lexer_State;
   end record;

   Initial_Context : constant Lexer_Context := (State => State_Start);

   ---------------------------------------------------------------------------
   --  String Tokenization Entry Points (not public API, Track 2 study Q3)
   ---------------------------------------------------------------------------

   --  Production tokenizes argv through the public Tokenize_Args_Leveled.
   --  These string entry points are reached only by the test project, through
   --  Aclida.CLI.Parsing.Lexer.Test_Seam, which forwards to them.
   --  @relation(FUNC-PARSE-001)
   function Tokenize (Input : Aclida.UTF_8.UTF_8_String) return Tokenize_Result
   with
     Pre  => Input'Length <= 10_000,
     Post => (if Is_Success (Tokenize'Result) then Tok.Length (Tokenize'Result.Tokens) >= 1);

   --  @relation(FUNC-PARSE-001)
   function Tokenize_Args (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result
   with Post => (if Is_Success (Tokenize_Args'Result) then Tok.Length (Tokenize_Args'Result.Tokens) >= 1);

   --  Every token records the argv element it comes from and its code-point
   --  range inside it (Tok.Token.Loc, ADR-0030).
   --  @relation(FUNC-PARSE-001) @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018)
   function Tokenize_Args_With_Options
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result
   with
     Post =>
       (if Is_Success (Tokenize_Args_With_Options'Result)
        then Tok.Length (Tokenize_Args_With_Options'Result.Tokens) >= 1);

   --  A token vector whose capacity is Max_Tokens, the capacity every lexer
   --  result is created with; the lexer's appends rely on it statically.
   subtype Max_Token_Vector is Tok.Token_Vector (Tok.Max_Tokens);

   --  An empty Arg is a valid, present argument (an explicitly quoted empty
   --  word); the body handles it before any length-sensitive classification.
   procedure Process_Argument
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   with Post => (if Success then Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens'Old));

   --  Append one long option (and its attached value, if any).  Success is
   --  False only when the token capacity is exhausted; the appends never
   --  exceed it (llr_8_parse.50).
   procedure Process_Long_Option
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   with
     Pre  => Arg'Length >= 3 and then Arg (Arg'First) = '-' and then Arg (Arg'First + 1) = '-',
     Post => Tok.Length (Result_Tokens) in Tok.Length (Result_Tokens)'Old .. Tok.Length (Result_Tokens)'Old + 2;

   --  Append the tokens of one short-option cluster.  Without declarations
   --  every valid short-option character in the cluster is a short option
   --  (-n5 => Short n, Short 5); only a leading '=' in the remainder gives
   --  an attached value (-o=v => Short o, Value "v").  Success is False only
   --  when the token capacity is exhausted (llr_8_parse.50); a partial
   --  cluster is left for the caller to discard with the error status.
   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   procedure Process_Short_Options
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   with
     Pre  => Arg'Length >= 2 and then Arg (Arg'First) = '-' and then Arg (Arg'First + 1) /= '-',
     Post => Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens)'Old;

   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   procedure Process_Short_Options_With_Defs
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Option_Defs   : Lexer_Option_Def_Array;
      Success       : out Boolean)
   with Pre => Arg'Length >= 2 and then Arg (Arg'First) = '-' and then Arg (Arg'First + 1) /= '-';

   --  Start - 1 is a boundary of Input (a sequence starts there, or it is the
   --  end of Input): the whitespace skipped is ASCII, so the result, when
   --  there is one, is a boundary as well.
   function Skip_Whitespace (Input : Aclida.UTF_8.UTF_8_String; Start : Positive) return Natural
   with
     Pre  =>
       Input'Length < Natural'Last
       and then Start - 1 <= Input'Length
       and then Boundary_Cuts.Is_Boundary (Input, Start - 1),
     Post =>
       Skip_Whitespace'Result = 0
       or else (Skip_Whitespace'Result >= Start
                and then Skip_Whitespace'Result <= Input'Length
                and then Boundary_Cuts.Is_Boundary (Input, Skip_Whitespace'Result - 1));

   --  The word starting at Start_Pos, a boundary of Input (the octet before
   --  it ends a sequence): Word is its decoded text, held in the private
   --  storage of the lexer (no String_Type); Had_Word is True whenever a
   --  word was present, independently of its decoded length (an explicitly
   --  quoted empty word).  The word ends at a boundary of Input.
   procedure Extract_Word
     (Input     : Aclida.UTF_8.UTF_8_String;
      Start_Pos : Positive;
      End_Pos   : out Natural;
      Word      : out Aclida.UTF_8_Storage.Stored_String;
      Had_Word  : out Boolean)
   with
     Pre  =>
       Input'Length < Natural'Last
       and then Start_Pos <= Input'Length
       and then Boundary_Cuts.Is_Boundary (Input, Start_Pos - 1),
     Post => End_Pos <= Input'Length and then Boundary_Cuts.Is_Boundary (Input, End_Pos);

end Aclida.CLI.Parsing.Lexer;
