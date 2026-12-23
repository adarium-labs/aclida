-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.AST - Abstract Syntax Tree for Parsed Commands
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AST node types representing parsed command-line arguments.
--
--  @description
--  This package defines the Abstract Syntax Tree (AST) produced by the parser.
--  The AST provides a structured, semantic representation of command-line
--  arguments after tokenization and parsing.
--
--  AST Node Types:
--    - Parsed_Option: A resolved option (short or long) with optional value
--    - Parsed_Flag: A boolean flag (option present = true)
--    - Parsed_Argument: A positional argument with position index
--    - Parse_Tree: Root container holding all parsed elements
--
--  The texts of the nodes (names, values) are UTF-8 (ADR-0045, decision
--  O-U5c-5): they are held by the private type Parse_Text and read back by
--  the Get_Name and Get_Value functions, which return UTF_8_String.
--
--  The AST enables:
--    - Type-safe access to parsed values
--    - Iteration over options and arguments
--    - Validation against command definitions
--    - Help text generation
--
--  This follows ADR-0007 (Lexer-Parser Architecture) where the parser
--  consumes tokens and produces this structured AST.
--
--  Example:
--    Input: "--verbose -o output.txt file1.txt file2.txt"
--    AST: Parse_Tree with:
--      - Parsed_Flag("verbose", True)
--      - Parsed_Option("o", "output.txt")
--      - Parsed_Argument(1, "file1.txt")
--      - Parsed_Argument(2, "file2.txt")

with Ada.Containers;
with Aclida.UTF_8;
with Aclida.CLI.Parsing.Tokens;
with Aclida_Cli_Config;
with SPARK.Containers.Formal.Vectors;

package Aclida.CLI.Parsing.AST
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Parse Texts (ADR-0045, decision O-U5c-5)
   ---------------------------------------------------------------------------

   --  The text of a node: the private carrier of the token text, stored as
   --  UTF-8. A node component of this type is read back only through
   --  Text_Value (or the Get_* functions below).
   subtype Parse_Text is Aclida.CLI.Parsing.Tokens.Token_Text.Text;

   --  The empty text (a value that is absent or empty, as an empty string)
   Empty_Parse_Text : constant Parse_Text := Aclida.CLI.Parsing.Tokens.Token_Text.Empty_Text;

   --  The UTF-8 text of a node text, with lower bound 1
   function Text_Value (Item : Parse_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Parsing.Tokens.Token_Text.Value (Item))
   with Post => Text_Value'Result'First = 1;

   --  The node text holding the octets of Item
   function To_Parse_Text (Item : Aclida.UTF_8.UTF_8_String) return Parse_Text
   is (Aclida.CLI.Parsing.Tokens.Token_Text.To_Text (Item))
   with Post => Text_Value (To_Parse_Text'Result) = Item;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Types (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  A single unknown parameter captured in Collector mode.
   --  @relation(FUNC-PARSE-007)
   type Unknown_Parameter is record
      Name          : Parse_Text;    --  Option name (without leading dashes)
      Value         : Parse_Text;    --  Associated value (empty if flag)
      Is_Long       : Boolean;       --  True if --long-form, False if -x short
      Position      : Natural;       --  Token index where it appeared
      --  Argv location of the option word (or of the positional token)
      Loc           : Source_Loc := No_Loc;
      --  True for a surplus positional token collected in Collector mode
      --  (FUNC-PARSE-023, amended): Name holds the token, Value is empty
      Is_Positional : Boolean := False;
   end record;

   --  Name and value of an unknown parameter (UTF-8, lower bound 1)
   function Get_Name (Param : Unknown_Parameter) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Param.Name))
   with Post => Get_Name'Result'First = 1;

   function Get_Value (Param : Unknown_Parameter) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Param.Value))
   with Post => Get_Value'Result'First = 1;

   --  Create an unknown parameter (replaces the aggregate and the field writes)
   --  @relation(FUNC-PARSE-007)
   function Make_Unknown
     (Name          : Aclida.UTF_8.UTF_8_String;
      Value         : Aclida.UTF_8.UTF_8_String;
      Is_Long       : Boolean;
      Position      : Natural;
      Loc           : Source_Loc := No_Loc;
      Is_Positional : Boolean := False) return Unknown_Parameter
   with
     Post =>
       Get_Name (Make_Unknown'Result) = Name
       and then Get_Value (Make_Unknown'Result) = Value
       and then Make_Unknown'Result.Is_Long = Is_Long
       and then Make_Unknown'Result.Position = Position
       and then Make_Unknown'Result.Loc = Loc
       and then Make_Unknown'Result.Is_Positional = Is_Positional;

   --  Maximum number of unknown parameters in Collector mode
   --  @relation(FUNC-PARSE-007)
   MAX_UNKNOWN_PARAMETERS : constant := 64;

   --  Equality for unknown parameter records, used by
   --  Unknown_Parameter_Vectors: compares Name, Value, Is_Long and Position.
   --  Loc and Is_Positional are NOT compared, so it differs from the
   --  predefined "=".
   --  @relation(FUNC-PARSE-007)
   function Unknown_Params_Equal (Left, Right : Unknown_Parameter) return Boolean
   is (Get_Name (Left) = Get_Name (Right)
       and then Get_Value (Left) = Get_Value (Right)
       and then Left.Is_Long = Right.Is_Long
       and then Left.Position = Right.Position);

   --  Bounded vector of unknown parameters
   --  @relation(FUNC-PARSE-007)
   package Unknown_Parameter_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Unknown_Parameter,
        "="          => Unknown_Params_Equal);

   --  Subtype for unknown parameter vector
   --  @relation(FUNC-PARSE-007)
   subtype Unknown_Parameter_Vector is Unknown_Parameter_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  AST Node Kind Enumeration
   ---------------------------------------------------------------------------

   --  Classification of AST nodes.
   type AST_Node_Kind is
     (Node_Option,        --  Option with value (short or long)
      Node_Flag,          --  Boolean flag (present/absent)
      Node_Argument,      --  Positional argument
      Node_Stdio,         --  Stdin/stdout marker (-)
      Node_Delimiter,     --  Delimiter marker (--)
      Node_Variadic_Sep); --  Variadic separator marker (++)

   ---------------------------------------------------------------------------
   --  Parsed Option Type
   ---------------------------------------------------------------------------

   --  Represents a parsed option with an associated value.
   --  For short options, Name is single character; for long options, full name.
   --
   --  Occurrence boundaries (FUNC-PARSE-024, FUNC-PARSE-025): one occurrence
   --  of an option is a Node_Option with Is_Continuation = False followed by
   --  its continuation nodes (Is_Continuation = True), one per further value
   --  captured by the bounded variadic loop.  The binding phase derives repeat
   --  detection, Last_Wins replacement and per-occurrence value counts from
   --  these boundaries.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025)
   type Parsed_Option is record
      Name            : Parse_Text;   --  Option name (without dashes)
      Value           : Parse_Text;   --  Option value
      Is_Long         : Boolean;      --  True if long option (--name)
      --  True if a value token was present, even an empty one
      --  (FUNC-PARSE-030); False only for the bare occurrence of an
      --  optional-value option (FUNC-PARSE-029)
      Has_Value       : Boolean;
      --  False for the first value of an occurrence, True for values 2..n of
      --  the same occurrence @relation(FUNC-PARSE-024)
      Is_Continuation : Boolean;
      --  Token index of the option token (0 when not recorded); used for
      --  Collector-mode out-of-scope reporting @relation(FUNC-PARSE-027)
      Position        : Natural;
      --  Argv locations of the option word and of this value (ADR-0030)
      Name_Loc        : Source_Loc := No_Loc;
      Value_Loc       : Source_Loc := No_Loc;
      --  A91: identity of the declared argument this value belongs to
      --  (a Root_Command declaration tag; 0 = unspecified).
      Tag             : Natural := 0;
   end record;

   --  Get option name (UTF-8, lower bound 1)
   function Get_Name (Opt : Parsed_Option) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Opt.Name))
   with Post => Get_Name'Result'First = 1;

   --  Get option value (empty string if no value)
   function Get_Value (Opt : Parsed_Option) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Opt.Value))
   with Post => Get_Value'Result'First = 1;

   --  Create a parsed option from name and value.
   --
   --  @param Name            Option name (without dashes)
   --  @param Value           Option value (may be empty: an explicit empty
   --                         value is still a value, FUNC-PARSE-030)
   --  @param Is_Long         True for a long option (--name)
   --  @param Is_Continuation True for values 2..n of one occurrence
   --  @param Position        Token index of the option token (0 = not recorded)
   --  @param Name_Loc        Argv location of the option word
   --  @param Value_Loc       Argv location of the value
   --  @return The parsed option record; Has_Value is always True (a value
   --          token is present, whatever its length)
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-027) @relation(FUNC-DIAG-001) @relation(FUNC-PARSE-030)
   function Make_Option
     (Name            : Aclida.UTF_8.UTF_8_String;
      Value           : Aclida.UTF_8.UTF_8_String;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Source_Loc := No_Loc;
      Value_Loc       : Source_Loc := No_Loc;
      Tag             : Natural := 0) return Parsed_Option
   with
     Post =>
       Make_Option'Result.Has_Value
       and then Make_Option'Result.Is_Continuation = Is_Continuation
       and then Make_Option'Result.Position = Position
       and then Make_Option'Result.Tag = Tag
       and then Get_Name (Make_Option'Result) = Name
       and then Get_Value (Make_Option'Result) = Value;

   --  Create a parsed option without value: the BARE occurrence of an
   --  optional-value option (--color with no attached value), which binds
   --  the declared implicit values (FUNC-PARSE-029).  Value_Loc is No_Loc.
   --
   --  @param Name     Option name (without dashes)
   --  @param Is_Long  True for a long option (--name)
   --  @param Position Token index of the option token (0 = not recorded)
   --  @param Name_Loc Argv location of the option word
   --  @return The parsed option record (Has_Value = False)
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-029)
   function Make_Option_No_Value
     (Name     : Aclida.UTF_8.UTF_8_String;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Source_Loc := No_Loc;
      Tag      : Natural := 0) return Parsed_Option
   with
     Post =>
       not Make_Option_No_Value'Result.Has_Value
       and then not Make_Option_No_Value'Result.Is_Continuation
       and then Make_Option_No_Value'Result.Position = Position
       and then Make_Option_No_Value'Result.Value_Loc = No_Loc
       and then Make_Option_No_Value'Result.Tag = Tag
       and then Get_Name (Make_Option_No_Value'Result) = Name;

   ---------------------------------------------------------------------------
   --  Parsed Flag Type
   ---------------------------------------------------------------------------

   --  Represents a boolean flag (option that is present or absent).
   --  A Node_Flag is always exactly one occurrence (FUNC-PARSE-025); a negated
   --  long flag (--no-name) has Present = False.
   type Parsed_Flag is record
      Name     : Parse_Text;  --  Flag name (without dashes)
      Is_Long  : Boolean;     --  True if long flag (--name)
      Present  : Boolean;     --  True if flag was present
      --  Token index of the flag token (0 when not recorded); used for
      --  Collector-mode out-of-scope reporting @relation(FUNC-PARSE-027)
      Position : Natural;
      --  Argv location of the flag word (ADR-0030)
      Loc      : Source_Loc := No_Loc;
   end record;

   --  Get flag name (UTF-8, lower bound 1)
   function Get_Name (Flag : Parsed_Flag) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Flag.Name))
   with Post => Get_Name'Result'First = 1;

   --  Create a parsed flag.
   --
   --  @param Name     Flag name (without dashes)
   --  @param Is_Long  True for a long flag (--name)
   --  @param Present  False for a negated long flag (--no-name)
   --  @param Position Token index of the flag token (0 = not recorded)
   --  @param Loc      Argv location of the flag word
   --  @return The parsed flag record
   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-027) @relation(FUNC-DIAG-001)
   function Make_Flag
     (Name     : Aclida.UTF_8.UTF_8_String;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Source_Loc := No_Loc) return Parsed_Flag
   with
     Post =>
       Make_Flag'Result.Present = Present
       and then Make_Flag'Result.Position = Position
       and then Get_Name (Make_Flag'Result) = Name;

   ---------------------------------------------------------------------------
   --  Parsed Argument Type
   ---------------------------------------------------------------------------

   --  Represents a positional argument with its position index.
   type Parsed_Argument is record
      Position : Positive;    --  1-based position index
      Value    : Parse_Text;  --  Argument value
      Loc      : Source_Loc := No_Loc;  --  Argv location (ADR-0030)
   end record;

   --  Get argument value (UTF-8, lower bound 1)
   function Get_Value (Arg : Parsed_Argument) return Aclida.UTF_8.UTF_8_String
   is (Text_Value (Arg.Value))
   with Post => Get_Value'Result'First = 1;

   --  Create a parsed argument
   function Make_Argument
     (Position : Positive; Value : Aclida.UTF_8.UTF_8_String; Loc : Source_Loc := No_Loc) return Parsed_Argument
   with Post => Make_Argument'Result.Position = Position and then Get_Value (Make_Argument'Result) = Value;

   ---------------------------------------------------------------------------
   --  AST Node (Variant Record)
   ---------------------------------------------------------------------------

   --  Generic AST node that can hold any parsed element.
   --  This enables a unified collection of all parse results.
   type AST_Node (Kind : AST_Node_Kind := Node_Argument) is record
      case Kind is
         when Node_Option =>
            Option_Data : Parsed_Option;

         when Node_Flag =>
            Flag_Data : Parsed_Flag;

         when Node_Argument =>
            Arg_Data : Parsed_Argument;

         when Node_Stdio =>
            null;  --  No additional data needed

         when Node_Delimiter =>
            null;  --  No additional data needed

         when Node_Variadic_Sep =>
            null;  --  No additional data needed
      end case;
   end record;

   --  Equality for AST nodes: compares every field of the active variant,
   --  including Parsed_Option.Is_Continuation / Position and
   --  Parsed_Flag.Position.
   --  @relation(FUNC-PARSE-024)
   function Nodes_Equal (Left, Right : AST_Node) return Boolean
   is (Left.Kind = Right.Kind
       and then (case Left.Kind is
                   when Node_Option   =>
                     Get_Name (Left.Option_Data) = Get_Name (Right.Option_Data)
                     and then Get_Value (Left.Option_Data) = Get_Value (Right.Option_Data)
                     and then Left.Option_Data.Is_Long = Right.Option_Data.Is_Long
                     and then Left.Option_Data.Has_Value = Right.Option_Data.Has_Value
                     and then Left.Option_Data.Is_Continuation = Right.Option_Data.Is_Continuation
                     and then Left.Option_Data.Position = Right.Option_Data.Position,
                   when Node_Flag     =>
                     Get_Name (Left.Flag_Data) = Get_Name (Right.Flag_Data)
                     and then Left.Flag_Data.Is_Long = Right.Flag_Data.Is_Long
                     and then Left.Flag_Data.Present = Right.Flag_Data.Present
                     and then Left.Flag_Data.Position = Right.Flag_Data.Position,
                   when Node_Argument =>
                     Left.Arg_Data.Position = Right.Arg_Data.Position
                     and then Get_Value (Left.Arg_Data) = Get_Value (Right.Arg_Data),
                   when others        => True));

   --  Create an option node
   function Make_Option_Node (Opt : Parsed_Option) return AST_Node
   is ((Kind => Node_Option, Option_Data => Opt));

   --  Create a flag node
   function Make_Flag_Node (Flag : Parsed_Flag) return AST_Node
   is ((Kind => Node_Flag, Flag_Data => Flag));

   --  Create an argument node
   function Make_Argument_Node (Arg : Parsed_Argument) return AST_Node
   is ((Kind => Node_Argument, Arg_Data => Arg));

   --  Create stdio marker node
   function Make_Stdio_Node return AST_Node
   is ((Kind => Node_Stdio));

   --  Create delimiter marker node
   function Make_Delimiter_Node return AST_Node
   is ((Kind => Node_Delimiter));

   --  Create variadic separator marker node
   function Make_Variadic_Sep_Node return AST_Node
   is ((Kind => Node_Variadic_Sep));

   ---------------------------------------------------------------------------
   --  AST Node Vector
   ---------------------------------------------------------------------------

   --  Maximum number of nodes in parse tree.  The parser appends exactly one
   --  node per non-sentinel token (an option, a flag, a positional, or one of
   --  the --, ++ and - markers); the End_Of_Input sentinel adds none, so a
   --  lexer-accepted stream of at most Tok.Max_Tokens tokens needs at most
   --  Max_Tokens - 1 nodes.  Deriving the capacity from the same crate
   --  configuration keeps the tree big enough for every accepted command
   --  line (the former hard-coded 500 was below the Max_Tokens default of
   --  1000).  The fixed overhead of 4 leaves the constant at least
   --  Max_Tokens and room for future node kinds; the parser checks the bound
   --  before every Add_* and reports Error_Too_Many_Arguments
   --  (llr_8_parse.50).
   Max_Nodes : constant := Aclida_Cli_Config.Max_Tokens + 4;

   --  Bounded vector of AST nodes
   package AST_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => AST_Node, "=" => Nodes_Equal);

   subtype AST_Vector is AST_Vectors.Vector;
   subtype AST_Index is AST_Vectors.Extended_Index;
   subtype AST_Count is AST_Vectors.Capacity_Range;

   No_Node_Index : AST_Index renames AST_Vectors.No_Index;

   --  Vector operations
   function Length (Nodes : AST_Vector) return AST_Count renames AST_Vectors.Length;

   function Is_Empty (Nodes : AST_Vector) return Boolean renames AST_Vectors.Is_Empty;

   function Element (Nodes : AST_Vector; Index : AST_Index) return AST_Node renames AST_Vectors.Element;

   function First_Index (Nodes : AST_Vector) return Positive renames AST_Vectors.First_Index;

   function Last_Index (Nodes : AST_Vector) return AST_Index renames AST_Vectors.Last_Index;

   procedure Append (Nodes : in out AST_Vector; Item : AST_Node) renames AST_Vectors.Append;

   procedure Clear (Nodes : in out AST_Vector) renames AST_Vectors.Clear;

   function Create (Capacity : AST_Count := Max_Nodes) return AST_Vector renames AST_Vectors.Empty_Vector;

   ---------------------------------------------------------------------------
   --  Parse Tree (Root Container)
   ---------------------------------------------------------------------------

   --  Number of nodes of one kind: never more than the node capacity.
   subtype Node_Total is Natural range 0 .. Max_Nodes;

   --  The complete parse result containing all parsed elements.  Every
   --  option, flag and positional counted is a node of the tree, so the three
   --  counts together never exceed the node count (the predicate), and an
   --  Add_* below the node capacity cannot overflow a count.
   type Parse_Tree is record
      Nodes            : AST_Vector (Max_Nodes);  --  All AST nodes
      Argument_Count   : Node_Total := 0;         --  Number of positional args
      Option_Count     : Node_Total := 0;         --  Number of options
      Flag_Count       : Node_Total := 0;         --  Number of flags
      Has_Delimiter    : Boolean;                  --  True if -- was present
      --  Argument_Count when the FIRST -- was seen; meaningful only when
      --  Has_Delimiter (0 otherwise). @relation(FUNC-PARSE-006)
      Delimiter_Index  : Natural;
      Has_Variadic_Sep : Boolean;                  --  True if ++ was present
      Has_Stdio        : Boolean;                  --  True if - was present
      --  Unknown parameters collected in Collector mode @relation(FUNC-PARSE-007)
      Unknown_Params   : Unknown_Parameter_Vector (MAX_UNKNOWN_PARAMETERS);
   end record
   with
     Dynamic_Predicate =>
       Parse_Tree.Argument_Count + Parse_Tree.Option_Count + Parse_Tree.Flag_Count
       <= Natural (Length (Parse_Tree.Nodes));

   --  Create an empty parse tree
   function Empty_Tree return Parse_Tree
   with
     Post =>
       Empty_Tree'Result.Argument_Count = 0
       and then Empty_Tree'Result.Option_Count = 0
       and then Empty_Tree'Result.Flag_Count = 0
       and then not Empty_Tree'Result.Has_Delimiter
       and then Empty_Tree'Result.Delimiter_Index = 0;

   --  Add an option to the parse tree
   procedure Add_Option (Tree : in out Parse_Tree; Opt : Parsed_Option)
   with Pre => Natural (Length (Tree.Nodes)) < Max_Nodes, Post => Tree.Option_Count = Tree.Option_Count'Old + 1;

   --  Add a flag to the parse tree
   procedure Add_Flag (Tree : in out Parse_Tree; Flag : Parsed_Flag)
   with Pre => Natural (Length (Tree.Nodes)) < Max_Nodes, Post => Tree.Flag_Count = Tree.Flag_Count'Old + 1;

   --  Add a positional argument to the parse tree
   procedure Add_Argument (Tree : in out Parse_Tree; Value : Aclida.UTF_8.UTF_8_String; Loc : Source_Loc := No_Loc)
   with Pre => Natural (Length (Tree.Nodes)) < Max_Nodes, Post => Tree.Argument_Count = Tree.Argument_Count'Old + 1;

   --  Mark stdio presence
   procedure Mark_Stdio (Tree : in out Parse_Tree)
   with Pre => Natural (Length (Tree.Nodes)) < Max_Nodes, Post => Tree.Has_Stdio;

   --  Mark delimiter presence. Only the first call records a position: a later
   --  call (not produced by the lexer, but kept total) changes nothing.
   --  @relation(FUNC-PARSE-006)
   procedure Mark_Delimiter (Tree : in out Parse_Tree)
   with
     Pre  => Natural (Length (Tree.Nodes)) < Max_Nodes,
     Post =>
       Tree.Has_Delimiter
       and then Tree.Argument_Count = Tree.Argument_Count'Old
       and then (if Tree.Has_Delimiter'Old
                 then Tree.Delimiter_Index = Tree.Delimiter_Index'Old
                 else Tree.Delimiter_Index = Tree.Argument_Count);

   --  Argv location of the positional argument of 1-based position Index
   --  (No_Loc when absent).  @relation(FUNC-DIAG-001)
   function Get_Argument_Loc (Tree : Parse_Tree; Index : Positive) return Source_Loc;

   --  Number of leading positional tokens that may be command words
   --  (sub-command names). Tokens at indices > Command_Word_Limit came after
   --  "--" and are operands only.
   --  @relation(FUNC-PARSE-006)
   --  @relation(FUNC-PARSE-023)
   function Command_Word_Limit (Tree : Parse_Tree) return Natural
   is (if Tree.Has_Delimiter then Natural'Min (Tree.Delimiter_Index, Tree.Argument_Count) else Tree.Argument_Count)
   with Post => Command_Word_Limit'Result <= Tree.Argument_Count;

   --  Mark variadic separator presence
   procedure Mark_Variadic_Sep (Tree : in out Parse_Tree)
   with Pre => Natural (Length (Tree.Nodes)) < Max_Nodes, Post => Tree.Has_Variadic_Sep;

   --  Add an unknown parameter to the parse tree (Collector mode).
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Tree The parse tree to add to
   --  @param Param The unknown parameter to add
   procedure Add_Unknown (Tree : in out Parse_Tree; Param : Unknown_Parameter)
   with Pre => Natural (Unknown_Parameter_Vectors.Length (Tree.Unknown_Params)) < MAX_UNKNOWN_PARAMETERS;

   --  Get the number of unknown parameters collected.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Tree The parse tree
   --  @return Number of unknown parameters
   function Unknown_Count (Tree : Parse_Tree) return Natural
   is (Natural (Unknown_Parameter_Vectors.Length (Tree.Unknown_Params)));

   --  Get an unknown parameter by index (1-based).
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Tree The parse tree
   --  @param Index The 1-based index
   --  @return The unknown parameter record
   function Get_Unknown (Tree : Parse_Tree; Index : Positive) return Unknown_Parameter
   with Pre => Index <= Unknown_Count (Tree);

   ---------------------------------------------------------------------------
   --  Parse Tree Query Operations
   ---------------------------------------------------------------------------

   --  Check if an option with given name exists
   function Has_Option (Tree : Parse_Tree; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Check if a flag with given name is present
   function Has_Flag (Tree : Parse_Tree; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Get positional argument by index (1-based)
   function Get_Argument (Tree : Parse_Tree; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Tree.Argument_Count, Post => Get_Argument'Result'First = 1;

end Aclida.CLI.Parsing.AST;
