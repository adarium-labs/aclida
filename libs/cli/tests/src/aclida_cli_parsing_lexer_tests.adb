-------------------------------------------------------------------------------
--  Aclida_CLI_Parsing_Lexer_Tests - Unit Tests for Lexer (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018)
--    @relation(FUNC-PARSE-019) @relation(FUNC-PARSE-020)
--    @relation(FUNC-PARSE-021) @relation(FUNC-PARSE-022)
--    @relation(FUNC-PARSE-030) @relation(FUNC-PARSE-029)

with Aclida.UTF_8.Substitution;
with Ada.Assertions;
with AUnit.Assertions;
with AUnit.Test_Caller;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Tokens;
with Aclida.Containers.String_Vectors;
with String_Types; use String_Types;

with Aclida_Parse_Support;

package body Aclida_CLI_Parsing_Lexer_Tests is

   --  The UTF-8 text of a value: ill-formed octets become U+FFFD (the seam of ADR-0045 U2).
   function Utf8 (Text : String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (Text));

   function Utf8 (Text : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Text)));

   use AUnit.Assertions;
   use Aclida.CLI.Parsing.Lexer;
   use Aclida.CLI.Parsing.Lexer.Test_Seam;

   package Tok renames Aclida.CLI.Parsing.Tokens;
   use type Tok.Token_Kind;
   use type Aclida.CLI.Parsing.Source_Loc;
   package SV renames Aclida.Containers.String_Vectors;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Assert token at index has expected kind and value
   procedure Assert_Token
     (Tokens         : Tok.Token_Vector;
      Index          : Positive;
      Expected_Kind  : Tok.Token_Kind;
      Expected_Value : String;
      Message        : String := "")
   is
      T : Tok.Token;
   begin
      Assert (Index <= Natural (Tok.Length (Tokens)), Message & String'(": Token index out of range"));
      T := Tok.Element (Tokens, Index);
      Assert
        (T.Kind = Expected_Kind,
         Message
         & String'(": Expected kind ")
         & Tok.Token_Kind'Image (Expected_Kind)
         & String'(" but got ")
         & Tok.Token_Kind'Image (T.Kind));
      Assert
        (As_UTF_8 (Aclida_Parse_Support.Value_Text (T)) = Expected_Value,
         Message
         & String'(": Expected value '")
         & Expected_Value
         & String'("' but got '")
         & As_UTF_8 (Aclida_Parse_Support.Value_Text (T))
         & String'("'"));
   end Assert_Token;

   --  Assert token count (excluding End_Of_Input)
   procedure Assert_Token_Count (Tokens : Tok.Token_Vector; Expected : Natural; Message : String := "") is
      Actual : constant Natural := Natural (Tok.Length (Tokens));
   begin
      --  Expected + 1 for End_Of_Input
      Assert
        (Actual = Expected + 1,
         Message
         & String'(": Expected ")
         & Natural'Image (Expected)
         & String'(" tokens but got ")
         & Natural'Image (Actual - 1));
   end Assert_Token_Count;

   ---------------------------------------------------------------------------
   --  Positional Argument Tests
   ---------------------------------------------------------------------------

   procedure Test_Single_Positional_Argument (T : in out Lexer_Test) is
      --@covers none: positional-argument tokenization is llr_8_parse.2, review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("hello");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single positional");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "hello", "First token");
      Assert_Token (Result.Tokens, 2, Tok.End_Of_Input, "", "End marker");
   end Test_Single_Positional_Argument;

   --  A short option built from a non-ASCII short name carries the UTF-8 bytes of its code point.
   procedure Test_Short_Option_Non_ASCII_Text (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Tk : constant Tok.Token := Tok.Make_Short_Option (Wide_Wide_Character'Val (16#E9#));
   begin
      Assert (Tk.Kind = Tok.Short_Option, "The token is a short option");
      Assert (Tok.Get_Value (Tk) = Character'Val (16#C3#) & Character'Val (16#A9#), "U+00E9 is carried as C3 A9");
   end Test_Short_Option_Non_ASCII_Text;

   procedure Test_Multiple_Positional_Arguments (T : in out Lexer_Test) is
      --@covers none: positional-argument tokenization is llr_8_parse.2, review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("file1.txt file2.txt file3.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three positional args");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "file1.txt", "First file");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "file2.txt", "Second file");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "file3.txt", "Third file");
   end Test_Multiple_Positional_Arguments;

   procedure Test_Positional_With_Special_Chars (T : in out Lexer_Test) is
      --@covers none: positional-argument tokenization is llr_8_parse.2, review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("file@name.txt path/to/file");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Two positional args");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "file@name.txt", "File with @");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "path/to/file", "Path with /");
   end Test_Positional_With_Special_Chars;

   ---------------------------------------------------------------------------
   --  Short Option Tests
   ---------------------------------------------------------------------------

   procedure Test_Single_Short_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-v");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single short option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "Verbose option");
   end Test_Single_Short_Option;

   procedure Test_Multiple_Short_Options (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-v -f -o");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three short options");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "First option");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "f", "Second option");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "o", "Third option");
   end Test_Multiple_Short_Options;

   procedure Test_Combined_Short_Options (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-vfo");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Combined expands to three");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "First combined");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "f", "Second combined");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "o", "Third combined");
   end Test_Combined_Short_Options;

   --  W1-RD T3: the declaration-free pipeline cannot know which short
   --  options take a value, so it treats every valid short-option character
   --  of a cluster as a short option.  -n5 is the rule's canonical case and
   --  must agree with Tokenize_Args_With_Options for flags.  An attached
   --  value needs the explicit '=' (Test_Short_Option_With_Equals_Value).
   procedure Test_Short_Option_Cluster_Digits (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-n5");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Two short options");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "n", "First cluster character");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "5", "Digit is a short option here");
   end Test_Short_Option_Cluster_Digits;

   procedure Test_Short_Option_With_Equals_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-o=output.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "o", "Option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "output.txt", "Equals value");
   end Test_Short_Option_With_Equals_Value;

   ---------------------------------------------------------------------------
   --  Long Option Tests
   ---------------------------------------------------------------------------

   procedure Test_Single_Long_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--verbose");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single long option");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verbose", "Verbose option");
   end Test_Single_Long_Option;

   procedure Test_Long_Option_With_Equals_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--file=test.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "file", "File option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "test.txt", "Value");
   end Test_Long_Option_With_Equals_Value;

   procedure Test_Long_Option_With_Empty_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--file=");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and empty value");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "file", "File option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "", "Empty value");
   end Test_Long_Option_With_Empty_Value;

   procedure Test_Multiple_Long_Options (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--verbose --debug --quiet");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three long options");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verbose", "First");
      Assert_Token (Result.Tokens, 2, Tok.Long_Option, "debug", "Second");
      Assert_Token (Result.Tokens, 3, Tok.Long_Option, "quiet", "Third");
   end Test_Multiple_Long_Options;

   ---------------------------------------------------------------------------
   --  Mixed Options and Arguments Tests
   ---------------------------------------------------------------------------

   procedure Test_Options_With_Positional_Args (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--verbose input.txt -o output.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 4, "Mixed tokens");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verbose", "Verbose");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "input.txt", "Input file");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "o", "Output option");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "output.txt", "Output file");
   end Test_Options_With_Positional_Args;

   procedure Test_Complex_Command_Line (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("cmd --config=app.cfg -vf file1.txt file2.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      --  cmd, --config, app.cfg, -v, -f, file1.txt, file2.txt = 7 tokens
      Assert_Token_Count (Result.Tokens, 7, "Complex command");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "cmd", "Command name");
      Assert_Token (Result.Tokens, 2, Tok.Long_Option, "config", "Config option");
      Assert_Token (Result.Tokens, 3, Tok.Option_Value, "app.cfg", "Config value");
      Assert_Token (Result.Tokens, 4, Tok.Short_Option, "v", "Verbose");
      Assert_Token (Result.Tokens, 5, Tok.Short_Option, "f", "Force");
      Assert_Token (Result.Tokens, 6, Tok.Argument, "file1.txt", "First file");
      Assert_Token (Result.Tokens, 7, Tok.Argument, "file2.txt", "Second file");
   end Test_Complex_Command_Line;

   ---------------------------------------------------------------------------
   --  Delimiter and Stdio Tests
   ---------------------------------------------------------------------------

   procedure Test_Delimiter_Forces_Positional (T : in out Lexer_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--verbose -- --not-an-option -v");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 4, "Delimiter plus args");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verbose", "Before delimiter");
      Assert_Token (Result.Tokens, 2, Tok.Delimiter, "--", "Delimiter");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "--not-an-option", "Forced positional");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "-v", "Forced positional short");
   end Test_Delimiter_Forces_Positional;

   procedure Test_Stdio_Marker (T : in out Lexer_Test) is
      --@covers none: the '-' stdio marker token has no test-verified requirement
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("cat - output.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "With stdio marker");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "cat", "Command");
      Assert_Token (Result.Tokens, 2, Tok.Stdio, "-", "Stdio marker");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "output.txt", "Output");
   end Test_Stdio_Marker;

   procedure Test_Options_After_Delimiter (T : in out Lexer_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-- -a --bee -cee");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 4, "All positional after delimiter");
      Assert_Token (Result.Tokens, 1, Tok.Delimiter, "--", "Delimiter");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "-a", "Positional");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "--bee", "Positional");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "-cee", "Positional");
   end Test_Options_After_Delimiter;

   ---------------------------------------------------------------------------
   --  Variadic Separator Tests
   ---------------------------------------------------------------------------

   procedure Test_Variadic_Separator_Simple (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("++");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single variadic separator");
      Assert_Token (Result.Tokens, 1, Tok.Variadic_Sep, "++", "Variadic separator");
   end Test_Variadic_Separator_Simple;

   procedure Test_Variadic_Separator_With_Args (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("file1.txt file2.txt ++ file3.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 4, "Args with variadic separator");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "file1.txt", "First file");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "file2.txt", "Second file");
      Assert_Token (Result.Tokens, 3, Tok.Variadic_Sep, "++", "Variadic separator");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "file3.txt", "Third file");
   end Test_Variadic_Separator_With_Args;

   procedure Test_Variadic_Separator_With_Options (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("file1.txt file2.txt ++ --output result.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 5, "Args, separator, then options");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "file1.txt", "First file");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "file2.txt", "Second file");
      Assert_Token (Result.Tokens, 3, Tok.Variadic_Sep, "++", "Variadic separator");
      Assert_Token (Result.Tokens, 4, Tok.Long_Option, "output", "Output option");
      Assert_Token (Result.Tokens, 5, Tok.Argument, "result.txt", "Output value");
   end Test_Variadic_Separator_With_Options;

   procedure Test_Variadic_Separator_Multiple (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("a b ++ c d ++ e f");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 8, "Multiple variadic separators");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "a", "First arg");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "b", "Second arg");
      Assert_Token (Result.Tokens, 3, Tok.Variadic_Sep, "++", "First separator");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "c", "Third arg");
      Assert_Token (Result.Tokens, 5, Tok.Argument, "d", "Fourth arg");
      Assert_Token (Result.Tokens, 6, Tok.Variadic_Sep, "++", "Second separator");
      Assert_Token (Result.Tokens, 7, Tok.Argument, "e", "Fifth arg");
      Assert_Token (Result.Tokens, 8, Tok.Argument, "f", "Sixth arg");
   end Test_Variadic_Separator_Multiple;

   procedure Test_Variadic_Separator_At_End (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("file1.txt file2.txt ++");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Args ending with separator");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "file1.txt", "First file");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "file2.txt", "Second file");
      Assert_Token (Result.Tokens, 3, Tok.Variadic_Sep, "++", "Variadic separator at end");
   end Test_Variadic_Separator_At_End;

   procedure Test_Variadic_Separator_Does_Not_Force_Positional (T : in out Lexer_Test) is
      --@covers none: llr_8_parse.23 (the ++ variadic separator) is review-verified
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("++ --verbose -o output.txt");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      --  Unlike --, ++ does NOT force following tokens as positional
      Assert_Token_Count (Result.Tokens, 4, "Separator then normal options");
      Assert_Token (Result.Tokens, 1, Tok.Variadic_Sep, "++", "Variadic separator");
      Assert_Token (Result.Tokens, 2, Tok.Long_Option, "verbose", "Still parsed as option");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "o", "Still parsed as option");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "output.txt", "Option value");
   end Test_Variadic_Separator_Does_Not_Force_Positional;

   ---------------------------------------------------------------------------
   --  Quoted String Tests
   ---------------------------------------------------------------------------

   procedure Test_Double_Quoted_Argument (T : in out Lexer_Test) is
      --@covers none: quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("""hello""");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single quoted arg");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "hello", "Quoted content");
   end Test_Double_Quoted_Argument;

   procedure Test_Single_Quoted_Argument (T : in out Lexer_Test) is
      --@covers none: quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("'hello'");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single quoted arg");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "hello", "Quoted content");
   end Test_Single_Quoted_Argument;

   procedure Test_Quoted_With_Spaces (T : in out Lexer_Test) is
      --@covers none: quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("""hello world""");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Quoted with spaces");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "hello world", "Preserved spaces");
   end Test_Quoted_With_Spaces;

   procedure Test_Escaped_Characters (T : in out Lexer_Test) is
      --@covers none: escape decoding in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("""hello\nworld""");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "With escape");
      --  \n should become actual newline
      Assert
        (As_UTF_8 (Aclida_Parse_Support.Value_Text (Tok.Element (Result.Tokens, 1)))
         = String'("hello") & ASCII.LF & String'("world"),
         "Newline escape should be converted");
   end Test_Escaped_Characters;

   ---------------------------------------------------------------------------
   --  Edge Case Tests
   ---------------------------------------------------------------------------

   procedure Test_Empty_Input (T : in out Lexer_Test) is
      --@covers none: whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("");
   begin
      Assert (Is_Success (Result), "Empty input should succeed");
      Assert_Token_Count (Result.Tokens, 0, "No tokens except end marker");
      Assert_Token (Result.Tokens, 1, Tok.End_Of_Input, "", "Only end marker");
   end Test_Empty_Input;

   procedure Test_Whitespace_Only (T : in out Lexer_Test) is
      --@covers none: whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("   ");
   begin
      Assert (Is_Success (Result), "Whitespace should succeed");
      Assert_Token_Count (Result.Tokens, 0, "No tokens except end marker");
   end Test_Whitespace_Only;

   procedure Test_Multiple_Spaces (T : in out Lexer_Test) is
      --@covers none: whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("arg1    arg2     arg3");
   begin
      Assert (Is_Success (Result), "Multiple spaces should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three args despite spaces");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "arg1", "First");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "arg2", "Second");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "arg3", "Third");
   end Test_Multiple_Spaces;

   procedure Test_Long_Option_With_Hyphens (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--my-long-option");
   begin
      Assert (Is_Success (Result), "Hyphenated option should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "my-long-option", "Hyphenated");
   end Test_Long_Option_With_Hyphens;

   procedure Test_Long_Option_With_Underscores (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--my_long_option");
   begin
      Assert (Is_Success (Result), "Underscored option should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "my_long_option", "Underscored");
   end Test_Long_Option_With_Underscores;

   procedure Test_Long_Option_Non_ASCII_Letter (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      --  Build "--café=value" as a UTF-8 byte string so the test is portable
      --  across every anystrings backend regardless of source-file encoding:
      --  the standard backend stores UTF-8 verbatim; the vss backend decodes
      --  it to codepoints. From_UTF_8 is the documented portable entry point.
      Eacute_UTF_8  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Input_UTF_8   : constant String := String'("--caf") & Eacute_UTF_8 & String'("=value");
      Decoded       : constant UTF_8_Decode_Result := From_UTF_8 (Input_UTF_8);
      Result        : Tokenize_Result;
      --  Get_Value (token) now returns the underlying String_Type. We
      --  compare via As_UTF_8 in Assert_Token, so the expected name is
      --  the UTF-8 byte sequence corresponding to "café": "caf" followed
      --  by 0xC3 0xA9 (UTF-8 encoding of U+00E9).
      Expected_Name : constant String := String'("caf") & Eacute_UTF_8;
   begin
      Assert (Is_Ok (Decoded), "Test fixture UTF-8 must decode without error");
      Result := Tokenize (Input_UTF_8);

      Assert (Is_Success (Result), "--café=value tokenize should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Long option + value");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, Expected_Name, "Long option name preserves non-ASCII letter");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "value", "Attached value");
   end Test_Long_Option_Non_ASCII_Letter;

   ---------------------------------------------------------------------------
   --  Tokenize_Args Tests
   ---------------------------------------------------------------------------

   procedure Test_Tokenize_Args (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Args   : SV.Vector := SV.Empty_Vector (10);
      Result : Tokenize_Result;
   begin
      SV.Append_String (Args, "--verbose");
      SV.Append_String (Args, "-o");
      SV.Append_String (Args, "output.txt");

      Result := Tokenize_Args (Args);

      Assert (Is_Success (Result), "Tokenize_Args should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three tokens from args");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verbose", "First arg");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "o", "Second arg");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "output.txt", "Third arg");
   end Test_Tokenize_Args;

   procedure Test_Tokenize_Args_Non_ASCII (T : in out Lexer_Test) is
      --@covers none: argv code-point preservation has no test-verified LLR; no option token kind is asserted
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      --  "café" as UTF-8 bytes, decoded once (portable across backends).
      --  Assert_Token compares via As_UTF_8, so the expected image is the
      --  same byte sequence: a Latin-1 re-read of the bytes (the former
      --  bug) would yield "cafÃ©" on the wide backends.
      Cafe_UTF_8 : constant String := String'("caf") & Character'Val (16#C3#) & Character'Val (16#A9#);
      Decoded    : constant UTF_8_Decode_Result := From_UTF_8 (Cafe_UTF_8);
      Defs       : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'o', Requires_Value => True)];
      Args       : Vector := Empty_Vector (10);
      Result     : Tokenize_Result;
   begin
      Assert (Is_Ok (Decoded), "Test fixture UTF-8 must decode without error");
      Append_String (Args, "--name");
      Append_String (Args, Utf8 (Get_Value (Decoded)));
      Append_String (Args, "--");
      Append_String (Args, Utf8 (Get_Value (Decoded)));

      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "Tokenize_Args should succeed");
      Assert_Token (Result.Tokens, 2, Tok.Argument, Cafe_UTF_8, "Option value keeps its code points");
      Assert_Token (Result.Tokens, 4, Tok.Argument, Cafe_UTF_8, "Positional after -- keeps its code points");

      Result := Tokenize_Args_With_Options (Args, Defs);
      Assert (Is_Success (Result), "Tokenize_Args_With_Options should succeed");
      Assert_Token (Result.Tokens, 2, Tok.Argument, Cafe_UTF_8, "Option-aware: value keeps its code points");
      Assert_Token (Result.Tokens, 4, Tok.Argument, Cafe_UTF_8, "Option-aware: positional keeps its code points");
   end Test_Tokenize_Args_Non_ASCII;

   ---------------------------------------------------------------------------
   --  Explicit Empty Values and Short-Option '=' (FUNC-PARSE-030, tech spec
   --  option-value-surface §4.4)
   ---------------------------------------------------------------------------
   --  Former behaviour replaced: Tokenize_Args_Leveled dropped every empty
   --  argv element before "--", and a value-taking short option kept the
   --  '=' of "-o=value" in its value ("=value").  Split_Value and the
   --  Value_Delimiter subtype are removed (ADR-0031 §3: splitting is the
   --  binder's job); no lexer test covered them, so none is deleted here.

   --  Leveled definitions: -m and -c take a value, -v is a flag.
   LEVELED_DEFS : constant Leveled_Option_Def_Array :=
     [(Def => (Short_Name => 'm', Requires_Value => True), Level => 0, Inherited => True),
      (Def => (Short_Name => 'c', Requires_Value => True), Level => 0, Inherited => True),
      (Def => (Short_Name => 'o', Requires_Value => True), Level => 0, Inherited => True),
      (Def => (Short_Name => 'v', Requires_Value => False), Level => 0, Inherited => True)];

   --  Levels of an argv with no command path: every element at level 0.
   --  Tokenize_Args_Leveled takes one level per argv element (its Pre).
   function Zero_Levels (Args : SV.Vector) return Level_Array is
      Levels : constant Level_Array (1 .. Natural (SV.Length (Args))) := [others => 0];
   begin
      return Levels;
   end Zero_Levels;

   --  True when Tokenize_Args_Leveled refuses Levels for Args (its Pre fails
   --  when Levels does not give one level per argv element).
   function Levels_Refused (Args : SV.Vector; Levels : Level_Array) return Boolean is
   begin
      declare
         Result : constant Tokenize_Result := Tokenize_Args_Leveled (Args, LEVELED_DEFS, Levels);
         pragma Unreferenced (Result);
      begin
         return False;
      end;
   exception
      when Ada.Assertions.Assertion_Error =>
         return True;
   end Levels_Refused;

   --  An empty argv element is an Argument token holding "" with a
   --  whole-element location, alone, between words, and after "--".
   --  @relation(FUNC-PARSE-030)
   procedure Test_Leveled_Empty_Element_Is_Argument (T : in out Lexer_Test) is
      --@covers llr_8_parse.48
      pragma Unreferenced (T);
      Alone   : SV.Vector := SV.Empty_Vector (10);
      Between : SV.Vector := SV.Empty_Vector (10);
      Operand : SV.Vector := SV.Empty_Vector (10);
      Result  : Tokenize_Result;
   begin
      SV.Append_String (Alone, "");
      Result := Tokenize_Args_Leveled (Alone, LEVELED_DEFS, Zero_Levels (Alone));
      Assert (Is_Success (Result), "030: [""""] tokenizes");
      Assert_Token_Count (Result.Tokens, 1, "030: [""""] gives one token");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "", "030: the empty element is an Argument holding ''");
      Assert
        (Tok.Element (Result.Tokens, 1).Loc = (Arg => 1, First => 0, Last => 0),
         "030: the empty token covers the whole element 1");

      SV.Append_String (Between, "--name");
      SV.Append_String (Between, "");
      SV.Append_String (Between, "b");
      Result := Tokenize_Args_Leveled (Between, LEVELED_DEFS, Zero_Levels (Between));
      Assert (Is_Success (Result), "030: [--name, """", b] tokenizes");
      Assert_Token_Count (Result.Tokens, 3, "030: the empty element is not dropped");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "name", "030: --name");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "", "030: the empty element is an Argument");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "b", "030: b");
      Assert
        (Tok.Element (Result.Tokens, 2).Loc = (Arg => 2, First => 0, Last => 0),
         "030: the empty token covers the whole element 2");

      SV.Append_String (Operand, "--");
      SV.Append_String (Operand, "");
      Result := Tokenize_Args_Leveled (Operand, LEVELED_DEFS, Zero_Levels (Operand));
      Assert (Is_Success (Result), "030: [--, """"] tokenizes");
      Assert_Token_Count (Result.Tokens, 2, "030: delimiter and empty operand");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "", "030: the empty operand after -- is an Argument");
   end Test_Leveled_Empty_Element_Is_Argument;

   --  A value-taking short option strips ONE leading '=' from the rest of
   --  its cluster: -m= gives "", -o=value gives "value", -cnever gives
   --  "never", -o==x gives "=x"; -vm=x keeps the flag.
   --  @relation(FUNC-PARSE-030) @relation(FUNC-PARSE-029)
   procedure Test_Leveled_Short_Option_Equals_Stripped (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);

      procedure Check (Element : String; Name : String; Value : String; Count : Positive := 2) is
         Args   : SV.Vector := SV.Empty_Vector (10);
         Result : Tokenize_Result;
      begin
         SV.Append_String (Args, Utf8 (Element));
         Result := Tokenize_Args_Leveled (Args, LEVELED_DEFS, Zero_Levels (Args));
         Assert (Is_Success (Result), String'("030: ") & Element & String'(" tokenizes"));
         Assert_Token_Count (Result.Tokens, Count, String'("030: ") & Element);
         Assert_Token
           (Result.Tokens, Count - 1, Tok.Short_Option, Name, String'("030: ") & Element & String'(" option"));
         Assert_Token (Result.Tokens, Count, Tok.Option_Value, Value, String'("030: ") & Element & String'(" value"));
      end Check;
   begin
      Check ("-m=", "m", "");
      Check ("-o=value", "o", "value");
      Check ("-ovalue", "o", "value");
      Check ("-cnever", "c", "never");
      Check ("-c=never", "c", "never");
      Check ("-o==x", "o", "=x");
      Check ("-vm=x", "m", "x", Count => 3);
   end Test_Leveled_Short_Option_Equals_Stripped;

   --  A value-taking short option last in its cluster has no value token
   --  (the parser decides: next word for a required value, bare occurrence
   --  for an optional value, FUNC-PARSE-029).
   --  @relation(FUNC-PARSE-029)
   procedure Test_Leveled_Short_Option_Last_In_Cluster (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Args   : SV.Vector := SV.Empty_Vector (10);
      Result : Tokenize_Result;
   begin
      SV.Append_String (Args, "-vc");
      SV.Append_String (Args, "never");
      Result := Tokenize_Args_Leveled (Args, LEVELED_DEFS, Zero_Levels (Args));
      Assert (Is_Success (Result), "029: -vc never tokenizes");
      Assert_Token_Count (Result.Tokens, 3, "029: -v, -c, never");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "029: flag v");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "c", "029: option c, no attached value");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "never", "029: the next element stays an Argument");
      Assert (Tok.Element (Result.Tokens, 3).Loc.Arg = 2, "029: 'never' comes from element 2");
   end Test_Leveled_Short_Option_Last_In_Cluster;

   --  Tokenize_Args_Leveled has no level-0 fallback: Levels must give the
   --  level of every argv element, so a shorter Levels fails its Pre (strict
   --  contract, T3-7); one level per element is accepted.
   procedure Test_Leveled_Levels_Must_Match_Argv (T : in out Lexer_Test) is
      --@covers llr_8_parse.41
      pragma Unreferenced (T);
      Args  : SV.Vector := SV.Empty_Vector (10);
      Short : constant Level_Array (1 .. 1) := [others => 0];
   begin
      SV.Append_String (Args, "a");
      SV.Append_String (Args, "b");
      Assert (Levels_Refused (Args, Short), "T3-7: one level for two argv elements fails the Pre");
      Assert (not Levels_Refused (Args, Zero_Levels (Args)), "T3-7: one level per argv element is accepted");
   end Test_Leveled_Levels_Must_Match_Argv;

   ---------------------------------------------------------------------------
   --  POSIX Option-Aware Tokenization Tests (Guideline 5)
   ---------------------------------------------------------------------------

   --  Test option with numeric attached value (-p1234)
   procedure Test_Option_Aware_Numeric_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define 'p' as option requiring value
      Defs   : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'p', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-p1234");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "p", "Option p");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "1234", "Attached value");
   end Test_Option_Aware_Numeric_Value;

   --  Test option with all-letter attached value (-ftext)
   procedure Test_Option_Aware_Letter_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define 'f' as option requiring value
      Defs   : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'f', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-ftext");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "f", "Option f");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "text", "Attached value");
   end Test_Option_Aware_Letter_Value;

   --  Test flag followed by option with value (-vp1234)
   procedure Test_Option_Aware_Flag_Then_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define 'v' as flag, 'p' as option requiring value
      Defs   : constant Lexer_Option_Def_Array :=
        [(Short_Name => 'v', Requires_Value => False), (Short_Name => 'p', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-vp1234");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Flag, option, and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "Flag v");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "p", "Option p");
      Assert_Token (Result.Tokens, 3, Tok.Option_Value, "1234", "Value for p");
   end Test_Option_Aware_Flag_Then_Option;

   --  Test multiple flags followed by option with value (-abcp1234)
   procedure Test_Option_Aware_Multi_Flag_Then_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define a,b,c as flags, p as option requiring value
      Defs   : constant Lexer_Option_Def_Array :=
        [(Short_Name => 'a', Requires_Value => False),
         (Short_Name => 'b', Requires_Value => False),
         (Short_Name => 'c', Requires_Value => False),
         (Short_Name => 'p', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-abcp1234");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 5, "Three flags, option, and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Flag a");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "b", "Flag b");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "c", "Flag c");
      Assert_Token (Result.Tokens, 4, Tok.Short_Option, "p", "Option p");
      Assert_Token (Result.Tokens, 5, Tok.Option_Value, "1234", "Value for p");
   end Test_Option_Aware_Multi_Flag_Then_Option;

   --  Test combined flags only (-abc with all flags)
   procedure Test_Option_Aware_All_Flags (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define a,b,c all as flags (no value required)
      Defs   : constant Lexer_Option_Def_Array :=
        [(Short_Name => 'a', Requires_Value => False),
         (Short_Name => 'b', Requires_Value => False),
         (Short_Name => 'c', Requires_Value => False)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-abc");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three flags");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Flag a");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "b", "Flag b");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "c", "Flag c");
   end Test_Option_Aware_All_Flags;

   --  Test option that requires value but given alone (-p)
   procedure Test_Option_Aware_Missing_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      --  Define 'p' as option requiring value
      Defs   : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'p', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-p");
      Result := Tokenize_Args_With_Options (Args, Defs);

      --  Lexer succeeds - parser will catch missing value
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Just the option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "p", "Option p");
   end Test_Option_Aware_Missing_Value;

   --  Test fallback to heuristic when no option defs provided
   procedure Test_Option_Aware_No_Defs_Fallback (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-abc");
      --  No option definitions - falls back to heuristic
      Result := Tokenize_Args_With_Options (Args, No_Option_Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      --  Heuristic: all letters = combined flags
      Assert_Token_Count (Result.Tokens, 3, "Three flags (heuristic)");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Flag a");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "b", "Flag b");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "c", "Flag c");
   end Test_Option_Aware_No_Defs_Fallback;

   ---------------------------------------------------------------------------
   --  POSIX Special Character Short Option Tests
   ---------------------------------------------------------------------------

   --  Test -? is not a short name: the element is an option value (llr_8_parse.22)
   procedure Test_Question_Mark_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-?");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -?");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-?", "Question mark is not an option");
   end Test_Question_Mark_Option;

   --  Test -v? : v is an option, the rest is not a cluster of short names
   procedure Test_Question_Mark_Combined (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-v?");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -v?");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "First option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "?", "The rest is a value");
   end Test_Question_Mark_Combined;

   --  Test -? with option definitions: not a short name, whatever the definitions
   procedure Test_Question_Mark_With_Defs (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      Defs   : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'v', Requires_Value => False)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-?");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-?", "Not an option");
   end Test_Question_Mark_With_Defs;

   --  Test -@: not a short name, the element is an option value (llr_8_parse.22)
   procedure Test_At_Sign_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-@");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -@");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-@", "At sign is not an option");
   end Test_At_Sign_Option;

   --  Test -+: not a short name, the element is an option value (llr_8_parse.22)
   procedure Test_Plus_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-+");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -+");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-+", "Plus is not an option");
   end Test_Plus_Option;

   --  Test -#: not a short name, the element is an option value (llr_8_parse.22)
   procedure Test_Hash_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-#");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -#");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-#", "Hash is not an option");
   end Test_Hash_Option;

   --  Test -!: not a short name, the element is an option value (llr_8_parse.22)
   procedure Test_Exclamation_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-!");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -!");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-!", "Exclamation mark is not an option");
   end Test_Exclamation_Option;

   --  Test -=: not a short name, the element is an option value (llr_8_parse.22)
   procedure Test_Equals_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-=");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -=");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-=", "Equals sign is not an option");
   end Test_Equals_Option;

   --  Test combined special chars (-?@+): not short names, one option value
   procedure Test_Combined_Special_Chars (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-?@+");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -?@+");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-?@+", "Special characters are not options");
   end Test_Combined_Special_Chars;

   --  Test -@files.txt with a declared 'f': '@' is not a short name, the element is an option value
   procedure Test_Special_Char_With_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      Defs   : constant Lexer_Option_Def_Array := [1 => (Short_Name => 'f', Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, "-@files.txt");
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-@files.txt", "Not an option");
   end Test_Special_Char_With_Value;

   ---------------------------------------------------------------------------
   --  Unicode Short Names (llr_8_parse.22)
   ---------------------------------------------------------------------------

   --  U+00E9 as UTF-8 octets, with no non-ASCII character in the source.
   E_Acute         : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
   --  U+0660 ARABIC-INDIC DIGIT ZERO (Nd), U+0301 COMBINING ACUTE ACCENT (Mn)
   Arabic_Zero     : constant String := [Character'Val (16#D9#), Character'Val (16#A0#)];
   Combining_Acute : constant String := [Character'Val (16#CC#), Character'Val (16#81#)];

   procedure Test_Unicode_Short_Name (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-" & E_Acute);
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -U+00E9");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, E_Acute, "A letter outside ASCII is a short name");
   end Test_Unicode_Short_Name;

   procedure Test_Unicode_Short_Name_Attached_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (10);
      Defs   : constant Lexer_Option_Def_Array :=
        [1 => (Short_Name => Wide_Wide_Character'Val (16#E9#), Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 ("-" & E_Acute & "=x"));
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, E_Acute, "The declared U+00E9 option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "x", "The value after '=' is x");
   end Test_Unicode_Short_Name_Attached_Value;

   procedure Test_Unicode_Short_Name_Cluster (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-a" & E_Acute & "b");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Three options");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "First option");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, E_Acute, "Second option, two octets wide");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "b", "Third option");
   end Test_Unicode_Short_Name_Cluster;

   procedure Test_Non_ASCII_Decimal_Digit_Is_Short_Name (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-" & Arabic_Zero);
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, Arabic_Zero, "A decimal digit (Nd) is a short name");
   end Test_Non_ASCII_Decimal_Digit_Is_Short_Name;

   procedure Test_Combining_Mark_Is_Not_Short_Name (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-" & Combining_Acute);
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      Assert_Token_Count (Result.Tokens, 1, "Single token");
      Assert_Token
        (Result.Tokens, 1, Tok.Option_Value, "-" & Combining_Acute, "A nonspacing mark (Mn) is not a short name");
   end Test_Combining_Mark_Is_Not_Short_Name;

   ---------------------------------------------------------------------------
   --  Regression Tests - Alphanumeric Options Still Work
   ---------------------------------------------------------------------------

   --  Verify -a (lowercase letter) still works
   procedure Test_Regression_Lowercase_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-a");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -a");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Lowercase a");
   end Test_Regression_Lowercase_Option;

   --  Verify -Z (uppercase letter) still works
   procedure Test_Regression_Uppercase_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-Z");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -Z");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "Z", "Uppercase Z");
   end Test_Regression_Uppercase_Option;

   --  Verify -9 (digit) still works per POSIX
   procedure Test_Regression_Digit_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-9");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -9");
      Assert_Token_Count (Result.Tokens, 1, "Single option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "9", "Digit 9");
   end Test_Regression_Digit_Option;

   --  Verify mixed alphanumeric and special (-v?h) works
   procedure Test_Regression_Mixed_Options (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-v1h");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for -v1h");
      Assert_Token_Count (Result.Tokens, 3, "Three combined options");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "v", "Verbose");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "1", "Digit");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "h", "Also help");
   end Test_Regression_Mixed_Options;

   ---------------------------------------------------------------------------
   --  Prohibited Characters Tests
   ---------------------------------------------------------------------------

   --  Test that -- is NOT a short option (it's delimiter)
   procedure Test_Double_Dash_Not_Short_Option (T : in out Lexer_Test) is
      --@covers none: lexes a lone '--' only; llr_8_parse.8 is about the tokens after it (none here)
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("--");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed for --");
      Assert_Token_Count (Result.Tokens, 1, "Single delimiter token");
      Assert_Token (Result.Tokens, 1, Tok.Delimiter, "--", "Delimiter not option");
   end Test_Double_Dash_Not_Short_Option;

   --  Test -; (semicolon - prohibited per POSIX)
   procedure Test_Semicolon_Not_Valid (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-;");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      --  -; should be treated as option value, not short option
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-;", "Not a valid option");
   end Test_Semicolon_Not_Valid;

   --  Test -: (colon - prohibited per POSIX)
   procedure Test_Colon_Not_Valid (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Tokenize_Result := Tokenize ("-:");
   begin
      Assert (Is_Success (Result), "Tokenization should succeed");
      --  -: should be treated as option value, not short option
      Assert_Token (Result.Tokens, 1, Tok.Option_Value, "-:", "Not a valid option");
   end Test_Colon_Not_Valid;

   ---------------------------------------------------------------------------
   --  Capacity (W1-RA, llr_8_parse.50)
   ---------------------------------------------------------------------------

   procedure Test_Capacity_Overflow_Is_Error (T : in out Lexer_Test) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      Arg_Count : constant Natural := Tok.Max_Tokens + 1;
      Args      : SV.Vector := SV.Empty_Vector (SV.Capacity_Range (Arg_Count));
      Result    : Tokenize_Result;
   begin
      for I in 1 .. Arg_Count loop
         SV.Append (Args, "a");
      end loop;
      Result := Tokenize_Args (Args);
      Assert (not Is_Success (Result), "a stream past Max_Tokens must be a checked error");
      Assert (Result.Status = Status_Error, "the status must be Status_Error");
      Assert (Is_Error (Result), "Is_Error agrees with the error variant");
      Assert
        (Index (To_String_Type (Aclida.CLI.Parsing.Get_Message (Error_Of (Result))), To_String_Type ("limit")) > 0,
         "the diagnostic must name the exceeded limit; got '"
         & Aclida.CLI.Parsing.Get_Message (Error_Of (Result))
         & "'");
   end Test_Capacity_Overflow_Is_Error;

   procedure Test_Short_Cluster_No_Exception (T : in out Lexer_Test) is
      --@covers none: a 60-char cluster stays under Max_Tokens; llr_8_parse.50's overflow is not reached
      pragma Unreferenced (T);
      Cluster_Len : constant := 60;
      Cluster     : String (1 .. Cluster_Len);
      Defs        : Lexer_Option_Def_Array (1 .. Cluster_Len);
      Args        : SV.Vector := SV.Empty_Vector (SV.Capacity_Range (1));
      Result      : Tokenize_Result;
   begin
      for I in 1 .. Cluster_Len loop
         declare
            C : Character;
         begin
            if I <= 26 then
               C := Character'Val (Character'Pos ('a') + I - 1);
            elsif I <= 52 then
               C := Character'Val (Character'Pos ('A') + I - 27);
            else
               C := Character'Val (Character'Pos ('0') + I - 53);
            end if;
            Cluster (I) := C;
            Defs (I) := (Short_Name => Wide_Wide_Character'Val (Character'Pos (C)), Requires_Value => False);
         end;
      end loop;
      SV.Append (Args, Utf8 (String'("-") & Cluster));
      Result := Tokenize_Args_With_Options (Args, Defs);
      Assert (Is_Success (Result), "a 60-char cluster must tokenize cleanly, no exception");
      Assert (Natural (Tok.Length (Result.Tokens)) = Cluster_Len + 1, "60 option tokens plus the sentinel");
   end Test_Short_Cluster_No_Exception;

   ---------------------------------------------------------------------------
   --  '=' is no short option (W1-RB B6, llr_8_parse.22)
   ---------------------------------------------------------------------------

   --  '=' is not a short name: with definitions it separates the value, and a value-taking option keeps
   --  its separator role (llr_8_parse.22).
   procedure Test_Leveled_Equals_Is_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Flag_Defs  : constant Leveled_Option_Def_Array :=
        [1 => (Def => (Short_Name => 'f', Requires_Value => False), Level => 0, Inherited => True)];
      Val_Defs   : constant Leveled_Option_Def_Array :=
        [1 => (Def => (Short_Name => 'o', Requires_Value => True), Level => 0, Inherited => True)];
      Equals_Arg : SV.Vector := SV.Empty_Vector (10);
      Value_Arg  : SV.Vector := SV.Empty_Vector (10);
      Eq_Result  : Tokenize_Result;
      Val_Result : Tokenize_Result;
   begin
      SV.Append_String (Equals_Arg, "-=");
      Eq_Result := Tokenize_Args_Leveled (Equals_Arg, Flag_Defs, Zero_Levels (Equals_Arg));
      Assert (Is_Success (Eq_Result), "B6: -= tokenizes");
      Assert_Token_Count (Eq_Result.Tokens, 1, "B6: -= is one token");
      Assert_Token (Eq_Result.Tokens, 1, Tok.Option_Value, "", "B6: '=' is no short option, the value is empty");

      SV.Append_String (Value_Arg, "-o=val");
      Val_Result := Tokenize_Args_Leveled (Value_Arg, Val_Defs, Zero_Levels (Value_Arg));
      Assert (Is_Success (Val_Result), "B6: -o=val tokenizes");
      Assert_Token_Count (Val_Result.Tokens, 2, "B6: option and value");
      Assert_Token (Val_Result.Tokens, 1, Tok.Short_Option, "o", "B6: option o");
      Assert_Token (Val_Result.Tokens, 2, Tok.Option_Value, "val", "B6: separator role kept for a value option");
   end Test_Leveled_Equals_Is_Option;

   ---------------------------------------------------------------------------
   --  Quoted fragments and explicit empty words (W1-RB B7/T4,
   --  llr_8_parse.1, llr_8_parse.48)
   ---------------------------------------------------------------------------

   --  An explicitly quoted empty word is an Argument token, not dropped,
   --  also after --; unquoted whitespace still separates without producing
   --  empty words.
   procedure Test_Quoted_Empty_Word_Is_Argument (T : in out Lexer_Test) is
      --@covers llr_8_parse.48
      pragma Unreferenced (T);
      Between : constant Tokenize_Result := Tokenize ("a " & '"' & '"' & " b");
      Operand : constant Tokenize_Result := Tokenize ("-- " & '"' & '"');
      Spaced  : constant Tokenize_Result := Tokenize ("a  b");
   begin
      Assert (Is_Success (Between), "B7: a '' b tokenizes");
      Assert_Token_Count (Between.Tokens, 3, "B7: the empty quoted word is kept");
      Assert_Token (Between.Tokens, 1, Tok.Argument, "a", "B7: first argument");
      Assert_Token (Between.Tokens, 2, Tok.Argument, "", "B7: explicit empty quoted word");
      Assert_Token (Between.Tokens, 3, Tok.Argument, "b", "B7: third argument");

      Assert (Is_Success (Operand), "B7: -- '' tokenizes");
      Assert_Token_Count (Operand.Tokens, 2, "B7: delimiter and empty operand");
      Assert_Token (Operand.Tokens, 1, Tok.Delimiter, "--", "B7: delimiter");
      Assert_Token (Operand.Tokens, 2, Tok.Argument, "", "B7: empty operand after --");

      Assert (Is_Success (Spaced), "B7: two spaces do not make an empty word");
      Assert_Token_Count (Spaced.Tokens, 2, "B7: two spaces give two arguments");
   end Test_Quoted_Empty_Word_Is_Argument;

   --  Quote transitions happen anywhere in a word; the word continues past a
   --  closing quote until unquoted whitespace or end of input.
   procedure Test_Quoted_Fragment_In_Word (T : in out Lexer_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Prefixed     : constant Tokenize_Result := Tokenize ('"' & "a" & '"' & "b");
      Infixed      : constant Tokenize_Result := Tokenize ("a" & '"' & "b c" & '"');
      Attached     : constant Tokenize_Result := Tokenize ("--opt=" & '"' & "a b" & '"');
      Unterminated : constant Tokenize_Result := Tokenize ('"' & "abc");
   begin
      Assert (Is_Success (Prefixed), "T4: quoted prefix tokenizes");
      Assert_Token_Count (Prefixed.Tokens, 1, "T4: quoted prefix stays one word");
      Assert_Token (Prefixed.Tokens, 1, Tok.Argument, "ab", "T4: quote transitions inside a word");

      Assert (Is_Success (Infixed), "T4: quoted infix tokenizes");
      Assert_Token_Count (Infixed.Tokens, 1, "T4: quoted infix stays one word");
      Assert_Token (Infixed.Tokens, 1, Tok.Argument, "ab c", "T4: unquoted then quoted fragment");

      Assert (Is_Success (Attached), "T4: --opt quoted value tokenizes");
      Assert_Token_Count (Attached.Tokens, 2, "T4: option and quoted value");
      Assert_Token (Attached.Tokens, 1, Tok.Long_Option, "opt", "T4: option opt");
      Assert_Token (Attached.Tokens, 2, Tok.Option_Value, "a b", "T4: quoted attached value");

      --  Unterminated quote: the existing behavior (consume to end of input)
      --  is kept; stated in the W1-RB report.
      Assert (Is_Success (Unterminated), "T4: unterminated quote still succeeds");
      Assert_Token (Unterminated.Tokens, 1, Tok.Argument, "abc", "T4: unterminated quote keeps the text");
   end Test_Quoted_Fragment_In_Word;

   ---------------------------------------------------------------------------
   --  Code-point location vectors O1 to O4 (KI-046 study, section 7.6, Table V).
   --  Source_Loc is in code points on every back end; a multibyte value must
   --  not shift the offsets of the tokens after it.
   ---------------------------------------------------------------------------

   --  The UTF-8 bytes of the argv element, decoded once (portable).
   function Argv (Bytes : String) return String_Type is
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (Bytes);
   begin
      Assert (Is_Ok (Decoded), "Test fixture UTF-8 must decode without error");
      return Get_Value (Decoded);
   end Argv;

   --  Assert the code-point range of token Index.
   procedure Assert_Loc (Tokens : Tok.Token_Vector; Index : Positive; Arg, First, Last : Positive; Message : String) is
      Loc : constant Aclida.CLI.Parsing.Source_Loc := Tok.Element (Tokens, Index).Loc;
   begin
      Assert (Natural (Tok.Length (Tokens)) >= Index, Message & String'(": token index out of range"));
      Assert
        (Loc = (Arg => Arg, First => First, Last => Last),
         Message
         & String'(": expected code points")
         & Positive'Image (First)
         & String'(" ..")
         & Positive'Image (Last)
         & String'(" but got")
         & Natural'Image (Loc.First)
         & String'(" ..")
         & Natural'Image (Loc.Last));
   end Assert_Loc;

   --  O1: "--include=" + e-acute (2 bytes) + euro (3) + grinning face (4).
   procedure Test_Location_Vector_O1 (T : in out Lexer_Test) is
      --@covers none: code-point location of a multibyte attached value (KI-046 O1)
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute_Euro_Emoji : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Args              : Vector := Empty_Vector (4);
      Result            : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("--include=" & Eacute_Euro_Emoji)));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "O1: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 1, 9, "O1: name token");
      Assert_Loc (Result.Tokens, 2, 1, 11, 13, "O1: value token");
   end Test_Location_Vector_O1;

   --  O2: "--include=a" + U+FFFD (what ingress stores for an invalid byte) + "b".
   procedure Test_Location_Vector_O2 (T : in out Lexer_Test) is
      --@covers none: code-point location after a replacement character (KI-046 O2)
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
      Args        : Vector := Empty_Vector (4);
      Result      : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("--include=a" & Replacement & "b")));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "O2: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 1, 9, "O2: name token");
      Assert_Loc (Result.Tokens, 2, 1, 11, 13, "O2: value token");
   end Test_Location_Vector_O2;

   --  O3: "--" + e-acute + "=x": the name token spans the multibyte name.
   procedure Test_Location_Vector_O3 (T : in out Lexer_Test) is
      --@covers none: code-point location after a multibyte long name (KI-046 O3)
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Args   : Vector := Empty_Vector (4);
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("--" & Eacute & "=x")));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "O3: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 1, 3, "O3: name token");
      Assert_Loc (Result.Tokens, 2, 1, 5, 5, "O3: value token");
   end Test_Location_Vector_O3;

   --  O4: "-o=" + e-acute + euro + grinning face: a short option with an
   --  attached value that starts after the '=' sign.
   procedure Test_Location_Vector_O4 (T : in out Lexer_Test) is
      --@covers none: code-point location of a short option's multibyte value (KI-046 O4)
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute_Euro_Emoji : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Args              : Vector := Empty_Vector (4);
      Result            : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("-o=" & Eacute_Euro_Emoji)));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "O4: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 2, 2, "O4: short option token");
      Assert_Loc (Result.Tokens, 2, 1, 4, 6, "O4: value token");
   end Test_Location_Vector_O4;

   --  S2c: a short flag followed by '=' and a multibyte value. The lexer reads
   --  the '=' at its octet index (3 here) while Source_Loc keeps counting code
   --  points: the value starts at code point 4.
   procedure Test_Location_Short_Flag_Multibyte_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Args   : Vector := Empty_Vector (2);
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("-v=" & Eacute)));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "S2c short: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 2, 2, "S2c short: flag token");
      Assert_Loc (Result.Tokens, 2, 1, 4, 4, "S2c short: value after '=' at code point 4");
      Assert (Tok.Get_Value (Tok.Element (Result.Tokens, 2)) = Eacute, "S2c short: value octets exact");
   end Test_Location_Short_Flag_Multibyte_Value;

   --  S4-C r1: the declaration-aware path on a multibyte cluster "-a", e-acute, "b" with the three
   --  names declared as flags: three short options, each one code point wide, the two after the
   --  two-octet name located by code point, not by octet.
   procedure Test_Declared_Unicode_Short_Name_Cluster (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Args   : Vector := Empty_Vector (2);
      Defs   : constant Lexer_Option_Def_Array :=
        [1 => (Short_Name => 'a', Requires_Value => False),
         2 => (Short_Name => Wide_Wide_Character'Val (16#E9#), Requires_Value => False),
         3 => (Short_Name => 'b', Requires_Value => False)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("-a" & Eacute & "b")));
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Declared cluster: Tokenize_Args_With_Options should succeed");
      Assert_Token_Count (Result.Tokens, 3, "Declared cluster: three options");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Declared cluster: first option");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, Eacute, "Declared cluster: second option, two octets wide");
      Assert_Token (Result.Tokens, 3, Tok.Short_Option, "b", "Declared cluster: third option");
      Assert_Loc (Result.Tokens, 1, 1, 2, 2, "Declared cluster: a");
      Assert_Loc (Result.Tokens, 2, 1, 3, 3, "Declared cluster: e-acute at code point 3");
      Assert_Loc (Result.Tokens, 3, 1, 4, 4, "Declared cluster: b at code point 4 (octet 5)");
   end Test_Declared_Unicode_Short_Name_Cluster;

   --  S4-C r1: a declared multibyte option that takes a value, the value attached with no '=':
   --  "-", e-acute, "val".  The value starts at code point 3, after the two-octet name.
   procedure Test_Declared_Unicode_Short_Name_Attached_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Args   : Vector := Empty_Vector (2);
      Defs   : constant Lexer_Option_Def_Array :=
        [1 => (Short_Name => Wide_Wide_Character'Val (16#E9#), Requires_Value => True)];
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("-" & Eacute & "val")));
      Result := Tokenize_Args_With_Options (Args, Defs);

      Assert (Is_Success (Result), "Attached value: Tokenize_Args_With_Options should succeed");
      Assert_Token_Count (Result.Tokens, 2, "Attached value: option and value");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, Eacute, "Attached value: the declared e-acute option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "val", "Attached value: the rest of the cluster");
      Assert_Loc (Result.Tokens, 1, 1, 2, 2, "Attached value: option");
      Assert_Loc (Result.Tokens, 2, 1, 3, 5, "Attached value: val at code points 3 .. 5");
   end Test_Declared_Unicode_Short_Name_Attached_Value;

   --  S2c: a multibyte long name and a multibyte value: the name spans code
   --  points 1 .. 6 of "--café=x", and the value 値 sits at code point 8.
   procedure Test_Location_Long_Multibyte_Name_And_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute       : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Cjk          : constant String := Character'Val (16#E5#) & Character'Val (16#80#) & Character'Val (16#A4#);
      Name_Args    : Vector := Empty_Vector (2);
      Value_Args   : Vector := Empty_Vector (2);
      Name_Result  : Tokenize_Result;
      Value_Result : Tokenize_Result;
   begin
      Append_String (Name_Args, Utf8 (Argv ("--caf" & Eacute & "=x")));
      Name_Result := Tokenize_Args (Name_Args);
      Assert (Is_Success (Name_Result), "S2c long: multibyte name should succeed");
      Assert_Loc (Name_Result.Tokens, 1, 1, 1, 6, "S2c long: multibyte name token");
      Assert_Loc (Name_Result.Tokens, 2, 1, 8, 8, "S2c long: value after multibyte name");

      Append_String (Value_Args, Utf8 (Argv ("--name=" & Cjk)));
      Value_Result := Tokenize_Args (Value_Args);
      Assert (Is_Success (Value_Result), "S2c long: multibyte value should succeed");
      Assert_Loc (Value_Result.Tokens, 1, 1, 1, 6, "S2c long: ASCII name token");
      Assert_Loc (Value_Result.Tokens, 2, 1, 8, 8, "S2c long: multibyte value token");
      Assert (Tok.Get_Value (Tok.Element (Value_Result.Tokens, 2)) = Cjk, "S2c long: value octets exact");
   end Test_Location_Long_Multibyte_Name_And_Value;

   --  S2c: an empty attached value ("--name=") keeps its '=' location; the
   --  value token carries the empty text.
   procedure Test_Location_Empty_Attached_Value (T : in out Lexer_Test) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Args   : Vector := Empty_Vector (2);
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv ("--name=")));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "S2c empty: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 1, 1, 1, 6, "S2c empty: name token");
      Assert_Loc (Result.Tokens, 2, 1, 7, 7, "S2c empty: empty value sits on the '='");
      Assert (Tok.Get_Value (Tok.Element (Result.Tokens, 2)) = "", "S2c empty: value is empty");
   end Test_Location_Empty_Attached_Value;

   --  S2c: a multibyte positional argument before an option: the option's
   --  locations are counted in its own argument and are not shifted by the
   --  octets of the positional.
   procedure Test_Location_Multibyte_Positional_Before_Option (T : in out Lexer_Test) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
      use Aclida.Containers.String_Vectors;
      Eacute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Cjk    : constant String := Character'Val (16#E5#) & Character'Val (16#80#) & Character'Val (16#A4#);
      Args   : Vector := Empty_Vector (4);
      Result : Tokenize_Result;
   begin
      Append_String (Args, Utf8 (Argv (Eacute & Eacute)));
      Append_String (Args, Utf8 (Argv ("--name=" & Cjk)));
      Result := Tokenize_Args (Args);
      Assert (Is_Success (Result), "S2c positional-before-option: Tokenize_Args should succeed");
      Assert_Loc (Result.Tokens, 2, 2, 1, 6, "S2c positional-before-option: option name in arg 2");
      Assert_Loc (Result.Tokens, 3, 2, 8, 8, "S2c positional-before-option: value in arg 2");
   end Test_Location_Multibyte_Positional_Before_Option;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Lexer_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Positional argument tests
      Result.Add_Test (Caller.Create ("Test_Single_Positional_Argument", Test_Single_Positional_Argument'Access));
      Result.Add_Test (Caller.Create ("Test_Short_Option_Non_ASCII_Text", Test_Short_Option_Non_ASCII_Text'Access));
      Result.Add_Test (Caller.Create ("Test_Multiple_Positional_Arguments", Test_Multiple_Positional_Arguments'Access));
      Result.Add_Test (Caller.Create ("Test_Positional_With_Special_Chars", Test_Positional_With_Special_Chars'Access));

      --  Short option tests
      Result.Add_Test (Caller.Create ("Test_Single_Short_Option", Test_Single_Short_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Multiple_Short_Options", Test_Multiple_Short_Options'Access));
      Result.Add_Test (Caller.Create ("Test_Combined_Short_Options", Test_Combined_Short_Options'Access));
      Result.Add_Test (Caller.Create ("Test_Short_Option_Cluster_Digits", Test_Short_Option_Cluster_Digits'Access));
      Result.Add_Test
        (Caller.Create ("Test_Short_Option_With_Equals_Value", Test_Short_Option_With_Equals_Value'Access));

      --  Long option tests
      Result.Add_Test (Caller.Create ("Test_Single_Long_Option", Test_Single_Long_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Long_Option_With_Equals_Value", Test_Long_Option_With_Equals_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Long_Option_With_Empty_Value", Test_Long_Option_With_Empty_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Multiple_Long_Options", Test_Multiple_Long_Options'Access));

      --  Mixed tests
      Result.Add_Test (Caller.Create ("Test_Options_With_Positional_Args", Test_Options_With_Positional_Args'Access));
      Result.Add_Test (Caller.Create ("Test_Complex_Command_Line", Test_Complex_Command_Line'Access));

      --  Delimiter and stdio tests
      Result.Add_Test (Caller.Create ("Test_Delimiter_Forces_Positional", Test_Delimiter_Forces_Positional'Access));
      Result.Add_Test (Caller.Create ("Test_Stdio_Marker", Test_Stdio_Marker'Access));
      Result.Add_Test (Caller.Create ("Test_Options_After_Delimiter", Test_Options_After_Delimiter'Access));

      --  Variadic separator tests
      Result.Add_Test (Caller.Create ("Test_Variadic_Separator_Simple", Test_Variadic_Separator_Simple'Access));
      Result.Add_Test (Caller.Create ("Test_Variadic_Separator_With_Args", Test_Variadic_Separator_With_Args'Access));
      Result.Add_Test
        (Caller.Create ("Test_Variadic_Separator_With_Options", Test_Variadic_Separator_With_Options'Access));
      Result.Add_Test (Caller.Create ("Test_Variadic_Separator_Multiple", Test_Variadic_Separator_Multiple'Access));
      Result.Add_Test (Caller.Create ("Test_Variadic_Separator_At_End", Test_Variadic_Separator_At_End'Access));
      Result.Add_Test
        (Caller.Create
           ("Test_Variadic_Separator_Does_Not_Force_Positional",
            Test_Variadic_Separator_Does_Not_Force_Positional'Access));

      --  Quoted string tests
      Result.Add_Test (Caller.Create ("Test_Double_Quoted_Argument", Test_Double_Quoted_Argument'Access));
      Result.Add_Test (Caller.Create ("Test_Single_Quoted_Argument", Test_Single_Quoted_Argument'Access));
      Result.Add_Test (Caller.Create ("Test_Quoted_With_Spaces", Test_Quoted_With_Spaces'Access));
      Result.Add_Test (Caller.Create ("Test_Escaped_Characters", Test_Escaped_Characters'Access));

      --  Edge case tests
      Result.Add_Test (Caller.Create ("Test_Empty_Input", Test_Empty_Input'Access));
      Result.Add_Test (Caller.Create ("Test_Whitespace_Only", Test_Whitespace_Only'Access));
      Result.Add_Test (Caller.Create ("Test_Multiple_Spaces", Test_Multiple_Spaces'Access));
      Result.Add_Test (Caller.Create ("Test_Long_Option_With_Hyphens", Test_Long_Option_With_Hyphens'Access));
      Result.Add_Test (Caller.Create ("Test_Long_Option_With_Underscores", Test_Long_Option_With_Underscores'Access));
      Result.Add_Test (Caller.Create ("Test_Long_Option_Non_ASCII_Letter", Test_Long_Option_Non_ASCII_Letter'Access));

      --  Tokenize_Args tests
      Result.Add_Test (Caller.Create ("Test_Tokenize_Args", Test_Tokenize_Args'Access));
      Result.Add_Test (Caller.Create ("Test_Tokenize_Args_Non_ASCII", Test_Tokenize_Args_Non_ASCII'Access));

      --  Explicit empty values and short-option '=' (FUNC-PARSE-030)
      Result.Add_Test
        (Caller.Create ("030: empty argv element is an Argument token", Test_Leveled_Empty_Element_Is_Argument'Access));
      Result.Add_Test
        (Caller.Create
           ("030: -m= / -o=value / -cnever strip one '='", Test_Leveled_Short_Option_Equals_Stripped'Access));
      Result.Add_Test
        (Caller.Create
           ("029: -vc leaves the next element an Argument", Test_Leveled_Short_Option_Last_In_Cluster'Access));
      Result.Add_Test
        (Caller.Create
           ("T3-7: Levels must give one level per argv element", Test_Leveled_Levels_Must_Match_Argv'Access));

      --  POSIX Option-Aware Tokenization tests (Guideline 5)
      Result.Add_Test (Caller.Create ("Test_Option_Aware_Numeric_Value", Test_Option_Aware_Numeric_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Option_Aware_Letter_Value", Test_Option_Aware_Letter_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Option_Aware_Flag_Then_Option", Test_Option_Aware_Flag_Then_Option'Access));
      Result.Add_Test
        (Caller.Create ("Test_Option_Aware_Multi_Flag_Then_Option", Test_Option_Aware_Multi_Flag_Then_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Option_Aware_All_Flags", Test_Option_Aware_All_Flags'Access));
      Result.Add_Test (Caller.Create ("Test_Option_Aware_Missing_Value", Test_Option_Aware_Missing_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Option_Aware_No_Defs_Fallback", Test_Option_Aware_No_Defs_Fallback'Access));

      --  POSIX Special Character Short Option tests
      Result.Add_Test (Caller.Create ("Test_Question_Mark_Option", Test_Question_Mark_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Question_Mark_Combined", Test_Question_Mark_Combined'Access));
      Result.Add_Test (Caller.Create ("Test_Question_Mark_With_Defs", Test_Question_Mark_With_Defs'Access));
      Result.Add_Test (Caller.Create ("Test_At_Sign_Option", Test_At_Sign_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Plus_Option", Test_Plus_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Hash_Option", Test_Hash_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Exclamation_Option", Test_Exclamation_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Equals_Option", Test_Equals_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Combined_Special_Chars", Test_Combined_Special_Chars'Access));
      Result.Add_Test (Caller.Create ("Test_Special_Char_With_Value", Test_Special_Char_With_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Unicode_Short_Name", Test_Unicode_Short_Name'Access));
      Result.Add_Test
        (Caller.Create ("Test_Unicode_Short_Name_Attached_Value", Test_Unicode_Short_Name_Attached_Value'Access));
      Result.Add_Test (Caller.Create ("Test_Unicode_Short_Name_Cluster", Test_Unicode_Short_Name_Cluster'Access));
      Result.Add_Test
        (Caller.Create
           ("Test_Non_ASCII_Decimal_Digit_Is_Short_Name", Test_Non_ASCII_Decimal_Digit_Is_Short_Name'Access));
      Result.Add_Test
        (Caller.Create ("Test_Combining_Mark_Is_Not_Short_Name", Test_Combining_Mark_Is_Not_Short_Name'Access));

      --  Regression tests for alphanumeric options
      Result.Add_Test (Caller.Create ("Test_Regression_Lowercase_Option", Test_Regression_Lowercase_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Regression_Uppercase_Option", Test_Regression_Uppercase_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Regression_Digit_Option", Test_Regression_Digit_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Regression_Mixed_Options", Test_Regression_Mixed_Options'Access));

      --  Prohibited character tests
      Result.Add_Test (Caller.Create ("Test_Double_Dash_Not_Short_Option", Test_Double_Dash_Not_Short_Option'Access));
      Result.Add_Test (Caller.Create ("Test_Semicolon_Not_Valid", Test_Semicolon_Not_Valid'Access));
      Result.Add_Test (Caller.Create ("Test_Colon_Not_Valid", Test_Colon_Not_Valid'Access));

      --  Capacity (W1-RA, llr_8_parse.50)
      Result.Add_Test
        (Caller.Create ("050: past Max_Tokens is a checked lexer error", Test_Capacity_Overflow_Is_Error'Access));
      Result.Add_Test
        (Caller.Create ("050: 60-char short cluster tokenizes cleanly", Test_Short_Cluster_No_Exception'Access));

      --  Declared '=' and quoted fragments (W1-RB B6/B7/T4)
      Result.Add_Test
        (Caller.Create
           ("022: '=' is no short option, the separator role is kept", Test_Leveled_Equals_Is_Option'Access));
      Result.Add_Test
        (Caller.Create ("030: an explicit empty quoted word is kept", Test_Quoted_Empty_Word_Is_Argument'Access));
      Result.Add_Test (Caller.Create ("001: quote transitions inside a word", Test_Quoted_Fragment_In_Word'Access));

      --  KI-046 L3/L4: code-point location vectors O1 to O4 (study section 7.6)
      Result.Add_Test (Caller.Create ("O1: multibyte attached value locations", Test_Location_Vector_O1'Access));
      Result.Add_Test (Caller.Create ("O2: replacement character locations", Test_Location_Vector_O2'Access));
      Result.Add_Test (Caller.Create ("O3: multibyte long name locations", Test_Location_Vector_O3'Access));
      Result.Add_Test (Caller.Create ("O4: short option multibyte value locations", Test_Location_Vector_O4'Access));
      Result.Add_Test
        (Caller.Create
           ("S2c: short flag with multibyte value after '=' location",
            Test_Location_Short_Flag_Multibyte_Value'Access));
      Result.Add_Test
        (Caller.Create
           ("S4-C: declared Unicode short-name cluster and locations",
            Test_Declared_Unicode_Short_Name_Cluster'Access));
      Result.Add_Test
        (Caller.Create
           ("S4-C: declared Unicode short name with attached value",
            Test_Declared_Unicode_Short_Name_Attached_Value'Access));
      Result.Add_Test
        (Caller.Create
           ("S2c: long multibyte name and value locations", Test_Location_Long_Multibyte_Name_And_Value'Access));
      Result.Add_Test (Caller.Create ("S2c: empty attached value location", Test_Location_Empty_Attached_Value'Access));
      Result.Add_Test
        (Caller.Create
           ("S2c: multibyte positional before option", Test_Location_Multibyte_Positional_Before_Option'Access));

      return Result;
   end Suite;

end Aclida_CLI_Parsing_Lexer_Tests;
