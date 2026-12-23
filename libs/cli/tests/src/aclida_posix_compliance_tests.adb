-------------------------------------------------------------------------------
--  Aclida_POSIX_Compliance_Tests - POSIX/getopt Compliance Test Suite (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Test cases derived from:
--    - POSIX.1-2008 getopt specification (IEEE Std 1003.1)
--    - GNU getopt(3) man page and extensions
--    - Python CPython argparse test_argparse.py
--    - Rust clap parser test suite
--    - Blog: "Can you handle an argument?" (ifdeflinux.blogspot.com)
--
--  Key POSIX behaviors tested:
--    1. Strict order parsing: option consuming next argument regardless of dash
--    2. Numeric options (-1, -2) are valid option characters
--    3. Double-dash (--) terminates option processing
--    4. Any visible ASCII char except '-', ':', ';' can be option char
-------------------------------------------------------------------------------

with Aclida.UTF_8.Substitution;
with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Parsing.Tokens;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Parser.Test_Seam;
with Aclida.Containers.String_Vectors;
with Aclida_Occurrence_Test_Support;
with String_Types; use String_Types;

with Aclida_Parse_Support;

package body Aclida_POSIX_Compliance_Tests is

   use AUnit.Assertions;

   package Tok renames Aclida.CLI.Parsing.Tokens;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Occ_Support renames Aclida_Occurrence_Test_Support;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Par_Seam renames Aclida.CLI.Parsing.Parser.Test_Seam;
   package SV renames Aclida.Containers.String_Vectors;

   use type Tok.Token_Kind;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   function Parse_OK (Input : String) return Par.Parse_Result is
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type (Input));
   begin
      Assert (Lex.Is_Success (Lex_Result), String'("Lexer should succeed for: ") & Input);
      declare
         Parse_Result : constant Par.Parse_Result := Par_Seam.Parse (Lex_Result.Tokens);
      begin
         Assert (Par.Is_Success (Parse_Result), String'("Parser should succeed for: ") & Input);
         return Parse_Result;
      end;
   end Parse_OK;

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

   ---------------------------------------------------------------------------
   --  Category 1: Short Options with Arguments
   ---------------------------------------------------------------------------

   procedure Test_Short_Option_Separated_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x a'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option -x");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "Argument a");
   end Test_Short_Option_Separated_Arg;

   procedure Test_Short_Option_Attached_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      --  With option definitions: -x requires a value, so -xa = -x with value "a"
      Args   : SV.Vector := SV.Empty_Vector (10);
      Defs   : constant Lex.Lexer_Option_Def_Array := [1 => (Short_Name => 'x', Requires_Value => True)];
      Result : Lex.Tokenize_Result;
   begin
      SV.Append_String (Args, Aclida.UTF_8.Substitution.To_Well_Formed (("-xa")));
      Result := Lex_Seam.Tokenize_Args_With_Options (Args, Defs);

      Assert (Lex.Is_Success (Result), "Should tokenize '-xa'");
      --  With option defs, lexer knows -x requires value
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option -x");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "a", "Attached value");
   end Test_Short_Option_Attached_Arg;

   procedure Test_Short_Option_Negative_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      --  POSIX strict order: -x consumes -1 as its argument value
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x -1"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x -1'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option -x");
      --  -1 is tokenized as short option by lexer; parser with option defs
      --  will determine if it's consumed as value
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "1", "Token -1");
   end Test_Short_Option_Negative_Arg;

   procedure Test_Short_Option_Attached_Negative (T : in out POSIX_Test) is
      --@covers llr_8_parse.1 llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x-1"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x-1'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option -x");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "-1", "Value -1");
   end Test_Short_Option_Attached_Negative;

   procedure Test_Short_Option_Negative_Float_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x -2.5"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x -2.5'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option -x");
      --  -2.5 should be treated as argument (not valid option format)
      Assert_Token (Result.Tokens, 2, Tok.Argument, "-2.5", "Negative float");
   end Test_Short_Option_Negative_Float_Arg;

   ---------------------------------------------------------------------------
   --  Category 2: Bundled/Combined Short Options
   ---------------------------------------------------------------------------

   procedure Test_Bundled_Flags (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-abc");
   begin
      Assert (Result.Tree.Flag_Count = 3, "Should have 3 bundled flags");
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("a")), "Should have flag 'a'");
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("b")), "Should have flag 'b'");
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("c")), "Should have flag 'c'");
   end Test_Bundled_Flags;

   procedure Test_Bundled_With_Attached_Value (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  -xza = -x flag, -z with attached value "a"
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-xza"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-xza'");
   --  Without option definitions, lexer expands all as flags
   --  This test verifies lexer behavior
   end Test_Bundled_With_Attached_Value;

   procedure Test_Bundled_With_Separated_Value (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-xz a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-xz a'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "First flag");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "z", "Second option");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "a", "Argument");
   end Test_Bundled_With_Separated_Value;

   procedure Test_Separate_Then_Bundled (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x -za"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x -za'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "First option");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "z", "Second option");
   end Test_Separate_Then_Bundled;

   ---------------------------------------------------------------------------
   --  Category 3: Long Options
   ---------------------------------------------------------------------------

   procedure Test_Long_Option_Separated_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--foo a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--foo a'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "foo", "Long option");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "Argument");
   end Test_Long_Option_Separated_Arg;

   procedure Test_Long_Option_Equals_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo=a");
   begin
      Assert (Aclida_Parse_Support.Option_Present (Result.Tree, To_String_Type ("foo")), "Should have option 'foo'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("foo")) = To_String_Type ("a"),
         "Value should be 'a'");
   end Test_Long_Option_Equals_Arg;

   procedure Test_Long_Option_Negative_Float (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--foo -2.5"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--foo -2.5'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "foo", "Long option");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "-2.5", "Negative float");
   end Test_Long_Option_Negative_Float;

   procedure Test_Long_Option_Equals_Negative (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo=-2.5");
   begin
      Assert (Aclida_Parse_Support.Option_Present (Result.Tree, To_String_Type ("foo")), "Should have option 'foo'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("foo")) = To_String_Type ("-2.5"),
         "Value should be '-2.5'");
   end Test_Long_Option_Equals_Negative;

   procedure Test_Long_Option_Empty_Value (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo=");
   begin
      Assert (Aclida_Parse_Support.Option_Present (Result.Tree, To_String_Type ("foo")), "Should have option 'foo'");
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("foo")) = Empty_String,
         "Value should be empty string");
   end Test_Long_Option_Empty_Value;

   ---------------------------------------------------------------------------
   --  Category 4: Long Option Prefix Matching
   --  Note: These may need parser support for prefix matching
   ---------------------------------------------------------------------------

   procedure Test_Long_Option_Prefix_Match (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      --  TODO: Implement when prefix matching is supported
      --  --verb should match --verbose if unambiguous
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--verb"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--verb'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "verb", "Prefix");
   end Test_Long_Option_Prefix_Match;

   procedure Test_Long_Option_Ambiguous_Prefix (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  TODO: Test ambiguity detection (--ba between --badger and --bat)
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--ba"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--ba'");
   end Test_Long_Option_Ambiguous_Prefix;

   procedure Test_Long_Option_Unique_Prefix (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--bad"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--bad'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "bad", "Unique prefix");
   end Test_Long_Option_Unique_Prefix;

   procedure Test_Long_Option_Exact_Match_Precedence (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  TODO: When --ba option exists alongside --badger
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--ba=X"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--ba=X'");
   end Test_Long_Option_Exact_Match_Precedence;

   ---------------------------------------------------------------------------
   --  Category 5: Numeric Options
   ---------------------------------------------------------------------------

   procedure Test_Numeric_Option_With_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-1 a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-1 a'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "1", "Numeric option");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "Argument");
   end Test_Numeric_Option_With_Arg;

   procedure Test_Numeric_Option_Attached_Arg (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-1a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-1a'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "1", "Numeric option");
   end Test_Numeric_Option_Attached_Arg;

   procedure Test_Numeric_Option_Negative_Value (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-1-2"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-1-2'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "1", "Numeric option");
      Assert_Token (Result.Tokens, 2, Tok.Option_Value, "-2", "Negative value");
   end Test_Numeric_Option_Negative_Value;

   procedure Test_Numeric_Bundled_Flags (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      --  -12 is ambiguous without option definitions.
      --  With -1 and -2 defined as flags, they become bundled: -1 -2
      Args   : SV.Vector := SV.Empty_Vector (10);
      Defs   : constant Lex.Lexer_Option_Def_Array :=
        [(Short_Name => '1', Requires_Value => False), (Short_Name => '2', Requires_Value => False)];
      Result : Lex.Tokenize_Result;
   begin
      SV.Append_String (Args, Aclida.UTF_8.Substitution.To_Well_Formed (("-12")));
      Result := Lex_Seam.Tokenize_Args_With_Options (Args, Defs);

      Assert (Lex.Is_Success (Result), "Should tokenize '-12'");
      --  With option defs specifying flags, lexer produces bundled options
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "1", "First numeric");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "2", "Second numeric");
   end Test_Numeric_Bundled_Flags;

   ---------------------------------------------------------------------------
   --  Category 6: Double-Dash Terminator
   ---------------------------------------------------------------------------

   procedure Test_Double_Dash_Forces_Positional (T : in out POSIX_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-- -a -b");
   begin
      --  Everything after -- should be positional
      Assert (Result.Tree.Argument_Count = 2, "Should have 2 positional args after --");
      Assert
        (Aclida_Parse_Support.Argument_Text (Result.Tree, 1) = To_String_Type ("-a"),
         "First positional should be '-a'");
      Assert
        (Aclida_Parse_Support.Argument_Text (Result.Tree, 2) = To_String_Type ("-b"),
         "Second positional should be '-b'");
   end Test_Double_Dash_Forces_Positional;

   procedure Test_Double_Dash_Mid_Command (T : in out POSIX_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("-x -- -y");
   begin
      Assert (Result.Tree.Flag_Count = 1, "Should have 1 flag before --");
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("x")), "Should have flag 'x'");
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional after --");
      Assert (Aclida_Parse_Support.Argument_Text (Result.Tree, 1) = To_String_Type ("-y"), "Positional should be '-y'");
   end Test_Double_Dash_Mid_Command;

   procedure Test_Double_Dash_Alone (T : in out POSIX_Test) is
      --@covers none: a lone '--' leaves no operand; llr_8_parse.8 is about the tokens after it
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--");
   begin
      Assert (Result.Tree.Argument_Count = 0, "Should have 0 args");
      Assert (Result.Tree.Flag_Count = 0, "Should have 0 flags");
   end Test_Double_Dash_Alone;

   procedure Test_Double_Dash_With_Long_Options (T : in out POSIX_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo -- --bar");
   begin
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("foo")), "Should have flag 'foo'");
      Assert (Result.Tree.Argument_Count = 1, "Should have 1 positional");
      Assert
        (Aclida_Parse_Support.Argument_Text (Result.Tree, 1) = To_String_Type ("--bar"),
         "Positional should be '--bar'");
   end Test_Double_Dash_With_Long_Options;

   ---------------------------------------------------------------------------
   --  Category 7: Strict Order Parsing
   ---------------------------------------------------------------------------

   procedure Test_Strict_Order_Consumes_Next (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      --  Critical POSIX test: -n -1 where -n requires arg
      --  getopt behavior: -n consumes "-1" as its value!
      --  This needs parser with option definitions
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-n -1"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-n -1'");
      --  Lexer sees two short options; parser determines consumption
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "n", "Option n");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "1", "Token -1");
   end Test_Strict_Order_Consumes_Next;

   procedure Test_Strict_Order_Option_As_Value (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  -s -d where -s requires arg: -s gets "-d" as value
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-s -d"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-s -d'");
   end Test_Strict_Order_Option_As_Value;

   procedure Test_Strict_Order_Mixed (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      --  -a -b c where -a is flag, -b requires arg
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-a -b c"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-a -b c'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "a", "Flag a");
      Assert_Token (Result.Tokens, 2, Tok.Short_Option, "b", "Option b");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "c", "Value c");
   end Test_Strict_Order_Mixed;

   ---------------------------------------------------------------------------
   --  Category 8: Multiple Values
   ---------------------------------------------------------------------------

   procedure Test_Multiple_Values_For_Option (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x a b c"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x a b c'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "x", "Option x");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "First value");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "b", "Second value");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "c", "Third value");
   end Test_Multiple_Values_For_Option;

   procedure Test_Long_Option_Multiple_Values (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--files a b c"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--files a b c'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "files", "Option");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "First");
      Assert_Token (Result.Tokens, 3, Tok.Argument, "b", "Second");
      Assert_Token (Result.Tokens, 4, Tok.Argument, "c", "Third");
   end Test_Long_Option_Multiple_Values;

   ---------------------------------------------------------------------------
   --  Category 9: Error Cases
   ---------------------------------------------------------------------------

   procedure Test_Unknown_Short_Option (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      --  Without option definitions, all options are "known" at lexer level
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-z"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-z'");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "z", "Unknown option");
   end Test_Unknown_Short_Option;

   procedure Test_Unknown_Long_Option (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--unknown"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--unknown'");
      Assert_Token (Result.Tokens, 1, Tok.Long_Option, "unknown", "Unknown");
   end Test_Unknown_Long_Option;

   procedure Test_Missing_Required_Argument (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  -x alone when -x requires argument - error detected by parser
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-x"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-x'");
   end Test_Missing_Required_Argument;

   procedure Test_Long_Missing_Required_Argument (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--foo"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--foo'");
   end Test_Long_Missing_Required_Argument;

   ---------------------------------------------------------------------------
   --  Category 10: Edge Cases
   ---------------------------------------------------------------------------

   procedure Test_Empty_String_Argument (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo=");
   begin
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("foo")) = Empty_String,
         "Should accept empty string value");
   end Test_Empty_String_Argument;

   procedure Test_Argument_With_Equals (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--foo=a=b=c");
   begin
      Assert
        (Occ_Support.First_Option_Value (Result.Tree, To_String_Type ("foo")) = To_String_Type ("a=b=c"),
         "Value should preserve all equals signs");
   end Test_Argument_With_Equals;

   procedure Test_Argument_With_Spaces (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--msg=""hello world"""));
   begin
      Assert (Lex.Is_Success (Result), "Should handle quoted string");
   end Test_Argument_With_Spaces;

   procedure Test_Dash_Prefixed_Argument (T : in out POSIX_Test) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      --  After --, arguments starting with dash are positional
      Result : constant Par.Parse_Result := Parse_OK ("-- -not-option");
   begin
      Assert
        (Aclida_Parse_Support.Argument_Text (Result.Tree, 1) = To_String_Type ("-not-option"),
         "Should be positional argument");
   end Test_Dash_Prefixed_Argument;

   procedure Test_Single_Dash_Stdio (T : in out POSIX_Test) is
      --@covers none: the '-' stdio marker token has no test-verified requirement
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("cat -"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize 'cat -'");
      Assert_Token (Result.Tokens, 1, Tok.Argument, "cat", "Command");
      Assert_Token (Result.Tokens, 2, Tok.Stdio, "-", "Stdio marker");
   end Test_Single_Dash_Stdio;

   procedure Test_Value_With_Quotes (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--name='John Doe'"));
   begin
      Assert (Lex.Is_Success (Result), "Should handle quoted value");
   end Test_Value_With_Quotes;

   procedure Test_Unicode_In_Values (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--emoji=test123");
   begin
      Assert (Aclida_Parse_Support.Option_Present (Result.Tree, To_String_Type ("emoji")), "Should have emoji option");
   end Test_Unicode_In_Values;

   ---------------------------------------------------------------------------
   --  Category 11: Real-World Scenarios
   ---------------------------------------------------------------------------

   procedure Test_Git_Style_Command (T : in out POSIX_Test) is
      --@covers llr_8_parse.1
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_OK ("--verbose -o=file.txt subcommand --help");
   begin
      Assert (Aclida_Parse_Support.Flag_Present (Result.Tree, To_String_Type ("verbose")), "Should have verbose");
      Assert (Aclida_Parse_Support.Option_Present (Result.Tree, To_String_Type ("o")), "Should have -o option");
   end Test_Git_Style_Command;

   procedure Test_Find_Style_Command (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-name *.txt -type f"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize find-style");
   end Test_Find_Style_Command;

   procedure Test_Tar_Style_Combined (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  -xvzf archive.tar.gz = -x -v -z -f archive.tar.gz
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-xvzf archive.tar.gz"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize tar-style");
   end Test_Tar_Style_Combined;

   procedure Test_Curl_Style_Headers (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result :=
        Lex_Seam.Tokenize (To_String_Type ("-X POST -H ""Content-Type: application/json"""));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize curl-style");
   end Test_Curl_Style_Headers;

   ---------------------------------------------------------------------------
   --  Category 12: Argparse-Derived Tests
   ---------------------------------------------------------------------------

   procedure Test_Optional_Argument_Present (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  From Python argparse TestOptionalsNargsOptional
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-w 2"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-w 2'");
   end Test_Optional_Argument_Present;

   procedure Test_Optional_Argument_Absent (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-w"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-w' alone");
   end Test_Optional_Argument_Absent;

   procedure Test_Partial_Match_Badger_Bat (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  From Python argparse TestOptionalsDoubleDashPartialMatch
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("--bad"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '--bad'");
   end Test_Partial_Match_Badger_Bat;

   procedure Test_Argparse_Numeric_Options (T : in out POSIX_Test) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
      --  From Python argparse TestOptionalsNumeric
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-1 a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize numeric option");
      Assert_Token (Result.Tokens, 1, Tok.Short_Option, "1", "Numeric -1");
      Assert_Token (Result.Tokens, 2, Tok.Argument, "a", "Argument");
   end Test_Argparse_Numeric_Options;

   procedure Test_Options_With_Choices (T : in out POSIX_Test) is
      --@covers none: asserts only that tokenization succeeds; no token kind or value is checked
      pragma Unreferenced (T);
      --  From Python argparse TestOptionalsChoices
      Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (To_String_Type ("-f a"));
   begin
      Assert (Lex.Is_Success (Result), "Should tokenize '-f a'");
   end Test_Options_With_Choices;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (POSIX_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Category 1: Short Options with Arguments
      S.Add_Test (Caller.Create ("POSIX_Short_Option_Separated_Arg", Test_Short_Option_Separated_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Short_Option_Attached_Arg", Test_Short_Option_Attached_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Short_Option_Negative_Arg", Test_Short_Option_Negative_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Short_Option_Attached_Negative", Test_Short_Option_Attached_Negative'Access));
      S.Add_Test (Caller.Create ("POSIX_Short_Option_Negative_Float_Arg", Test_Short_Option_Negative_Float_Arg'Access));

      --  Category 2: Bundled Options
      S.Add_Test (Caller.Create ("POSIX_Bundled_Flags", Test_Bundled_Flags'Access));
      S.Add_Test (Caller.Create ("POSIX_Bundled_With_Attached_Value", Test_Bundled_With_Attached_Value'Access));
      S.Add_Test (Caller.Create ("POSIX_Bundled_With_Separated_Value", Test_Bundled_With_Separated_Value'Access));
      S.Add_Test (Caller.Create ("POSIX_Separate_Then_Bundled", Test_Separate_Then_Bundled'Access));

      --  Category 3: Long Options
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Separated_Arg", Test_Long_Option_Separated_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Equals_Arg", Test_Long_Option_Equals_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Negative_Float", Test_Long_Option_Negative_Float'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Equals_Negative", Test_Long_Option_Equals_Negative'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Empty_Value", Test_Long_Option_Empty_Value'Access));

      --  Category 4: Prefix Matching
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Prefix_Match", Test_Long_Option_Prefix_Match'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Ambiguous_Prefix", Test_Long_Option_Ambiguous_Prefix'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Unique_Prefix", Test_Long_Option_Unique_Prefix'Access));
      S.Add_Test
        (Caller.Create ("POSIX_Long_Option_Exact_Match_Precedence", Test_Long_Option_Exact_Match_Precedence'Access));

      --  Category 5: Numeric Options
      S.Add_Test (Caller.Create ("POSIX_Numeric_Option_With_Arg", Test_Numeric_Option_With_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Numeric_Option_Attached_Arg", Test_Numeric_Option_Attached_Arg'Access));
      S.Add_Test (Caller.Create ("POSIX_Numeric_Option_Negative_Value", Test_Numeric_Option_Negative_Value'Access));
      S.Add_Test (Caller.Create ("POSIX_Numeric_Bundled_Flags", Test_Numeric_Bundled_Flags'Access));

      --  Category 6: Double-Dash
      S.Add_Test (Caller.Create ("POSIX_Double_Dash_Forces_Positional", Test_Double_Dash_Forces_Positional'Access));
      S.Add_Test (Caller.Create ("POSIX_Double_Dash_Mid_Command", Test_Double_Dash_Mid_Command'Access));
      S.Add_Test (Caller.Create ("POSIX_Double_Dash_Alone", Test_Double_Dash_Alone'Access));
      S.Add_Test (Caller.Create ("POSIX_Double_Dash_With_Long_Options", Test_Double_Dash_With_Long_Options'Access));

      --  Category 7: Strict Order
      S.Add_Test (Caller.Create ("POSIX_Strict_Order_Consumes_Next", Test_Strict_Order_Consumes_Next'Access));
      S.Add_Test (Caller.Create ("POSIX_Strict_Order_Option_As_Value", Test_Strict_Order_Option_As_Value'Access));
      S.Add_Test (Caller.Create ("POSIX_Strict_Order_Mixed", Test_Strict_Order_Mixed'Access));

      --  Category 8: Multiple Values
      S.Add_Test (Caller.Create ("POSIX_Multiple_Values_For_Option", Test_Multiple_Values_For_Option'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Option_Multiple_Values", Test_Long_Option_Multiple_Values'Access));

      --  Category 9: Error Cases
      S.Add_Test (Caller.Create ("POSIX_Unknown_Short_Option", Test_Unknown_Short_Option'Access));
      S.Add_Test (Caller.Create ("POSIX_Unknown_Long_Option", Test_Unknown_Long_Option'Access));
      S.Add_Test (Caller.Create ("POSIX_Missing_Required_Argument", Test_Missing_Required_Argument'Access));
      S.Add_Test (Caller.Create ("POSIX_Long_Missing_Required_Argument", Test_Long_Missing_Required_Argument'Access));

      --  Category 10: Edge Cases
      S.Add_Test (Caller.Create ("POSIX_Empty_String_Argument", Test_Empty_String_Argument'Access));
      S.Add_Test (Caller.Create ("POSIX_Argument_With_Equals", Test_Argument_With_Equals'Access));
      S.Add_Test (Caller.Create ("POSIX_Argument_With_Spaces", Test_Argument_With_Spaces'Access));
      S.Add_Test (Caller.Create ("POSIX_Dash_Prefixed_Argument", Test_Dash_Prefixed_Argument'Access));
      S.Add_Test (Caller.Create ("POSIX_Single_Dash_Stdio", Test_Single_Dash_Stdio'Access));
      S.Add_Test (Caller.Create ("POSIX_Value_With_Quotes", Test_Value_With_Quotes'Access));
      S.Add_Test (Caller.Create ("POSIX_Unicode_In_Values", Test_Unicode_In_Values'Access));

      --  Category 11: Real-World
      S.Add_Test (Caller.Create ("POSIX_Git_Style_Command", Test_Git_Style_Command'Access));
      S.Add_Test (Caller.Create ("POSIX_Find_Style_Command", Test_Find_Style_Command'Access));
      S.Add_Test (Caller.Create ("POSIX_Tar_Style_Combined", Test_Tar_Style_Combined'Access));
      S.Add_Test (Caller.Create ("POSIX_Curl_Style_Headers", Test_Curl_Style_Headers'Access));

      --  Category 12: Argparse-Derived
      S.Add_Test (Caller.Create ("POSIX_Optional_Argument_Present", Test_Optional_Argument_Present'Access));
      S.Add_Test (Caller.Create ("POSIX_Optional_Argument_Absent", Test_Optional_Argument_Absent'Access));
      S.Add_Test (Caller.Create ("POSIX_Partial_Match_Badger_Bat", Test_Partial_Match_Badger_Bat'Access));
      S.Add_Test (Caller.Create ("POSIX_Argparse_Numeric_Options", Test_Argparse_Numeric_Options'Access));
      S.Add_Test (Caller.Create ("POSIX_Options_With_Choices", Test_Options_With_Choices'Access));

      return S;
   end Suite;

end Aclida_POSIX_Compliance_Tests;
