-------------------------------------------------------------------------------
--  Aclida_CLI_Parsing_Parser_Tests - Unit Tests for Parser (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-021) @relation(FUNC-PARSE-022)
--    @relation(FUNC-PARSE-030)

with Aclida.UTF_8.Substitution;
with AUnit.Assertions;
with Ada.Strings.Fixed;
with AUnit.Test_Caller;

with Aclida.Containers.String_Vectors;

with Aclida.CLI.Parsing;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Parser.Test_Seam;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Parse_Messages;
with Aclida.CLI.Parsing.Tokens;
with Aclida_Occurrence_Test_Support;
with String_Types; use String_Types;

with Aclida_Parse_Support;

package body Aclida_CLI_Parsing_Parser_Tests is

   --  The UTF-8 text of a value: ill-formed octets become U+FFFD (the seam of ADR-0045 U2).
   function Utf8 (Text : String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (Text));

   use AUnit.Assertions;

   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package AST renames Aclida.CLI.Parsing.AST;
   package Occ_Support renames Aclida_Occurrence_Test_Support;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Par_Seam renames Aclida.CLI.Parsing.Parser.Test_Seam;
   package Tok renames Aclida.CLI.Parsing.Tokens;
   package SV renames Aclida.Containers.String_Vectors;
   package Parsing renames Aclida.CLI.Parsing;
   package Sup renames Aclida_Parse_Support;

   use type AST.AST_Node_Kind;
   use type Par.Parse_Error_Kind;

   --  The two facts an error test reads, through the one error channel.
   function Error_Kind (Result : Par.Parse_Result) return Par.Parse_Error_Kind
   is (Par.Error_Of (Result).Kind);

   function Error_Message (Result : Par.Parse_Result) return String_Type
   is (To_String_Type (Parsing.Get_Message (Par.Error_Of (Result))));

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Tokenize and parse a string, assert success
   function Parse_OK (Input : String) return Par.Parse_Result is
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Input);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");
      declare
         Parse_Result : constant Par.Parse_Result := Par_Seam.Parse (Lex_Result.Tokens);
      begin
         Assert (Par.Is_Success (Parse_Result), String'("Parser should succeed for: ") & Input);
         return Parse_Result;
      end;
   end Parse_OK;

   ---------------------------------------------------------------------------
   --  Node and unknown-parameter equality (formal-vector element equality)
   ---------------------------------------------------------------------------

   function Opt_Node
     (Name : String := "o"; Value : String := "v"; Long : Boolean := True; Cont : Boolean := False; Pos : Natural := 1)
      return AST.AST_Node
   is (AST.Make_Option_Node
         (Sup.Make_Opt
            (To_String_Type (Name),
             To_String_Type (Value),
             Is_Long         => Long,
             Is_Continuation => Cont,
             Position        => Pos)));

   function Flag_Node
     (Name : String := "f"; Long : Boolean := True; Present : Boolean := True; Pos : Natural := 1) return AST.AST_Node
   is (AST.Make_Flag_Node
         (Sup.Make_Flag_T (To_String_Type (Name), Is_Long => Long, Present => Present, Position => Pos)));

   function Arg_Node (Pos : Positive := 1; Value : String := "a") return AST.AST_Node
   is (AST.Make_Argument_Node (Sup.Make_Arg (Pos, To_String_Type (Value))));

   --  Every comparison of the option variant, each condition both ways.
   procedure Test_Nodes_Equal_Option (T : in out Parser_Test) is
      --@covers none: element equality of the formal vector, no requirement of its own
      pragma Unreferenced (T);
      Base : constant AST.AST_Node := Opt_Node;
   begin
      Assert (AST.Nodes_Equal (Base, Opt_Node), "identical options are equal");
      Assert (not AST.Nodes_Equal (Base, Opt_Node (Name => "x")), "Name differs");
      Assert (not AST.Nodes_Equal (Base, Opt_Node (Value => "x")), "Value differs");
      Assert (not AST.Nodes_Equal (Base, Opt_Node (Long => False)), "Is_Long differs");
      --  Same name and (empty) value: only Has_Value tells the nodes apart.
      Assert
        (not AST.Nodes_Equal
               (Opt_Node (Value => ""),
                AST.Make_Option_Node (Sup.Make_Opt_No_Value (To_String_Type ("o"), Position => 1))),
         "Has_Value differs");
      Assert (not AST.Nodes_Equal (Base, Opt_Node (Cont => True)), "Is_Continuation differs");
      Assert (not AST.Nodes_Equal (Base, Opt_Node (Pos => 2)), "Position differs");
   end Test_Nodes_Equal_Option;

   procedure Test_Nodes_Equal_Flag_Argument_Markers (T : in out Parser_Test) is
      --@covers none: element equality of the formal vector, no requirement of its own
      pragma Unreferenced (T);
      Base_Flag : constant AST.AST_Node := Flag_Node;
      Base_Arg  : constant AST.AST_Node := Arg_Node;
   begin
      Assert (AST.Nodes_Equal (Base_Flag, Flag_Node), "identical flags are equal");
      Assert (not AST.Nodes_Equal (Base_Flag, Flag_Node (Name => "x")), "flag Name differs");
      Assert (not AST.Nodes_Equal (Base_Flag, Flag_Node (Long => False)), "flag Is_Long differs");
      Assert (not AST.Nodes_Equal (Base_Flag, Flag_Node (Present => False)), "flag Present differs");
      Assert (not AST.Nodes_Equal (Base_Flag, Flag_Node (Pos => 2)), "flag Position differs");

      Assert (AST.Nodes_Equal (Base_Arg, Arg_Node), "identical arguments are equal");
      Assert (not AST.Nodes_Equal (Base_Arg, Arg_Node (Pos => 2)), "argument Position differs");
      Assert (not AST.Nodes_Equal (Base_Arg, Arg_Node (Value => "x")), "argument Value differs");

      Assert (AST.Nodes_Equal (AST.Make_Stdio_Node, AST.Make_Stdio_Node), "stdio markers are equal");
      Assert (AST.Nodes_Equal (AST.Make_Delimiter_Node, AST.Make_Delimiter_Node), "delimiter markers are equal");
      Assert
        (AST.Nodes_Equal (AST.Make_Variadic_Sep_Node, AST.Make_Variadic_Sep_Node), "variadic separators are equal");
      Assert (not AST.Nodes_Equal (Base_Flag, Base_Arg), "different kinds differ");
      Assert (not AST.Nodes_Equal (AST.Make_Stdio_Node, AST.Make_Delimiter_Node), "different markers differ");
   end Test_Nodes_Equal_Flag_Argument_Markers;

   procedure Test_Unknown_Params_Equal (T : in out Parser_Test) is
      --@covers none: element equality of the formal vector, no requirement of its own
      pragma Unreferenced (T);

      function Param
        (Name : String := "n"; Value : String := "v"; Long : Boolean := True; Pos : Natural := 1)
         return AST.Unknown_Parameter
      is (Sup.Make_Unknown_T
            (Name => To_String_Type (Name), Value => To_String_Type (Value), Is_Long => Long, Position => Pos));

      Base : constant AST.Unknown_Parameter := Param;
   begin
      Assert (AST.Unknown_Params_Equal (Base, Param), "identical parameters are equal");
      Assert (not AST.Unknown_Params_Equal (Base, Param (Name => "x")), "Name differs");
      Assert (not AST.Unknown_Params_Equal (Base, Param (Value => "x")), "Value differs");
      Assert (not AST.Unknown_Params_Equal (Base, Param (Long => False)), "Is_Long differs");
      Assert (not AST.Unknown_Params_Equal (Base, Param (Pos => 2)), "Position differs");
   end Test_Unknown_Params_Equal;

   ---------------------------------------------------------------------------
   --  Test Cases - Basic Parsing
   ---------------------------------------------------------------------------

   procedure Test_Single_Positional (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("file.txt");
   begin
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional argument");
      Assert (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("file.txt"), "Argument should be 'file.txt'");
   end Test_Single_Positional;

   procedure Test_Multiple_Positionals (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("input.txt output.txt");
   begin
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional arguments");
      Assert
        (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("input.txt"), "First argument should be 'input.txt'");
      Assert
        (Sup.Argument_Text (Result.Tree, 2) = To_String_Type ("output.txt"), "Second argument should be 'output.txt'");
   end Test_Multiple_Positionals;

   procedure Test_Empty_Input (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("");
   begin
      Assert (Result.Tree.Argument_Count = 0, "Should have 0 arguments");
      Assert (Result.Tree.Option_Count = 0, "Should have 0 options");
      Assert (Result.Tree.Flag_Count = 0, "Should have 0 flags");
   end Test_Empty_Input;

   ---------------------------------------------------------------------------
   --  Test Cases - Short Options
   ---------------------------------------------------------------------------

   procedure Test_Short_Flag (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-v");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have flag 'v'");
   end Test_Short_Flag;

   procedure Test_Short_Option_With_Value (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-o=output.txt");
   begin
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
      Assert (Sup.Option_Present (Result.Tree, To_String_Type ("o")), "Should have option 'o'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("o")) = To_String_Type ("output.txt"),
         "Option value should be 'output.txt'");
   end Test_Short_Option_With_Value;

   procedure Test_Multiple_Short_Flags (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-v -f -x");
   begin
      Assert (Result.Tree.Flag_Count = 3, "Should have 3 flags");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have flag 'v'");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("f")), "Should have flag 'f'");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("x")), "Should have flag 'x'");
   end Test_Multiple_Short_Flags;

   procedure Test_Combined_Short_Flags (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-vfx");
   begin
      Assert (Result.Tree.Flag_Count = 3, "Should have 3 flags (combined)");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have flag 'v'");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("f")), "Should have flag 'f'");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("x")), "Should have flag 'x'");
   end Test_Combined_Short_Flags;

   procedure Test_Builtin_Help_Version_Bundle (T : in out Parser_Test) is
      --@covers none: built-in -h/-V flag bundling; llr_1_cmd.12 is review-verified
      pragma Unreferenced (T);
      Forward  : constant Par.Parse_Result := Parse_OK ("-hV");
      Reversed : constant Par.Parse_Result := Parse_OK ("-Vh");
   begin
      --  "-hV": parser surfaces both 'h' and 'V' as Parsed_Flag nodes so
      --  Root_Command.Run can dispatch built-in help/version even when they
      --  are bundled with each other or with user flags.
      Assert (Forward.Tree.Flag_Count = 2, "-hV must produce 2 flag nodes");
      Assert (Sup.Flag_Present (Forward.Tree, To_String_Type ("h")), "-hV must expose flag 'h'");
      Assert (Sup.Flag_Present (Forward.Tree, To_String_Type ("V")), "-hV must expose flag 'V'");

      --  Order does not matter: "-Vh" must surface the same two flags.
      Assert (Reversed.Tree.Flag_Count = 2, "-Vh must produce 2 flag nodes");
      Assert (Sup.Flag_Present (Reversed.Tree, To_String_Type ("h")), "-Vh must expose flag 'h'");
      Assert (Sup.Flag_Present (Reversed.Tree, To_String_Type ("V")), "-Vh must expose flag 'V'");
   end Test_Builtin_Help_Version_Bundle;

   ---------------------------------------------------------------------------
   --  Test Cases - Long Options
   ---------------------------------------------------------------------------

   procedure Test_Long_Flag (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--verbose");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("verbose")), "Should have flag 'verbose'");
   end Test_Long_Flag;

   procedure Test_Long_Option_With_Equals (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--output=file.txt");
   begin
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
      Assert (Sup.Option_Present (Result.Tree, To_String_Type ("output")), "Should have option 'output'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("file.txt"),
         "Option value should be 'file.txt'");
   end Test_Long_Option_With_Equals;

   procedure Test_Multiple_Long_Options (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--input=in.txt --output=out.txt");
   begin
      Assert (Result.Tree.Option_Count = 2, "Should have 2 options");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("input")) = To_String_Type ("in.txt"),
         "Input value should be 'in.txt'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("out.txt"),
         "Output value should be 'out.txt'");
   end Test_Multiple_Long_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Mixed Parsing
   ---------------------------------------------------------------------------

   procedure Test_Mixed_Options_And_Args (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      --  Use the attached '=' value format since basic Parse doesn't know
      --  which options require values; the declaration-free lexer treats a
      --  bare cluster as short options (W1-RD T3).
      Result : constant Par.Parse_Result := Parse_OK ("--verbose input.txt -o=output.txt");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional argument");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("verbose")), "Should have verbose flag");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("o")) = To_String_Type ("output.txt"),
         "Output option value should be 'output.txt'");
      Assert
        (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("input.txt"), "First argument should be 'input.txt'");
   end Test_Mixed_Options_And_Args;

   procedure Test_Complex_Command (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-v --config=app.conf input1.txt input2.txt -n=3");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag (v)");
      Assert (Result.Tree.Option_Count = 2, "Should have 2 options (config, n)");
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional arguments");
   end Test_Complex_Command;

   ---------------------------------------------------------------------------
   --  Test Cases - Delimiter and Stdio
   ---------------------------------------------------------------------------

   procedure Test_Delimiter_Forces_Positional (T : in out Parser_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-- -v --verbose file.txt");
   begin
      Assert (Result.Tree.Has_Delimiter, "Should have delimiter");
      Assert (Result.Tree.Argument_Count = 3, "Should have 3 positional arguments after delimiter");
      Assert (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("-v"), "First arg after delimiter should be '-v'");
      Assert
        (Sup.Argument_Text (Result.Tree, 2) = To_String_Type ("--verbose"),
         "Second arg after delimiter should be '--verbose'");
   end Test_Delimiter_Forces_Positional;

   procedure Test_Stdio_Marker (T : in out Parser_Test) is
      --@covers none: the '-' stdio marker token has no test-verified requirement
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("- input.txt");
   begin
      Assert (Result.Tree.Has_Stdio, "Should have stdio marker");
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional argument");
   end Test_Stdio_Marker;

   procedure Test_Options_After_Delimiter (T : in out Parser_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-v -- --help -h");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag (v before delimiter)");
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional (--help, -h after delimiter)");
   end Test_Options_After_Delimiter;

   ---------------------------------------------------------------------------
   --  Test Cases - Variadic Separator
   ---------------------------------------------------------------------------

   procedure Test_Variadic_Separator_In_Tree (T : in out Parser_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("file1.txt file2.txt ++ file3.txt");
   begin
      Assert (Result.Tree.Argument_Count = 3, "Should have 3 positional arguments");
      Assert (Result.Tree.Has_Variadic_Sep, "Should have variadic separator marker");
   end Test_Variadic_Separator_In_Tree;

   procedure Test_Has_Variadic_Sep_Flag (T : in out Parser_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result_With    : constant Par.Parse_Result := Parse_OK ("a ++ b");
      Result_Without : constant Par.Parse_Result := Parse_OK ("a b");
   begin
      Assert (Result_With.Tree.Has_Variadic_Sep, "Should have variadic separator when ++ present");
      Assert (not Result_Without.Tree.Has_Variadic_Sep, "Should not have variadic separator when ++ absent");
   end Test_Has_Variadic_Sep_Flag;

   procedure Test_Multiple_Variadic_Separators (T : in out Parser_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("a b ++ c d ++ e f");
   begin
      Assert (Result.Tree.Argument_Count = 6, "Should have 6 positional arguments");
      Assert (Result.Tree.Has_Variadic_Sep, "Should have variadic separator marker");
   --  The flag just indicates presence, multiple ++ are recorded as nodes
   end Test_Multiple_Variadic_Separators;

   procedure Test_Variadic_Sep_Then_Options (T : in out Parser_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("file1.txt file2.txt ++ --output=result.txt -v");
   begin
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional arguments");
      Assert (Result.Tree.Has_Variadic_Sep, "Should have variadic separator");
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag (v)");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option (output)");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have verbose flag");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("result.txt"),
         "Output option value should be 'result.txt'");
   end Test_Variadic_Sep_Then_Options;

   procedure Test_Variadic_Option_Before_Sep (T : in out Parser_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-i foo bar ++ baz qux");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('i', To_String_Type ("include"), True, To_String_Type ("Include patterns"), True));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Variadic option with ++ separator should succeed");
         Assert (Result.Tree.Option_Count = 2, "Should have 2 option entries");
         Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional arguments after ++");
         Assert (Result.Tree.Has_Variadic_Sep, "Should have variadic separator marker");
         Assert (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("baz"), "First positional arg should be 'baz'");
         Assert (Sup.Argument_Text (Result.Tree, 2) = To_String_Type ("qux"), "Second positional arg should be 'qux'");
      end;
   end Test_Variadic_Option_Before_Sep;

   procedure Test_Variadic_Option_Sep_Then_Option (T : in out Parser_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-i foo bar ++ --port 3000");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('i', To_String_Type ("include"), True, To_String_Type ("Include patterns"), True));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Variadic option with ++ then option should succeed");
         Assert (Result.Tree.Option_Count = 3, "Should have 3 option entries");
         Assert (Result.Tree.Has_Variadic_Sep, "Should have variadic separator marker");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("port")) = To_String_Type ("3000"),
            "Port should be 3000");
      end;
   end Test_Variadic_Option_Sep_Then_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Parse_String Interface
   ---------------------------------------------------------------------------

   procedure Test_Parse_String_Simple (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Par_Seam.Parse_String ("hello world");
   begin
      Assert (Par.Is_Success (Result), "Parse_String should succeed");
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 arguments");
   end Test_Parse_String_Simple;

   procedure Test_Parse_String_Complex (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      --  Use the attached '=' value format for basic parsing (W1-RD T3)
      Result : constant Par.Parse_Result := Par_Seam.Parse_String ("--verbose -o=output.txt input.txt");
   begin
      Assert (Par.Is_Success (Result), "Parse_String should succeed");
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
      Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 argument");
   end Test_Parse_String_Complex;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Definitions
   ---------------------------------------------------------------------------

   procedure Test_Valid_Options (T : in out Parser_Test) is
      --@covers none: generic parse-tree construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-v --output=file.txt input.txt");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      --  Define valid options
      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Parsing with valid options should succeed");
         Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
         Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
      end;
   end Test_Valid_Options;

   procedure Test_Unknown_Option_Error (T : in out Parser_Test) is
      --@covers none: asserts a parser error only; llr_8_parse.40's diagnostic, exit code and modes are unchecked
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--unknown-option");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      --  Define no options (so --unknown-option is invalid)
      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "Parsing with unknown option should fail");
      end;
   end Test_Unknown_Option_Error;

   procedure Test_Missing_Value_Error (T : in out Parser_Test) is
      --@covers none: a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--output");  --  Missing value
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      --  Define option that requires value
      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "Parsing with missing value should fail");
      end;
   end Test_Missing_Value_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Space-Separated Option Values (--opt value syntax)
   ---------------------------------------------------------------------------

   procedure Test_Space_Separated_Long_Option (T : in out Parser_Test) is
      --@covers none: llr_8_parse.24 (space-separated option values) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port 3000");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Space-separated --port 3000 should succeed");
         Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
         Assert (Sup.Option_Present (Result.Tree, To_String_Type ("port")), "Should have 'port' option");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("port")) = To_String_Type ("3000"),
            "Port value should be '3000'");
      end;
   end Test_Space_Separated_Long_Option;

   procedure Test_Space_Separated_Short_Option (T : in out Parser_Test) is
      --@covers none: llr_8_parse.24 (space-separated option values) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-o output.txt");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Space-separated -o output.txt should succeed");
         Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("o")) = To_String_Type ("output.txt"),
            "Output value should be 'output.txt'");
      end;
   end Test_Space_Separated_Short_Option;

   procedure Test_Space_Separated_Multiple_Options (T : in out Parser_Test) is
      --@covers none: llr_8_parse.24 (space-separated option values) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port 3000 --host localhost");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('h', To_String_Type ("host"), True, To_String_Type ("Host name")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Multiple space-separated options should succeed");
         Assert (Result.Tree.Option_Count = 2, "Should have 2 options");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("port")) = To_String_Type ("3000"),
            "Port value should be '3000'");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("host")) = To_String_Type ("localhost"),
            "Host value should be 'localhost'");
      end;
   end Test_Space_Separated_Multiple_Options;

   procedure Test_Mixed_Equals_And_Space_Syntax (T : in out Parser_Test) is
      --@covers none: llr_8_parse.24 (space-separated option values) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port 3000 --name=test -v");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('n', To_String_Type ("name"), True, To_String_Type ("Name")));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Mixed equals and space syntax should succeed");
         Assert (Result.Tree.Option_Count = 2, "Should have 2 options");
         Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("port")) = To_String_Type ("3000"),
            "Port value should be '3000' (space syntax)");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("name")) = To_String_Type ("test"),
            "Name value should be 'test' (equals syntax)");
         Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have verbose flag");
      end;
   end Test_Mixed_Equals_And_Space_Syntax;

   procedure Test_Space_Sep_Option_Followed_By_Option (T : in out Parser_Test) is
      --@covers none: a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port --verbose");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "--port followed by --verbose should fail (missing value)");
      end;
   end Test_Space_Sep_Option_Followed_By_Option;

   procedure Test_Space_Sep_Option_At_End (T : in out Parser_Test) is
      --@covers none: a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--verbose --port");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output")));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "--port at end of input should fail (missing value)");
      end;
   end Test_Space_Sep_Option_At_End;

   procedure Test_Space_Sep_Option_Before_Delimiter (T : in out Parser_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port -- 3000");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "--port before -- delimiter should fail (missing value)");
      end;
   end Test_Space_Sep_Option_Before_Delimiter;

   procedure Test_Space_Sep_Option_Before_Variadic_Sep (T : in out Parser_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--port ++ 3000");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "--port before ++ separator should fail (missing value)");
      end;
   end Test_Space_Sep_Option_Before_Variadic_Sep;

   procedure Test_Space_Sep_With_Positional_Args (T : in out Parser_Test) is
      --@covers none: llr_8_parse.24 (space-separated option values) is review-verified
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--output result.txt input1.txt input2.txt");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Space-separated option with positional args should succeed");
         Assert (Result.Tree.Option_Count = 1, "Should have 1 option");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("result.txt"),
            "Output value should be 'result.txt'");
         Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional arguments");
         Assert
           (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("input1.txt"), "First arg should be 'input1.txt'");
         Assert
           (Sup.Argument_Text (Result.Tree, 2) = To_String_Type ("input2.txt"), "Second arg should be 'input2.txt'");
      end;
   end Test_Space_Sep_With_Positional_Args;

   ---------------------------------------------------------------------------
   --  Test Cases - Parse Tree Queries
   ---------------------------------------------------------------------------

   procedure Test_Has_Option_Query (T : in out Parser_Test) is
      --@covers none: AST query helpers are not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--output=file.txt --input=in.txt");
   begin
      Assert (Sup.Option_Present (Result.Tree, To_String_Type ("output")), "Should have 'output' option");
      Assert (Sup.Option_Present (Result.Tree, To_String_Type ("input")), "Should have 'input' option");
      Assert (not Sup.Option_Present (Result.Tree, To_String_Type ("config")), "Should not have 'config' option");
   end Test_Has_Option_Query;

   procedure Test_Option_Node_Value_Query (T : in out Parser_Test) is
      --@covers none: AST query helpers are not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--output=result.txt");
   begin
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("output")) = To_String_Type ("result.txt"),
         "Option value should match");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("nonexistent")) = Empty_String,
         "Non-existent option should return empty string");
   end Test_Option_Node_Value_Query;

   procedure Test_Has_Flag_Query (T : in out Parser_Test) is
      --@covers none: AST query helpers are not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--verbose -d");
   begin
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("verbose")), "Should have 'verbose' flag");
      Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("d")), "Should have 'd' flag");
      Assert (not Sup.Flag_Present (Result.Tree, To_String_Type ("quiet")), "Should not have 'quiet' flag");
   end Test_Has_Flag_Query;

   procedure Test_Get_Argument_Query (T : in out Parser_Test) is
      --@covers none: AST query helpers are not cited by a test-verified LLR
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("first.txt second.txt third.txt");
   begin
      Assert (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("first.txt"), "First argument should match");
      Assert (Sup.Argument_Text (Result.Tree, 2) = To_String_Type ("second.txt"), "Second argument should match");
      Assert (Sup.Argument_Text (Result.Tree, 3) = To_String_Type ("third.txt"), "Third argument should match");
   end Test_Get_Argument_Query;

   ---------------------------------------------------------------------------
   --  Test Cases - Variadic Options
   ---------------------------------------------------------------------------

   procedure Test_Variadic_Option_Multiple_Values (T : in out Parser_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-i foo bar baz");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('i', To_String_Type ("include"), True, To_String_Type ("Include patterns"), True));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Variadic option with multiple values should succeed");
         Assert (Result.Tree.Option_Count = 3, "Should have 3 option entries (one per value)");
         Assert (Result.Tree.Argument_Count = 0, "Should have 0 positional arguments");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("i")) = To_String_Type ("foo"),
            "First option value should be 'foo'");
      end;
   end Test_Variadic_Option_Multiple_Values;

   procedure Test_Variadic_Option_Followed_By_Flag (T : in out Parser_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-i foo bar -v");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('i', To_String_Type ("include"), True, To_String_Type ("Include patterns"), True));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output")));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Variadic option followed by flag should succeed");
         Assert (Result.Tree.Option_Count = 2, "Should have 2 option entries");
         Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag");
         Assert (Result.Tree.Argument_Count = 0, "Should have 0 positional arguments");
         Assert (Sup.Flag_Present (Result.Tree, To_String_Type ("v")), "Should have verbose flag");
      end;
   end Test_Variadic_Option_Followed_By_Flag;

   procedure Test_Variadic_Option_Followed_By_Positional (T : in out Parser_Test) is
      --@covers llr_8_parse.31 llr_8_parse.8
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-i foo bar -- output.txt");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");

      Par.Option_Vectors.Append
        (Options, Sup.Def_Option ('i', To_String_Type ("include"), True, To_String_Type ("Include patterns"), True));

      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "Variadic option with delimiter should succeed");
         Assert (Result.Tree.Option_Count = 2, "Should have 2 option entries");
         Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional argument after delimiter");
         Assert
           (Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("output.txt"),
            "Positional arg should be 'output.txt'");
      end;
   end Test_Variadic_Option_Followed_By_Positional;

   ---------------------------------------------------------------------------
   --  Test Cases - Explicit Empty Values (FUNC-PARSE-030)
   ---------------------------------------------------------------------------
   --  Former behaviour replaced: AST.Make_Option recorded an empty value
   --  with Has_Value => False (Post: Has_Value = (Length (Value) > 0)), and
   --  the lexer dropped empty argv elements, so "--name ''" reported a
   --  missing value.  Has_Value now comes from the presence of the value
   --  token, whatever its length (FUNC-PARSE-030, tech spec §3.4).

   --  The Nth option node of a parse tree
   function Nth_Option (Tree : AST.Parse_Tree; Nth : Positive := 1) return AST.Parsed_Option is
      Seen : Natural := 0;
   begin
      if not AST.Is_Empty (Tree.Nodes) then
         for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
            declare
               Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
            begin
               if Node.Kind = AST.Node_Option then
                  Seen := Seen + 1;
                  if Seen = Nth then
                     return Node.Option_Data;
                  end if;
               end if;
            end;
         end loop;
      end if;
      Assert (False, "the parse tree has no option node #" & Nth'Image);
      return Sup.Make_Opt (To_String_Type ("none"), To_String_Type ("none"));
   end Nth_Option;

   --  Tokenize an argv with Tokenize_Args_Leveled (-m takes a value) and
   --  parse it against Options.
   function Parse_Argv (Args : SV.Vector; Options : Par.Option_Vector) return Par.Parse_Result is
      Defs       : constant Lex.Leveled_Option_Def_Array :=
        [(Def => (Short_Name => 'm', Requires_Value => True), Level => 0, Inherited => True)];
      No_Levels  : constant Lex.Level_Array (1 .. Natural (SV.Length (Args))) := [others => 0];
      Lex_Result : constant Lex.Tokenize_Result := Lex.Tokenize_Args_Leveled (Args, Defs, No_Levels);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");
      return Par.Parse_With_Options (Lex_Result.Tokens, Options);
   end Parse_Argv;

   --  AST.Make_Option with an empty value: Has_Value is True.
   --  @relation(FUNC-PARSE-030)
   procedure Test_Make_Option_Empty_Value_Has_Value (T : in out Parser_Test) is
      --@covers llr_8_parse.48
      pragma Unreferenced (T);
      Empty_Opt : constant AST.Parsed_Option := Sup.Make_Opt (To_String_Type ("name"), Empty_String);
   begin
      Assert (Empty_Opt.Has_Value, "030: Make_Option with an empty value has Has_Value = True");
      Assert (Sup.Value_Text (Empty_Opt) = Empty_String, "030: the value is ''");
   end Test_Make_Option_Empty_Value_Has_Value;

   --  --name= : the attached empty value is a value (030 AC2).
   --  @relation(FUNC-PARSE-030)
   procedure Test_Long_Option_Equals_Empty_Has_Value (T : in out Parser_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--name=");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed");
      Par.Option_Vectors.Append (Options, Sup.Def_Long_Option (To_String_Type ("name"), Max_Values => 1));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "030-AC2: --name= parses");
         Assert (Result.Tree.Option_Count = 1, "030-AC2: one option node");
         Assert (Nth_Option (Result.Tree).Has_Value, "030-AC2: --name= has a value");
         Assert (Sup.Value_Text (Nth_Option (Result.Tree)) = Empty_String, "030-AC2: the value is ''");
      end;
   end Test_Long_Option_Equals_Empty_Has_Value;

   --  A required-value option takes an empty Argument token as its value:
   --  --name "" and -m "" (030 AC1 / AC2); --pair "" b gives two values
   --  (030 AC4).
   --  @relation(FUNC-PARSE-030)
   procedure Test_Required_Value_Takes_Empty_Argument (T : in out Parser_Test) is
      --@covers llr_8_parse.48 llr_8_parse.49
      pragma Unreferenced (T);
      Options : Par.Option_Vector (Par.Max_Options);

      procedure Check (Word : String; Label : String) is
         Args : SV.Vector := SV.Empty_Vector (10);
      begin
         SV.Append_String (Args, Utf8 (Word));
         SV.Append_String (Args, "");
         declare
            Result : constant Par.Parse_Result := Parse_Argv (Args, Options);
         begin
            Assert (Par.Is_Success (Result), Label & ": no missing-value error");
            Assert (Result.Tree.Option_Count = 1, Label & ": one option node");
            Assert (Nth_Option (Result.Tree).Has_Value, Label & ": the occurrence carries a value");
            Assert (Sup.Value_Text (Nth_Option (Result.Tree)) = Empty_String, Label & ": the value is ''");
            Assert (Result.Tree.Argument_Count = 0, Label & ": the empty element is not a positional");
         end;
      end Check;

      Pair_Args : SV.Vector := SV.Empty_Vector (10);
   begin
      Par.Option_Vectors.Append (Options, Sup.Def_Long_Option (To_String_Type ("name"), Max_Values => 1));
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('m', To_String_Type ("message"), Max_Values => 1));
      Par.Option_Vectors.Append
        (Options, Sup.Def_Long_Option (To_String_Type ("pair"), Is_Variadic => True, Max_Values => 2));
      Check ("--name", "030-AC2 --name """"");
      Check ("-m", "030-AC1 -m """"");

      SV.Append_String (Pair_Args, "--pair");
      SV.Append_String (Pair_Args, "");
      SV.Append_String (Pair_Args, "b");
      declare
         Result : constant Par.Parse_Result := Parse_Argv (Pair_Args, Options);
      begin
         Assert (Par.Is_Success (Result), "030-AC4: --pair """" b parses");
         Assert (Result.Tree.Option_Count = 2, "030-AC4: two values in the occurrence");
         Assert
           (Sup.Value_Text (Nth_Option (Result.Tree, 1)) = Empty_String
            and then not Nth_Option (Result.Tree, 1).Is_Continuation,
            "030-AC4: the first value is '' (start of the occurrence)");
         Assert
           (Sup.Value_Text (Nth_Option (Result.Tree, 2)) = To_String_Type ("b")
            and then Nth_Option (Result.Tree, 2).Is_Continuation,
            "030-AC4: the second value is 'b' (continuation)");
      end;
   end Test_Required_Value_Takes_Empty_Argument;

   ---------------------------------------------------------------------------
   --  Capacity (W1-RA, llr_8_parse.50)
   ---------------------------------------------------------------------------

   procedure Test_Six_Hundred_Positionals_Succeed (T : in out Parser_Test) is
      --@covers none: 600 positionals stay under the node capacity; llr_8_parse.50's overflow is not reached
      pragma Unreferenced (T);
      Count  : constant Natural := 600;
      Tokens : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Result : Par.Parse_Result;
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Argument (To_String_Type ("arg")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);
      Result := Par_Seam.Parse (Tokens);
      Assert (Par.Is_Success (Result), "600 positionals must parse: the 500-node cap is gone");
      Assert (Result.Tree.Argument_Count = Count, "all 600 positionals are in the tree");
   end Test_Six_Hundred_Positionals_Succeed;

   procedure Test_Parser_Capacity_Overflow_Is_Error (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Count  : constant Natural := Natural (AST.Max_Nodes) + 1;
      Tokens : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Result : Par.Parse_Result;
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Argument (To_String_Type ("arg")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);
      Result := Par_Seam.Parse (Tokens);
      Assert (Par.Is_Error (Result), "a stream past the node capacity must be a checked parse error");
      Assert
        (Error_Kind (Result) = Parsing.Error_Too_Many_Arguments, "the parse error kind names the capacity overflow");
      Assert
        (Index (Error_Message (Result), To_String_Type ("limit")) > 0,
         "the diagnostic names the exceeded limit; got '" & As_UTF_8 (Error_Message (Result)) & "'");
   end Test_Parser_Capacity_Overflow_Is_Error;

   procedure Test_Collector_Capacity_Overflow_Is_Error (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Count   : constant Natural := AST.MAX_UNKNOWN_PARAMETERS + 1;
      Tokens  : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Options : Par.Option_Vector (Par.Max_Options);
      Result  : Par.Parse_Result;
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Long_Option (To_String_Type ("unknown")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);
      Result := Par.Parse_With_Options (Tokens, Options, Par.Mode_Collector);
      Assert (Par.Is_Error (Result), "65 unknown options must be a checked parse error");
      Assert
        (Error_Kind (Result) = Parsing.Error_Too_Many_Arguments,
         "the collector parse error kind names the capacity overflow");
      Assert
        (Index (Error_Message (Result), To_String_Type ("limit")) > 0,
         "the diagnostic names the exceeded limit; got '" & As_UTF_8 (Error_Message (Result)) & "'");
   end Test_Collector_Capacity_Overflow_Is_Error;

   --  Exactly Max_Nodes node-producing tokens, then the End_Of_Input sentinel
   --  (which appends nothing): the boundary itself is valid through both
   --  entry points (llr_8_parse.50; RRA-F2).
   procedure Test_Exactly_Max_Nodes_Succeeds (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Count               : constant Natural := Natural (AST.Max_Nodes);
      Tokens              : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Options             : Par.Option_Vector (Par.Max_Options);
      Result              : Par.Parse_Result;
      Result_With_Options : Par.Parse_Result;
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Argument (To_String_Type ("arg")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);

      Result := Par_Seam.Parse (Tokens);
      Assert (Par.Is_Success (Result), "exactly Max_Nodes node-producing tokens plus the sentinel must parse");
      Assert (Result.Tree.Argument_Count = Count, "the full capacity is in the tree");

      Result_With_Options := Par.Parse_With_Options (Tokens, Options);
      Assert
        (Par.Is_Success (Result_With_Options),
         "Parse_With_Options accepts exactly Max_Nodes nodes: the sentinel adds none");
      Assert (Result_With_Options.Tree.Argument_Count = Count, "Parse_With_Options keeps the full tree");
   end Test_Exactly_Max_Nodes_Succeeds;

   --  One node past the capacity is the same checked error through both entry
   --  points (llr_8_parse.50; RRA-F2).
   procedure Test_Max_Nodes_Plus_One_Errors_Through_Both (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Count   : constant Natural := Natural (AST.Max_Nodes) + 1;
      Tokens  : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Options : Par.Option_Vector (Par.Max_Options);
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Argument (To_String_Type ("arg")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);

      declare
         Result : constant Par.Parse_Result := Par_Seam.Parse (Tokens);
      begin
         Assert (Par.Is_Error (Result), "Parse: past Max_Nodes is a checked error");
         Assert (Error_Kind (Result) = Parsing.Error_Too_Many_Arguments, "Parse: the kind names the capacity");
      end;
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "Parse_With_Options: past Max_Nodes is a checked error");
         Assert
           (Error_Kind (Result) = Parsing.Error_Too_Many_Arguments, "Parse_With_Options: the kind names the capacity");
      end;
   end Test_Max_Nodes_Plus_One_Errors_Through_Both;

   --  A full tree refuses the node a token of any kind would add, before any
   --  Add_*: every node-producing branch of Process_Token, with and without
   --  the delimiter in front, ends in the same capacity error (llr_8_parse.50).
   procedure Test_Max_Nodes_Overflow_In_Every_Token_Branch (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Full : constant Natural := Natural (AST.Max_Nodes);

      --  Max_Nodes nodes (the delimiter counting as one when Delimited), then
      --  Tail, then an option value when With_Value.
      procedure Check (Label : String; Delimited : Boolean; Tail : Tok.Token; With_Value : Boolean := False) is
         Tokens : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Full + 4));
         Result : Par.Parse_Result;
      begin
         for I in 1 .. (if Delimited then Full - 1 else Full) loop
            Tok.Append (Tokens, Sup.Tok_Argument (To_String_Type ("arg")));
         end loop;
         if Delimited then
            Tok.Append (Tokens, Tok.Make_Delimiter);
         end if;
         Tok.Append (Tokens, Tail);
         if With_Value then
            Tok.Append (Tokens, Tok.Make_Option_Value ("v"));
         end if;
         Tok.Append (Tokens, Tok.Make_End_Of_Input);
         Result := Par_Seam.Parse (Tokens);
         Assert (Par.Is_Error (Result), Label & ": a full tree must refuse the token");
         Assert (Error_Kind (Result) = Parsing.Error_Too_Many_Arguments, Label & ": the kind names the capacity");
      end Check;
   begin
      Check ("argument", False, Sup.Tok_Argument (To_String_Type ("arg")));
      Check ("short option", False, Tok.Make_Short_Option ('v'));
      Check ("short option with value", False, Tok.Make_Short_Option ('v'), With_Value => True);
      Check ("long option", False, Sup.Tok_Long_Option (To_String_Type ("long")));
      Check ("long option with value", False, Sup.Tok_Long_Option (To_String_Type ("long")), With_Value => True);
      Check ("option value", False, Tok.Make_Option_Value ("v"));
      Check ("delimiter", False, Tok.Make_Delimiter);
      Check ("stdio", False, Tok.Make_Stdio);
      Check ("flag", False, Tok.Make_Flag ("flag"));
      Check ("variadic separator", False, Tok.Make_Variadic_Sep);
      Check ("argument after the delimiter", True, Sup.Tok_Argument (To_String_Type ("arg")));
      Check ("short option after the delimiter", True, Tok.Make_Short_Option ('v'));
      Check ("option value after the delimiter", True, Tok.Make_Option_Value ("v"));
      Check ("stdio after the delimiter", True, Tok.Make_Stdio);
   end Test_Max_Nodes_Overflow_In_Every_Token_Branch;

   --  Exactly MAX_UNKNOWN_PARAMETERS unknown options is the valid boundary
   --  (llr_8_parse.50).
   procedure Test_Collector_At_Capacity_Succeeds (T : in out Parser_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Count   : constant Natural := AST.MAX_UNKNOWN_PARAMETERS;
      Tokens  : Tok.Token_Vector := Tok.Empty_Vector (Tok.Token_Count (Count + 1));
      Options : Par.Option_Vector (Par.Max_Options);
   begin
      for I in 1 .. Count loop
         Tok.Append (Tokens, Sup.Tok_Long_Option (To_String_Type ("unknown")));
      end loop;
      Tok.Append (Tokens, Tok.Make_End_Of_Input);
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Tokens, Options, Par.Mode_Collector);
      begin
         Assert (Par.Is_Success (Result), "exactly MAX_UNKNOWN_PARAMETERS unknown options is the valid boundary");
         Assert (AST.Unknown_Count (Result.Tree) = Count, "the boundary load is fully collected");
      end;
   end Test_Collector_At_Capacity_Succeeds;

   ---------------------------------------------------------------------------
   --  Attached value on a flag declared without a value (W1-RB B8,
   --  llr_8_parse.51)
   ---------------------------------------------------------------------------

   procedure Test_Flag_Attached_Value_Long_Is_Error (T : in out Parser_Test) is
      --@covers llr_8_parse.51
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--verbose=x");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "B8: lexer succeeds");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), Empty_String));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "B8: --verbose=x on a flag is a parse error");
         Assert
           (Index (Error_Message (Result), To_String_Type ("does not take a value")) > 0,
            "B8: the diagnostic names the rule; got '" & As_UTF_8 (Error_Message (Result)) & "'");
         Assert (Error_Kind (Result) = Parsing.Error_Unexpected_Value, "B8: the kind names the unexpected value");
      end;
   end Test_Flag_Attached_Value_Long_Is_Error;

   procedure Test_Flag_Attached_Value_Short_Is_Error (T : in out Parser_Test) is
      --@covers llr_8_parse.51
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("-v=x");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "B8: lexer succeeds");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag ('v', To_String_Type ("verbose"), Empty_String));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "B8: -v=x on a flag is a parse error");
         Assert (Error_Kind (Result) = Parsing.Error_Unexpected_Value, "B8: the kind names the unexpected value");
      end;
   end Test_Flag_Attached_Value_Short_Is_Error;

   --  A value-taking option keeps the attached form (GNU convention).
   procedure Test_Value_Option_Attached_Value_Still_Succeeds (T : in out Parser_Test) is
      --@covers none: attached value of a value option (llr_8_parse.24, review); llr_8_parse.51 is about flags
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--name=v");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "B8: lexer succeeds");
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('n', To_String_Type ("name"), True, Empty_String));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "B8: --name=v on a value option still succeeds");
         Assert (Sup.Option_Present (Result.Tree, To_String_Type ("name")), "B8: option name is bound");
         Assert
           (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("name")) = To_String_Type ("v"),
            "B8: the attached value is kept");
      end;
   end Test_Value_Option_Attached_Value_Still_Succeeds;

   ---------------------------------------------------------------------------
   --  Exact long name beats the 'no-' negation synthesis (W1-RB T6,
   --  llr_8_parse.12)
   ---------------------------------------------------------------------------

   --  With both "color" and "no-color" declared, --no-color binds to the
   --  exact declaration in either declaration order.
   procedure Test_Exact_No_Prefix_Beats_Negation (T : in out Parser_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--no-color");
   begin
      Assert (Lex.Is_Success (Lex_Result), "T6: lexer succeeds");
      declare
         Options : Par.Option_Vector (Par.Max_Options);
      begin
         Par.Option_Vectors.Append (Options, Sup.Def_Flag (Par.No_Short_Option, To_String_Type ("color")));
         Par.Option_Vectors.Append (Options, Sup.Def_Flag (Par.No_Short_Option, To_String_Type ("no-color")));
         declare
            Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
         begin
            Assert (Par.Is_Success (Result), "T6: --no-color parses");
            Assert
              (Sup.Flag_Present (Result.Tree, To_String_Type ("no-color")),
               "T6: color-then-no-color: --no-color sets no-color");
            Assert
              (not Sup.Flag_Present (Result.Tree, To_String_Type ("color")),
               "T6: color-then-no-color: --no-color does not negate color");
         end;
      end;
      declare
         Options : Par.Option_Vector (Par.Max_Options);
      begin
         Par.Option_Vectors.Append (Options, Sup.Def_Flag (Par.No_Short_Option, To_String_Type ("no-color")));
         Par.Option_Vectors.Append (Options, Sup.Def_Flag (Par.No_Short_Option, To_String_Type ("color")));
         declare
            Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
         begin
            Assert (Par.Is_Success (Result), "T6: --no-color parses (reverse order)");
            Assert
              (Sup.Flag_Present (Result.Tree, To_String_Type ("no-color")),
               "T6: no-color-then-color: --no-color sets no-color");
            Assert
              (not Sup.Flag_Present (Result.Tree, To_String_Type ("color")),
               "T6: no-color-then-color: --no-color does not negate color");
         end;
      end;
   end Test_Exact_No_Prefix_Beats_Negation;

   --  Without an exact counterpart, --no-<name> still synthesizes the
   --  negation of <name>.
   procedure Test_No_Prefix_Still_Negates_Counterpart (T : in out Parser_Test) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--no-colour");
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "T6: lexer succeeds");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag (Par.No_Short_Option, To_String_Type ("colour")));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Success (Result), "T6: --no-colour parses when only colour is declared");
         Assert (Result.Tree.Flag_Count = 1, "T6: the negation is recorded as one flag occurrence");
         Assert (not Sup.Flag_Present (Result.Tree, To_String_Type ("colour")), "T6: a negated colour is not present");
      end;
   end Test_No_Prefix_Still_Negates_Counterpart;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Parser_Test);

   ---------------------------------------------------------------------------
   --  Quoted token bound (T3-6a, llr_8_parse.55, FIXED-9 precedent)
   ---------------------------------------------------------------------------

   --  An option name of Count letters.
   function Name_Of_Length (Count : Positive) return String_Type is
   begin
      return To_String_Type (String'(1 .. Count => 'a'));
   end Name_Of_Length;

   --  The quoted form of a name longer than the bound: the prefix that fits
   --  with the marker, then the marker.
   function Cut_Quoted_Name return String_Type is
      Marker : constant String := " [truncated]";
   begin
      return Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH - Marker'Length) & To_String_Type (Marker);
   end Cut_Quoted_Name;

   --  The token a diagnostic quotes for the option name Name.
   function Quoted_Name (Name : String_Type) return String_Type
   is (To_String_Type (Parsing.Bounded_Token (Sup.To_UTF (Name))));

   --  The default text of a missing value for the long option Name.
   function Missing_Text (Quoted : String_Type) return String_Type
   is (To_String_Type ("the option '--") & Quoted & To_String_Type ("' has no value"));

   procedure Test_Bounded_Token_Keeps_Bound_Length_Token (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH);
   begin
      Assert (Quoted_Name (Name) = Name, "llr_8_parse.55: a token of exactly the bound is quoted whole");
   end Test_Bounded_Token_Keeps_Bound_Length_Token;

   procedure Test_Bounded_Token_Cuts_Longer_Token (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1);
   begin
      Assert
        (Length (Quoted_Name (Name)) = Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH,
         "llr_8_parse.55: a longer token is cut to exactly the bound");
      Assert (Quoted_Name (Name) = Cut_Quoted_Name, "llr_8_parse.55: the cut keeps a prefix and ends with the marker");
   end Test_Bounded_Token_Cuts_Longer_Token;

   procedure Test_Missing_Value_Token_At_Bound (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the long option");
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', Name, True));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: a missing value is a parse error");
         Assert (Error_Kind (Result) = Parsing.Error_Missing_Value, "llr_8_parse.55: the kind is missing value");
         Assert
           (Error_Message (Result) = Missing_Text (Name),
            "llr_8_parse.55: a token of exactly the bound is quoted whole");
      end;
   end Test_Missing_Value_Token_At_Bound;

   procedure Test_Missing_Value_Token_Cut (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the long option");
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', Name, True));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: a missing value is a parse error");
         Assert
           (Error_Message (Result) = Missing_Text (Cut_Quoted_Name),
            "llr_8_parse.55: a longer token is quoted cut, with the marker");
         Assert
           (Parsing.Get_Token (Par.Error_Of (Result))'Length = Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1,
            "llr_8_parse.55: the diagnostic keeps the full token");
      end;
   end Test_Missing_Value_Token_Cut;

   procedure Test_Unexpected_Value_Token_At_Bound (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH);
      Lex_Result : constant Lex.Tokenize_Result :=
        Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name & To_String_Type ("=x")));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the attached value");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag ('v', Name, Empty_String));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: an attached value on a flag is a parse error");
         Assert (Error_Kind (Result) = Parsing.Error_Unexpected_Value, "llr_8_parse.55: the kind is unexpected value");
         Assert
           (Error_Message (Result) = To_String_Type ("option '--") & Name & To_String_Type ("' does not take a value"),
            "llr_8_parse.55: a token of exactly the bound is quoted whole");
      end;
   end Test_Unexpected_Value_Token_At_Bound;

   procedure Test_Unexpected_Value_Token_Cut (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1);
      Lex_Result : constant Lex.Tokenize_Result :=
        Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name & To_String_Type ("=x")));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the attached value");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag ('v', Name, Empty_String));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: an attached value on a flag is a parse error");
         Assert
           (Error_Message (Result) = "option '--" & Cut_Quoted_Name & To_String_Type ("' does not take a value"),
            "llr_8_parse.55: a longer token is quoted cut, with the marker");
      end;
   end Test_Unexpected_Value_Token_Cut;

   procedure Test_Unknown_Option_Token_Cut (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the long option");
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: an unknown option is a parse error");
         Assert (Error_Kind (Result) = Parsing.Error_Unknown_Option, "llr_8_parse.55: the kind is unknown option");
         Assert
           (Error_Message (Result) = "the option '--" & Cut_Quoted_Name & To_String_Type ("' is not defined"),
            "llr_8_parse.55: a longer token is quoted cut, with the marker");
      end;
   end Test_Unknown_Option_Token_Cut;

   --  The translated text (Localized_Message) quotes the same bounded token as
   --  the default text, through the identity translator (no callback installed).
   procedure Test_Localized_Missing_Value_Token_Cut (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String_Type := Name_Of_Length (Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH + 1);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--") & Name));
      Options    : Par.Option_Vector (Par.Max_Options);
   begin
      Aclida.CLI.I18n.Deactivate;
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', Name, True));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: a missing value is a parse error");
         Assert
           (To_String_Type (Aclida.CLI.I18n.Parse_Messages.Localized_Message (Par.Error_Of (Result)))
            = Missing_Text (Cut_Quoted_Name),
            "llr_8_parse.55: the translated text quotes the same bounded token");
      end;
   end Test_Localized_Missing_Value_Token_Cut;

   ---------------------------------------------------------------------------
   --  The quoted token is bounded in code points (llr_8_parse.55, A-U5c-11)
   ---------------------------------------------------------------------------

   function Repeat (Text : String; Times : Natural) return String is
      Result : String (1 .. Text'Length * Times);
   begin
      for Index in 0 .. Times - 1 loop
         Result (Index * Text'Length + 1 .. (Index + 1) * Text'Length) := Text;
      end loop;
      return Result;
   end Repeat;

   --  One character of two, three and four octets, written as octets.
   E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
   Euro    : constant String := [Character'Val (16#E2#), Character'Val (16#82#), Character'Val (16#AC#)];
   Smiley  : constant String :=
     [Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#98#), Character'Val (16#80#)];

   Marker : constant String := Parsing.TOKEN_TRUNCATION_MARKER;

   --  The bound in code points, and the code points kept when the token is cut.
   Bound : constant := Parsing.MAX_DIAGNOSTIC_TOKEN_LENGTH;
   Kept  : constant := Bound - 12;

   function Quoted (Token : String) return String
   is (Parsing.Bounded_Token (Token));

   procedure Check_Glyph (Glyph : String; Label : String) is
   begin
      Assert
        (Quoted (Repeat ("a", Bound - 1) & Glyph) = Repeat ("a", Bound - 1) & Glyph,
         "llr_8_parse.55: " & Label & " as the last code point of the bound is quoted whole");
      Assert
        (Quoted (Repeat ("a", Bound - 1) & Glyph & "z") = Repeat ("a", Kept) & Marker,
         "llr_8_parse.55: " & Label & " past the bound is cut to the first code points and the marker");
      Assert
        (Quoted (Repeat ("a", Kept - 1) & Glyph & Repeat ("a", 100)) = Repeat ("a", Kept - 1) & Glyph & Marker,
         "llr_8_parse.55: " & Label & " is the last code point kept (cut just after it)");
      Assert
        (Quoted (Repeat ("a", Kept) & Glyph & Repeat ("a", 100)) = Repeat ("a", Kept) & Marker,
         "llr_8_parse.55: " & Label & " is the first code point dropped (cut just before it)");
   end Check_Glyph;

   procedure Test_Bounded_Token_Counts_Code_Points (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
   begin
      Assert (Quoted ("") = "", "llr_8_parse.55: an empty token is quoted empty");
      Check_Glyph (E_Acute, "a two-octet character");
      Check_Glyph (Euro, "a three-octet character");
      Check_Glyph (Smiley, "a four-octet character");
   end Test_Bounded_Token_Counts_Code_Points;

   procedure Test_Bounded_Token_Four_Octet_Run (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Result : constant String := Quoted (Repeat (Smiley, 5_000));
   begin
      Assert
        (Result = Repeat (Smiley, Kept) & Marker,
         "llr_8_parse.55: a long run of four-octet characters is cut at a character boundary");
      Assert (Result'Length = 4 * Kept + 12, "llr_8_parse.55: the octets are four per kept code point and the marker");
      Assert (Quoted (Repeat (Smiley, Bound)) = Repeat (Smiley, Bound), "llr_8_parse.55: the bound itself is kept");
   end Test_Bounded_Token_Four_Octet_Run;

   --  The default text and the translated text quote the same bounded token,
   --  with one marker each, whatever the character the cut falls next to.
   procedure Test_Texts_Quote_Same_Multibyte_Token (T : in out Parser_Test) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      Name       : constant String := Repeat ("a", Kept - 1) & Smiley & Repeat ("a", 100);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Sup.To_UTF (To_String_Type ("--" & Name)));
      Options    : Par.Option_Vector (Par.Max_Options);
      Expected   : constant String := "the option '--" & Repeat ("a", Kept - 1) & Smiley & Marker & "' has no value";
   begin
      Aclida.CLI.I18n.Deactivate;
      Assert (Lex.Is_Success (Lex_Result), "llr_8_parse.55: the lexer accepts the long option");
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', To_String_Type (Name), True));
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
         Plain  : constant String := Parsing.Get_Message (Par.Error_Of (Result));
         Local  : constant String := Aclida.CLI.I18n.Parse_Messages.Localized_Message (Par.Error_Of (Result));
      begin
         Assert (Par.Is_Error (Result), "llr_8_parse.55: a missing value is a parse error");
         Assert (Plain = Expected, "llr_8_parse.55: the default text quotes the bounded token");
         Assert (Local = Expected, "llr_8_parse.55: the translated text quotes the same bounded token");
         Assert (Ada.Strings.Fixed.Count (Plain, Marker) = 1, "llr_8_parse.55: one marker in the default text");
         Assert (Ada.Strings.Fixed.Count (Local, Marker) = 1, "llr_8_parse.55: one marker in the translated text");
         Assert
           (Parsing.Get_Token (Par.Error_Of (Result)) = Name, "llr_8_parse.55: the diagnostic keeps the whole token");
      end;
   end Test_Texts_Quote_Same_Multibyte_Token;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Basic parsing tests
      S.Add_Test (Caller.Create ("Test_Single_Positional", Test_Single_Positional'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Positionals", Test_Multiple_Positionals'Access));
      S.Add_Test (Caller.Create ("Test_Empty_Input", Test_Empty_Input'Access));

      --  Short option tests
      S.Add_Test (Caller.Create ("Test_Short_Flag", Test_Short_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Short_Option_With_Value", Test_Short_Option_With_Value'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Short_Flags", Test_Multiple_Short_Flags'Access));
      S.Add_Test (Caller.Create ("Test_Combined_Short_Flags", Test_Combined_Short_Flags'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Help_Version_Bundle", Test_Builtin_Help_Version_Bundle'Access));

      --  Long option tests
      S.Add_Test (Caller.Create ("Test_Long_Flag", Test_Long_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Long_Option_With_Equals", Test_Long_Option_With_Equals'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Long_Options", Test_Multiple_Long_Options'Access));

      --  Mixed parsing tests
      S.Add_Test (Caller.Create ("Test_Mixed_Options_And_Args", Test_Mixed_Options_And_Args'Access));
      S.Add_Test (Caller.Create ("Test_Complex_Command", Test_Complex_Command'Access));

      --  Delimiter and stdio tests
      S.Add_Test (Caller.Create ("Test_Delimiter_Forces_Positional", Test_Delimiter_Forces_Positional'Access));
      S.Add_Test (Caller.Create ("Test_Stdio_Marker", Test_Stdio_Marker'Access));
      S.Add_Test (Caller.Create ("Test_Options_After_Delimiter", Test_Options_After_Delimiter'Access));

      --  Variadic separator tests
      S.Add_Test (Caller.Create ("Test_Variadic_Separator_In_Tree", Test_Variadic_Separator_In_Tree'Access));
      S.Add_Test (Caller.Create ("Test_Has_Variadic_Sep_Flag", Test_Has_Variadic_Sep_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Variadic_Separators", Test_Multiple_Variadic_Separators'Access));
      S.Add_Test (Caller.Create ("Test_Variadic_Sep_Then_Options", Test_Variadic_Sep_Then_Options'Access));
      S.Add_Test (Caller.Create ("Test_Variadic_Option_Before_Sep", Test_Variadic_Option_Before_Sep'Access));
      S.Add_Test (Caller.Create ("Test_Variadic_Option_Sep_Then_Option", Test_Variadic_Option_Sep_Then_Option'Access));

      --  Parse_String tests
      S.Add_Test (Caller.Create ("Test_Parse_String_Simple", Test_Parse_String_Simple'Access));
      S.Add_Test (Caller.Create ("Test_Parse_String_Complex", Test_Parse_String_Complex'Access));

      --  Option definition tests
      S.Add_Test (Caller.Create ("Test_Valid_Options", Test_Valid_Options'Access));
      S.Add_Test (Caller.Create ("Test_Unknown_Option_Error", Test_Unknown_Option_Error'Access));
      S.Add_Test (Caller.Create ("Test_Missing_Value_Error", Test_Missing_Value_Error'Access));

      --  Space-separated option value tests (--opt value syntax)
      S.Add_Test (Caller.Create ("Test_Space_Separated_Long_Option", Test_Space_Separated_Long_Option'Access));
      S.Add_Test (Caller.Create ("Test_Space_Separated_Short_Option", Test_Space_Separated_Short_Option'Access));
      S.Add_Test
        (Caller.Create ("Test_Space_Separated_Multiple_Options", Test_Space_Separated_Multiple_Options'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Equals_And_Space_Syntax", Test_Mixed_Equals_And_Space_Syntax'Access));
      S.Add_Test
        (Caller.Create ("Test_Space_Sep_Option_Followed_By_Option", Test_Space_Sep_Option_Followed_By_Option'Access));
      S.Add_Test (Caller.Create ("Test_Space_Sep_Option_At_End", Test_Space_Sep_Option_At_End'Access));
      S.Add_Test
        (Caller.Create ("Test_Space_Sep_Option_Before_Delimiter", Test_Space_Sep_Option_Before_Delimiter'Access));
      S.Add_Test
        (Caller.Create ("Test_Space_Sep_Option_Before_Variadic_Sep", Test_Space_Sep_Option_Before_Variadic_Sep'Access));
      S.Add_Test (Caller.Create ("Test_Space_Sep_With_Positional_Args", Test_Space_Sep_With_Positional_Args'Access));

      --  Variadic option tests
      S.Add_Test (Caller.Create ("Test_Variadic_Option_Multiple_Values", Test_Variadic_Option_Multiple_Values'Access));
      S.Add_Test
        (Caller.Create ("Test_Variadic_Option_Followed_By_Flag", Test_Variadic_Option_Followed_By_Flag'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Variadic_Option_Followed_By_Positional", Test_Variadic_Option_Followed_By_Positional'Access));

      --  Parse tree query tests
      S.Add_Test (Caller.Create ("Test_Has_Option_Query", Test_Has_Option_Query'Access));
      S.Add_Test (Caller.Create ("Test_Option_Node_Value_Query", Test_Option_Node_Value_Query'Access));
      S.Add_Test (Caller.Create ("Test_Has_Flag_Query", Test_Has_Flag_Query'Access));
      S.Add_Test (Caller.Create ("Test_Get_Argument_Query", Test_Get_Argument_Query'Access));

      --  Explicit empty values (FUNC-PARSE-030)
      S.Add_Test
        (Caller.Create ("030: Make_Option with '' has Has_Value", Test_Make_Option_Empty_Value_Has_Value'Access));
      S.Add_Test (Caller.Create ("030: --name= carries ''", Test_Long_Option_Equals_Empty_Has_Value'Access));
      S.Add_Test
        (Caller.Create
           ("030: a required value takes an empty Argument token", Test_Required_Value_Takes_Empty_Argument'Access));

      --  Capacity (W1-RA, llr_8_parse.50)
      S.Add_Test
        (Caller.Create ("050: 600 positionals parse (500-node cap gone)", Test_Six_Hundred_Positionals_Succeed'Access));
      S.Add_Test
        (Caller.Create ("050: past the node capacity is a parse error", Test_Parser_Capacity_Overflow_Is_Error'Access));
      S.Add_Test
        (Caller.Create
           ("050: 65 unknown options are a collector parse error", Test_Collector_Capacity_Overflow_Is_Error'Access));
      S.Add_Test
        (Caller.Create
           ("050: exactly Max_Nodes + sentinel parses through both", Test_Exactly_Max_Nodes_Succeeds'Access));
      S.Add_Test
        (Caller.Create
           ("050: Max_Nodes + 1 errors through both entry points", Test_Max_Nodes_Plus_One_Errors_Through_Both'Access));
      S.Add_Test
        (Caller.Create
           ("050: a full tree refuses each token kind", Test_Max_Nodes_Overflow_In_Every_Token_Branch'Access));
      S.Add_Test
        (Caller.Create ("050: 64 unknown options is the valid boundary", Test_Collector_At_Capacity_Succeeds'Access));

      --  Attached value on a flag (W1-RB B8, llr_8_parse.51)
      S.Add_Test
        (Caller.Create ("051: --verbose=x on a flag is a parse error", Test_Flag_Attached_Value_Long_Is_Error'Access));
      S.Add_Test
        (Caller.Create ("051: -v=x on a flag is a parse error", Test_Flag_Attached_Value_Short_Is_Error'Access));
      S.Add_Test
        (Caller.Create
           ("051: --name=v on a value option still succeeds", Test_Value_Option_Attached_Value_Still_Succeeds'Access));

      --  Exact long name beats the no- negation synthesis (W1-RB T6, llr_8_parse.12)
      S.Add_Test
        (Caller.Create
           ("012: exact --no-color beats the no- synthesis (both orders)", Test_Exact_No_Prefix_Beats_Negation'Access));
      S.Add_Test
        (Caller.Create ("012: --no-colour still negates colour", Test_No_Prefix_Still_Negates_Counterpart'Access));

      S.Add_Test (Caller.Create ("Nodes_Equal: option variant", Test_Nodes_Equal_Option'Access));
      S.Add_Test
        (Caller.Create ("Nodes_Equal: flag, argument and markers", Test_Nodes_Equal_Flag_Argument_Markers'Access));
      S.Add_Test (Caller.Create ("Unknown_Params_Equal: every field", Test_Unknown_Params_Equal'Access));

      --  Quoted token bound (T3-6a, llr_8_parse.55)
      S.Add_Test
        (Caller.Create
           ("055: Bounded_Token keeps a token of the bound", Test_Bounded_Token_Keeps_Bound_Length_Token'Access));
      S.Add_Test
        (Caller.Create ("055: Bounded_Token cuts a longer token", Test_Bounded_Token_Cuts_Longer_Token'Access));
      S.Add_Test
        (Caller.Create ("055: Bounded_Token counts code points", Test_Bounded_Token_Counts_Code_Points'Access));
      S.Add_Test
        (Caller.Create
           ("055: Bounded_Token cuts a run of four-octet characters", Test_Bounded_Token_Four_Octet_Run'Access));
      S.Add_Test
        (Caller.Create
           ("055: both texts quote the same multibyte token", Test_Texts_Quote_Same_Multibyte_Token'Access));
      S.Add_Test (Caller.Create ("055: missing value, token of the bound", Test_Missing_Value_Token_At_Bound'Access));
      S.Add_Test (Caller.Create ("055: missing value, token cut", Test_Missing_Value_Token_Cut'Access));
      S.Add_Test
        (Caller.Create ("055: unexpected value, token of the bound", Test_Unexpected_Value_Token_At_Bound'Access));
      S.Add_Test (Caller.Create ("055: unexpected value, token cut", Test_Unexpected_Value_Token_Cut'Access));
      S.Add_Test (Caller.Create ("055: unknown option, token cut", Test_Unknown_Option_Token_Cut'Access));
      S.Add_Test
        (Caller.Create
           ("055: Localized_Message quotes the same bounded token", Test_Localized_Missing_Value_Token_Cut'Access));

      return S;
   end Suite;

end Aclida_CLI_Parsing_Parser_Tests;
