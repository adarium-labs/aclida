-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Parser - Command-Line Parser
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Parser for command-line arguments that consumes tokens and builds an AST.
--
--  @description
--  This package provides parsing of tokenized command-line arguments into
--  a structured Abstract Syntax Tree (AST). The parser consumes tokens from
--  the lexer and produces a Parse_Tree containing all parsed options,
--  flags, and positional arguments.
--
--  Parsing Strategy:
--    1. Consume tokens sequentially from lexer output
--    2. For options (short/long), look ahead for Option_Value token
--    3. Track positional arguments with 1-based indexing
--    4. Handle delimiter (--) to force remaining as positional
--    5. Handle variadic separator (++) to mark end of variadic values
--    6. Build AST nodes for each parsed element
--
--  Parser Features:
--    - Option-value association (automatic lookahead)
--    - Combined short option expansion (already done by lexer)
--    - Positional argument tracking
--    - Delimiter handling (-- forces positional)
--    - Variadic separator handling (++ terminates variadic collection)
--    - Stdio marker recognition (-)
--
--  Error Handling:
--    - Returns Parse_Result with success/failure status
--    - Error messages include position for diagnostics
--    - Recoverable errors allow partial parsing
--
--  Requirements Coverage:
--    - FUNC-PARSE-021: Space-separated option values (--port 3000) @relation(FUNC-PARSE-021)
--    - FUNC-PARSE-022: Nested subcommand resolution @relation(FUNC-PARSE-022)
--    - FUNC-PARSE-024: Per-occurrence arity; bounded variadic capture
--      (Option_Def.Max_Values, continuation nodes) @relation(FUNC-PARSE-024)
--    - FUNC-PARSE-015: Field-counting variadic loop for delimited options
--      (Option_Def.Delimiters) @relation(FUNC-PARSE-015)
--    - FUNC-PARSE-029: Optional-value options: attached value only, bare
--      occurrence (Option_Def.Optional_Value) @relation(FUNC-PARSE-029)
--    - FUNC-PARSE-030: An empty value token is a value @relation(FUNC-PARSE-030)
--
--  Architecture:
--    - ADR-0007: Lexer-Parser Architecture
--    - ADR-0002 (applicative parser composition) is superseded and was
--      never built (ADR-0007, ADR-0013)
--
--  SPARK Status: SPARK_Mode => On.  Deferred proofs are documented inline
--  with "SPARK Proof Deferred:" comments.  libs/cli does not pass GNATprove
--  yet (KI-039); the target is the ADR-0003 ladder (AoRTE on libs/cli).
--
--  Example:
--    Tokens: [Long_Option("verbose"), Short_Option("o"),
--             Option_Value("out.txt"), Argument("input.txt")]
--    AST: Parse_Tree with verbose flag, -o option with value, input argument

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida_Cli_Config;
with Aclida.CLI.Parsing.Tokens;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Short_Names;
with Aclida.UTF_8;

package Aclida.CLI.Parsing.Parser
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Tok renames Aclida.CLI.Parsing.Tokens;
   package AST renames Aclida.CLI.Parsing.AST;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Handling Mode (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Determines parser behavior when encountering an unregistered option/flag.
   --  @relation(FUNC-PARSE-007)
   type Unknown_Parameter_Mode is
     (Mode_Strict,      --  Error on unknown (default, current behavior)
      Mode_Permissive,  --  Silently ignore unknown options
      Mode_Collector);  --  Store unknown options for later retrieval

   ---------------------------------------------------------------------------
   --  Parse Result Type
   ---------------------------------------------------------------------------

   --  Result status for parsing operations.  Parse_Incomplete is gone (W1-RD):
   --  no producer remained and the parser never needs more input.
   type Parse_Status is
     (Parse_Success,  --  Parsing completed successfully
      Parse_Error);   --  Parsing failed with an error

   --  The error type lives in the parent package (Aclida.CLI.Parsing); the
   --  subtypes keep the names reachable through this package (W1-RD).
   subtype Parse_Error_Kind is Aclida.CLI.Parsing.Parse_Error_Kind;
   subtype Parse_Diagnostic is Aclida.CLI.Parsing.Parse_Diagnostic;

   --  Complete parse result with the AST always present and the diagnostic
   --  only in the error variant (ADR-0030 amendment, Track 2 W1-RD).  The
   --  defaulted discriminant makes the object mutable so the parser can
   --  switch to the error variant while keeping the partly-built Tree.
   type Parse_Result (Status : Parse_Status := Parse_Success) is record
      Tree : AST.Parse_Tree;
      case Status is
         when Parse_Error =>
            Error : Parse_Diagnostic;

         when Parse_Success =>
            null;
      end case;
   end record;

   --  Check if parsing succeeded
   function Is_Success (Result : Parse_Result) return Boolean
   is (Result.Status = Parse_Success);

   --  Check if parsing had an error
   function Is_Error (Result : Parse_Result) return Boolean
   is (Result.Status = Parse_Error);

   --  The diagnostic of a failed parse; callers must not read a field of the
   --  wrong variant.
   function Error_Of (Result : Parse_Result) return Parse_Diagnostic
   with Pre => Is_Error (Result);

   --  The diagnostic naming the collector capacity (llr_8_parse.50).  The
   --  parser uses it for its own unknown-parameter overflow; Root_Command
   --  reuses it when the total collector load (parser-collected unknowns plus
   --  surplus positionals plus out-of-scope occurrences) exceeds the same
   --  MAX_UNKNOWN_PARAMETERS bound, so both report the identical text.
   function Too_Many_Unknown_Message return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Option Texts (ADR-0045, decision O-U5c-5): the long name, the help text
   --  and the delimiters of an option definition are held as the private
   --  carrier of the token text, read back as UTF-8 by Long_Name, Description
   --  and Delimiters (after the record type).
   subtype Option_Text is Tok.Token_Text.Text;

   Empty_Option_Text : constant Option_Text := Tok.Token_Text.Empty_Text;

   function To_Option_Text (Item : Aclida.UTF_8.UTF_8_String) return Option_Text
   is (Tok.Token_Text.To_Text (Item))
   with Post => Tok.Token_Text.Value (To_Option_Text'Result) = Item;

   ---------------------------------------------------------------------------
   --  Parser Combinator Types (Applicative Pattern - ADR-0002)
   ---------------------------------------------------------------------------

   --  Option definition for parser matching.
   --
   --  Max_Values bounds the values captured by ONE occurrence of a variadic
   --  option (the option arity maximum, Positive'Last when unbounded): the
   --  variadic loop stops once Max_Values values (delimited FIELDS when the
   --  option declares delimiters) are taken, and further Argument tokens are
   --  left to later parsing (e.g. positionals).  Flags have Max_Values = 1.
   --
   --  Is_Variadic means "captures the following bare words"
   --  (Aclida.CLI.Arguments.Captures_Following_Words).  It is NOT the same
   --  as Aclida.CLI.Arguments.Is_Variadic (arity maximum > 1, used by help,
   --  IR and environment decoding): a One_Word delimited option and an
   --  optional-value option have Is_Variadic = False here even when their
   --  arity maximum is greater than 1 (ADR-0031, tech spec R6).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   type Option_Def is record
      Short_Name       : Aclida.CLI.Short_Names.Optional_Short_Name;  --  Short name (No_Short if none)
      Requires_Value   : Boolean;         --  Takes a value (required OR optional)
      Is_Variadic      : Boolean;         --  Captures the following bare words
      Max_Values       : Positive;        --  Per-occurrence value maximum @relation(FUNC-PARSE-024)
      --  Command level of the declaration (0 = root) and whether levels
      --  below it see it: a token of level L binds to the visible
      --  definition of the greatest level <= L (own level, or an inherited
      --  one of an ancestor).  All 0 / True: one flat table.
      --  @relation(FUNC-PARSE-027)
      Level            : Natural := 0;
      Inherited        : Boolean := True;
      --  Optional value: only an attached value (same argv element) counts;
      --  a bare occurrence binds the implicit values and does not consume
      --  the next word @relation(FUNC-PARSE-029)
      Optional_Value   : Boolean := False;
      --  A91: identity of the declared argument this definition came from
      --  (a Root_Command declaration index; 0 = none).
      Tag              : Natural := 0;
      --  The long name (empty if none), the help text and the declared
      --  delimiters (empty = none; the variadic loop counts fields, not words,
      --  @relation(FUNC-PARSE-015)): private texts, read back by the functions
      --  Long_Name, Description and Delimiters.
      Long_Text        : Option_Text := Empty_Option_Text;
      Description_Text : Option_Text := Empty_Option_Text;
      Delimiters_Text  : Option_Text := Empty_Option_Text;
   end record;

   --  The long name of a definition, as UTF-8 (lower bound 1)
   function Long_Name (Def : Option_Def) return Aclida.UTF_8.UTF_8_String
   is (Tok.Token_Text.Value (Def.Long_Text))
   with Post => Long_Name'Result'First = 1;

   --  The help text of a definition, as UTF-8 (lower bound 1)
   function Description (Def : Option_Def) return Aclida.UTF_8.UTF_8_String
   is (Tok.Token_Text.Value (Def.Description_Text))
   with Post => Description'Result'First = 1;

   --  The declared delimiters of a definition, as UTF-8 (lower bound 1)
   --  @relation(FUNC-PARSE-015)
   function Delimiters (Def : Option_Def) return Aclida.UTF_8.UTF_8_String
   is (Tok.Token_Text.Value (Def.Delimiters_Text))
   with Post => Delimiters'Result'First = 1;

   --  Def with its command level and inheritance (FUNC-PARSE-027, amended).
   --  @relation(FUNC-PARSE-027)
   function With_Level (Def : Option_Def; Level : Natural; Inherited : Boolean) return Option_Def
   with Post => With_Level'Result.Level = Level and then With_Level'Result.Inherited = Inherited;

   --  True when a token of level Token_Level can bind to Def.
   --  @relation(FUNC-PARSE-027)
   function Is_Visible (Def : Option_Def; Token_Level : Natural) return Boolean
   is (Def.Level = Token_Level or else (Def.Level < Token_Level and then Def.Inherited));

   --  No short option marker
   No_Short_Option : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;

   --  Create an option definition with short and long names
   --  @param Max_Values     Per-occurrence value maximum (Positive'Last = unbounded)
   --  @param Optional_Value True for an optional-value option (attached value only)
   --  @param Delimiters     Declared delimiter set ("" = none)
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long           : Aclida.UTF_8.UTF_8_String;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def
   with
     Post =>
       Def_Option'Result.Short_Name = Short
       and then Def_Option'Result.Requires_Value = Requires_Value
       and then Def_Option'Result.Is_Variadic = Is_Variadic
       and then Def_Option'Result.Max_Values = Max_Values
       and then Def_Option'Result.Optional_Value = Optional_Value
       and then Long_Name (Def_Option'Result) = Long
       and then Aclida.CLI.Parsing.Parser.Description (Def_Option'Result) = Description
       and then Aclida.CLI.Parsing.Parser.Delimiters (Def_Option'Result) = Delimiters;

   --  Create an option definition with long name only
   --  @param Max_Values     Per-occurrence value maximum (Positive'Last = unbounded)
   --  @param Optional_Value True for an optional-value option (attached value only)
   --  @param Delimiters     Declared delimiter set ("" = none)
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Long_Option
     (Long           : Aclida.UTF_8.UTF_8_String;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def
   with
     Post =>
       Def_Long_Option'Result.Short_Name = No_Short_Option
       and then Def_Long_Option'Result.Requires_Value = Requires_Value
       and then Def_Long_Option'Result.Is_Variadic = Is_Variadic
       and then Def_Long_Option'Result.Max_Values = Max_Values
       and then Def_Long_Option'Result.Optional_Value = Optional_Value
       and then Long_Name (Def_Long_Option'Result) = Long
       and then Aclida.CLI.Parsing.Parser.Description (Def_Long_Option'Result) = Description
       and then Aclida.CLI.Parsing.Parser.Delimiters (Def_Long_Option'Result) = Delimiters;

   --  Create an option definition with short name only
   --  @param Max_Values     Per-occurrence value maximum (Positive'Last = unbounded)
   --  @param Optional_Value True for an optional-value option (attached value only)
   --  @param Delimiters     Declared delimiter set ("" = none)
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Short_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def
   with
     Post =>
       Def_Short_Option'Result.Short_Name = Short
       and then Def_Short_Option'Result.Requires_Value = Requires_Value
       and then Def_Short_Option'Result.Is_Variadic = Is_Variadic
       and then Def_Short_Option'Result.Max_Values = Max_Values
       and then Def_Short_Option'Result.Optional_Value = Optional_Value
       and then Aclida.CLI.Parsing.Parser.Description (Def_Short_Option'Result) = Description
       and then Aclida.CLI.Parsing.Parser.Delimiters (Def_Short_Option'Result) = Delimiters;

   --  Create a flag definition (boolean option, no value, Max_Values = 1)
   --  @relation(FUNC-PARSE-024)
   function Def_Flag
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "") return Option_Def
   with Post => not Def_Flag'Result.Requires_Value and then Def_Flag'Result.Max_Values = 1;

   ---------------------------------------------------------------------------
   --  Option Vector Type
   ---------------------------------------------------------------------------

   --  Maximum number of option definitions
   Max_Options : constant := Aclida_Cli_Config.Max_Options;

   --  Equality for option definitions, used by Option_Vectors: compares
   --  Short_Name, Long_Name, Requires_Value, Is_Variadic, Max_Values,
   --  Optional_Value and Delimiters.  Description, Level, Inherited and Tag
   --  are NOT compared, so it differs from the predefined "=".
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Options_Equal (Left, Right : Option_Def) return Boolean;

   --  Bounded vector of option definitions
   package Option_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Option_Def, "=" => Options_Equal);

   subtype Option_Vector is Option_Vectors.Vector;

   function Option_Length (Opts : Option_Vector) return Natural
   is (Natural (Option_Vectors.Length (Opts)));

   ---------------------------------------------------------------------------
   --  Validated Parsing (With Option Definitions)
   ---------------------------------------------------------------------------

   --  Parse with option validation.
   --  Matches tokens against provided option definitions.
   --
   --  A value-taking option with Optional_Value takes only a value token of
   --  the same argv element; otherwise it is a bare occurrence
   --  (AST.Make_Option_No_Value) and the next token is not consumed.  A
   --  required-value option takes the next Argument token, even an empty
   --  one.  The variadic loop of an option with Is_Variadic counts the
   --  delimited fields of each captured word (Option_Def.Delimiters) and
   --  stops once Max_Values is reached.
   --
   --  @param Tokens Token vector from lexer
   --  @param Options Vector of valid option definitions
   --  @return Parse_Result with validated AST
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-030)
   function Parse_With_Options
     (Tokens : Tok.Token_Vector; Options : Option_Vector; Mode : Unknown_Parameter_Mode := Mode_Strict)
      return Parse_Result
   with Pre => Tok.Length (Tokens) >= 1;

private

   ---------------------------------------------------------------------------
   --  Token Vector Entry Point (not public API, Track 2 study Q3)
   ---------------------------------------------------------------------------

   --  Parse a token vector into an AST.  Production parses through
   --  Parse_With_Options; the test project reaches this function through
   --  Aclida.CLI.Parsing.Parser.Test_Seam, which forwards to it.
   --
   --  @param Tokens Token vector from lexer
   --  @return Parse_Result with AST on success, error info on failure
   --
   --  Precondition: Token vector should not be empty (should have End_Of_Input)
   --  Postcondition: On success, parse tree is well-formed
   function Parse (Tokens : Tok.Token_Vector) return Parse_Result
   with
     Pre  => Tok.Length (Tokens) >= 1,
     Post => (if Is_Success (Parse'Result) then Parse'Result.Status = Parse_Success);

   ---------------------------------------------------------------------------
   --  Parser State (internal, W1-RD)
   ---------------------------------------------------------------------------

   --  Current state of the parser during parsing.  There is no State_Error:
   --  a failure is a returned Parse_Result, never a parser state.
   type Parser_State is
     (State_Normal,          --  Normal parsing mode
      State_After_Delimiter, --  After --, all tokens are positional
      State_Done);           --  Parsing complete

   --  Maintains parsing context across token processing.  It is not public
   --  API (W1-RD): production callers use Parse_With_Options; tests reach
   --  Parse and Parse_String through Parser.Test_Seam.
   type Parser_Context is record
      State         : Parser_State;
      Current_Index : Tok.Token_Index;  --  Current token index
   end record;

   --  Initial parser context
   Initial_Context : constant Parser_Context := (State => State_Normal, Current_Index => 1);

   ---------------------------------------------------------------------------
   --  Internal Parsing Procedures
   ---------------------------------------------------------------------------

   --  Process a single token and update parse tree.  Error is the capacity
   --  diagnostic (Kind = Error_Too_Many_Arguments) when the derived node
   --  capacity is exhausted (llr_8_parse.50); it is set only when Success is
   --  False.
   procedure Process_Token
     (Token   : Tok.Token;
      Context : in out Parser_Context;
      Tree    : in out AST.Parse_Tree;
      Tokens  : Tok.Token_Vector;
      Success : out Boolean;
      Error   : out Parse_Diagnostic)
   with Pre => Natural (AST.Length (Tree.Nodes)) <= AST.Max_Nodes;

   --  Check if next token is an option value
   function Next_Is_Value (Tokens : Tok.Token_Vector; Index : Tok.Token_Index) return Boolean
   with Pre => Index >= Tok.First_Index (Tokens);

   --  Get the next token (lookahead)
   function Peek_Next (Tokens : Tok.Token_Vector; Index : Tok.Token_Index) return Tok.Token
   with
     Pre  => Index >= Tok.First_Index (Tokens) and then Index <= Tok.Last_Index (Tokens),
     Post => (if Index >= Tok.Last_Index (Tokens) then Tok.Is_End (Peek_Next'Result));

   --  Advance to next token
   function Advance (Index : Tok.Token_Index) return Tok.Token_Index
   is (Index + 1);

   --  Match token against option definition
   function Matches_Option (Token : Tok.Token; Opt : Option_Def) return Boolean;

end Aclida.CLI.Parsing.Parser;
