-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Tokens - Token Types for Command-Line Lexical Analysis
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Defines token types and token vectors for CLI argument tokenization.
--
--  @description
--  This package provides the fundamental data structures for representing
--  tokenized command-line arguments. The lexer produces a sequence of tokens
--  that the parser can then interpret according to command definitions.
--
--  Token Kinds:
--    - Argument: Positional argument (e.g., "file.txt", "command")
--    - Short_Option: Single-character option (e.g., "-v", "-f")
--    - Long_Option: Multi-character option (e.g., "--verbose", "--file")
--    - Option_Value: Value attached to an option (e.g., "value" in "--opt=value")
--    - Flag: Boolean flag (option without value requirement)
--    - Delimiter: The "--" separator forcing remaining args as positional
--    - Variadic_Sep: The "++" separator terminating variadic argument values
--    - Stdio: Single dash "-" indicating stdin/stdout
--    - End_Of_Input: Sentinel marking end of token sequence
--
--  The text of a token is UTF-8 (ADR-0045, decision O-U5c-5): it is held by
--  the private component type Token_Text.Text and read back by Get_Value.
--
--  The token vector uses SPARK.Containers.Formal.Vectors for SPARK
--  compatibility and formal verification support.
--
--  Example token sequence for "--verbose -o output.txt -- extra":
--    [Long_Option("verbose"), Short_Option("o"), Option_Value("output.txt"),
--     Delimiter("--"), Argument("extra")]
--
--  Example with variadic separator for "files a b c ++ --output result.txt":
--    [Argument("files"), Argument("a"), Argument("b"), Argument("c"),
--     Variadic_Sep("++"), Long_Option("output"), Option_Value("result.txt")]

with SPARK.Containers.Formal.Vectors;
with Aclida.UTF_8;
with String_Types; use String_Types;
with Aclida_Cli_Config;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Parsing.Tokens
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Token Kind Enumeration
   ---------------------------------------------------------------------------

   --  Classification of command-line tokens according to POSIX/GNU conventions.
   --  Each token in the input stream is assigned exactly one kind.
   type Token_Kind is
     (Argument,       --  Positional argument (no leading dash)
      Short_Option,   --  Single-character option: -v, -f, -o
      Long_Option,    --  Long option: --verbose, --file, --output
      Option_Value,   --  Value for an option: "file.txt" in "--output=file.txt"
      Flag,           --  Boolean flag (set if present, typically long form)
      Delimiter,      --  The "--" separator (all following are positional)
      Variadic_Sep,   --  The "++" separator (terminates variadic argument values) @relation(FUNC-PARSE-020)
      Stdio,          --  Single "-" indicating stdin/stdout
      End_Of_Input);  --  Sentinel token marking sequence end

   ---------------------------------------------------------------------------
   --  Token Text (ADR-0045, decision O-U5c-5)
   ---------------------------------------------------------------------------

   --  The text of a token: a private type, stored as UTF-8. It is declared in
   --  a nested package, as Option_Text is: a private component of the visible
   --  Token record cannot be instantiated before its full view, and the token
   --  vector instance must stay in the visible part.
   package Token_Text is

      type Text is private;

      --  The empty text
      Empty_Text : constant Text;

      --  The text, with lower bound 1
      function Value (Item : Text) return Aclida.UTF_8.UTF_8_String
      with Post => Value'Result'First = 1;

      --  The text holding the octets of Item
      function To_Text (Item : Aclida.UTF_8.UTF_8_String) return Text
      with Post => Value (To_Text'Result) = Item;

   private

      type Text is record
         Stored : Aclida.UTF_8_Storage.Stored_String;
      end record;

      Empty_Text : constant Text := (Stored => Aclida.UTF_8_Storage.To_Stored (""));

      function Value (Item : Text) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Stored));

      function To_Text (Item : Aclida.UTF_8.UTF_8_String) return Text
      is ((Stored => Aclida.UTF_8_Storage.To_Stored (Item)));

   end Token_Text;

   ---------------------------------------------------------------------------
   --  Token Record Type
   ---------------------------------------------------------------------------

   --  Represents a single token from the command-line input.
   --  The Kind field classifies the token, and Value holds the UTF-8 text
   --  (read back by Get_Value).
   --
   --  For options, Value contains:
   --    - Short_Option: the option character (e.g., "v" for -v)
   --    - Long_Option: the option name without dashes (e.g., "verbose")
   --    - Option_Value: the value text (e.g., "file.txt")
   --
   --  For special tokens:
   --    - Delimiter: "--"
   --    - Stdio: "-"
   --    - End_Of_Input: empty string
   type Token is record
      Kind  : Token_Kind;
      --  The UTF-8 text of the token (private type: see Token_Text)
      Value : Token_Text.Text := Token_Text.Empty_Text;
      --  Argv element and code-point range of the token (ADR-0030)
      Loc   : Source_Loc := No_Loc;
      --  Command level of the element (0 = root), set by the level-aware
      --  lexer; the parser binds the token to the options of that level
      --  (FUNC-PARSE-027)
      Level : Natural := 0;
   end record;

   --  Get the token value (lower bound 1).
   function Get_Value (T : Token) return Aclida.UTF_8.UTF_8_String
   is (Token_Text.Value (T.Value))
   with Post => Get_Value'Result'First = 1;

   --  Equality comparison for tokens (declared before vector instantiation):
   --  compares Kind and the text only.  Loc and Level are NOT compared, so it
   --  differs from the predefined "=".
   function Tokens_Equal (Left, Right : Token) return Boolean
   is (Left.Kind = Right.Kind and then Get_Value (Left) = Get_Value (Right));

   --  Default token value (End_Of_Input with empty value)
   Null_Token : constant Token := (Kind => End_Of_Input, Value => Token_Text.Empty_Text, others => <>);

   ---------------------------------------------------------------------------
   --  Token Constructors
   ---------------------------------------------------------------------------

   --  The UTF-8 text of one option character: the character itself when it is
   --  ASCII; U+FFFD for an octet above 127, which is not a code point of its own
   --  (the substitution of Aclida.CLI.Text_Seam, applied to one octet).
   function Short_Option_Text (Opt : Character_Type) return Aclida.UTF_8.UTF_8_String
   is (if Character'Pos (Opt) < 128
       then [1 => Opt]
       else [1 => Character'Val (16#EF#), 2 => Character'Val (16#BF#), 3 => Character'Val (16#BD#)])
   with Post => Short_Option_Text'Result'First = 1;

   --  Create an Argument token from a string value
   function Make_Argument (Value : Aclida.UTF_8.UTF_8_String) return Token
   is ((Kind => Argument, Value => Token_Text.To_Text (Value), others => <>))
   with Post => Make_Argument'Result.Kind = Argument and then Get_Value (Make_Argument'Result) = Value;

   --  Create a Short_Option token from an option character. An octet of 128 or
   --  more produces U+FFFD (one per octet); it is replaced by Short_Names in
   --  sub-lot S4.
   function Make_Short_Option (Opt : Character_Type) return Token
   is ((Kind => Short_Option, Value => Token_Text.To_Text (Short_Option_Text (Opt)), others => <>))
   with Post => Make_Short_Option'Result.Kind = Short_Option;

   --  Create a Long_Option token from an option name (without dashes)
   function Make_Long_Option (Name : Aclida.UTF_8.UTF_8_String) return Token
   is ((Kind => Long_Option, Value => Token_Text.To_Text (Name), others => <>))
   with Post => Make_Long_Option'Result.Kind = Long_Option and then Get_Value (Make_Long_Option'Result) = Name;

   --  Create an Option_Value token
   function Make_Option_Value (Value : Aclida.UTF_8.UTF_8_String) return Token
   is ((Kind => Option_Value, Value => Token_Text.To_Text (Value), others => <>))
   with Post => Make_Option_Value'Result.Kind = Option_Value and then Get_Value (Make_Option_Value'Result) = Value;

   --  Create a Flag token from an option name
   function Make_Flag (Name : Aclida.UTF_8.UTF_8_String) return Token
   is ((Kind => Flag, Value => Token_Text.To_Text (Name), others => <>))
   with Post => Make_Flag'Result.Kind = Flag and then Get_Value (Make_Flag'Result) = Name;

   --  Create the Delimiter token ("--")
   function Make_Delimiter return Token
   is ((Kind => Delimiter, Value => Token_Text.To_Text ("--"), others => <>))
   with Post => Make_Delimiter'Result.Kind = Delimiter;

   --  Create the Variadic_Sep token ("++")
   function Make_Variadic_Sep return Token
   is ((Kind => Variadic_Sep, Value => Token_Text.To_Text ("++"), others => <>))
   with Post => Make_Variadic_Sep'Result.Kind = Variadic_Sep;

   --  Create the Stdio token ("-")
   function Make_Stdio return Token
   is ((Kind => Stdio, Value => Token_Text.To_Text ("-"), others => <>))
   with Post => Make_Stdio'Result.Kind = Stdio;

   --  Create the End_Of_Input sentinel token
   function Make_End_Of_Input return Token
   is ((Kind => End_Of_Input, Value => Token_Text.Empty_Text, others => <>))
   with Post => Make_End_Of_Input'Result.Kind = End_Of_Input;

   ---------------------------------------------------------------------------
   --  Token Query Operations
   ---------------------------------------------------------------------------

   --  Check if a token represents an option (short or long)
   function Is_Option (T : Token) return Boolean
   is (T.Kind = Short_Option or else T.Kind = Long_Option);

   --  Check if a token is a positional argument
   function Is_Positional (T : Token) return Boolean
   is (T.Kind = Argument);

   --  Check if a token is the delimiter "--"
   function Is_Delimiter (T : Token) return Boolean
   is (T.Kind = Delimiter);

   --  Check if a token is the variadic separator "++"
   function Is_Variadic_Sep (T : Token) return Boolean
   is (T.Kind = Variadic_Sep);

   --  Check if a token marks end of input
   function Is_End (T : Token) return Boolean
   is (T.Kind = End_Of_Input);

   --  Get the token value length (octets of the UTF-8 text)
   function Value_Length (T : Token) return Natural
   is (Get_Value (T)'Length);

   ---------------------------------------------------------------------------
   --  Token Vector Type
   ---------------------------------------------------------------------------

   --  Maximum number of tokens in a vector (reasonable CLI limit)
   Max_Tokens : constant := Aclida_Cli_Config.Max_Tokens;

   --  Bounded vector of tokens using SPARK formal containers
   package Token_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Token, "=" => Tokens_Equal);

   subtype Token_Vector is Token_Vectors.Vector;
   subtype Token_Index is Token_Vectors.Extended_Index;
   subtype Token_Count is Token_Vectors.Capacity_Range;

   No_Token_Index : Token_Index renames Token_Vectors.No_Index;

   --  Core vector operations (re-exported for convenience)

   function Length (Tokens : Token_Vector) return Token_Count renames Token_Vectors.Length;

   function Is_Empty (Tokens : Token_Vector) return Boolean renames Token_Vectors.Is_Empty;

   function Capacity (Tokens : Token_Vector) return Token_Count renames Token_Vectors.Capacity;

   function Element (Tokens : Token_Vector; Index : Token_Index) return Token renames Token_Vectors.Element;

   function First_Index (Tokens : Token_Vector) return Positive renames Token_Vectors.First_Index;

   function Last_Index (Tokens : Token_Vector) return Token_Index renames Token_Vectors.Last_Index;

   procedure Append (Tokens : in out Token_Vector; Item : Token) renames Token_Vectors.Append;

   procedure Clear (Tokens : in out Token_Vector) renames Token_Vectors.Clear;

   function Empty_Vector (Capacity : Token_Count := 100) return Token_Vector renames Token_Vectors.Empty_Vector;

   --  Create a token vector with default capacity
   function Create (Capacity : Token_Count := Max_Tokens) return Token_Vector renames Token_Vectors.Empty_Vector;

end Aclida.CLI.Parsing.Tokens;
