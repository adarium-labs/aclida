-------------------------------------------------------------------------------
--  Aclida_CLI_Parsing_Lexer_Tests - Unit Tests for Lexer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Parsing.Lexer package.
--
--  @description
--  This package provides unit tests covering all lexer functionality:
--    - Simple positional arguments
--    - Short options (-v, -f)
--    - Long options (--verbose, --file)
--    - Option values (--file=test.txt, --file test.txt)
--    - Combined short options (-vf)
--    - Flags vs options
--    - Delimiter "--" handling
--    - Stdio "-" marker
--    - Edge cases: empty input, special characters, quoted strings
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018)
--    @relation(FUNC-PARSE-019) @relation(FUNC-PARSE-020)
--    @relation(FUNC-PARSE-021) @relation(FUNC-PARSE-022)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_CLI_Parsing_Lexer_Tests is

   --  Test fixture for lexer tests
   type Lexer_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Positional Arguments
   ---------------------------------------------------------------------------

   --  Test tokenizing a single positional argument
   procedure Test_Single_Positional_Argument (T : in out Lexer_Test);

   --  Test tokenizing multiple positional arguments
   procedure Test_Multiple_Positional_Arguments (T : in out Lexer_Test);

   --  Test positional arguments with special characters
   procedure Test_Positional_With_Special_Chars (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Short Options
   ---------------------------------------------------------------------------

   --  Test single short option (-v)
   procedure Test_Single_Short_Option (T : in out Lexer_Test);

   --  Test multiple separate short options (-v -f)
   procedure Test_Multiple_Short_Options (T : in out Lexer_Test);

   --  Test combined short options (-vf)
   procedure Test_Combined_Short_Options (T : in out Lexer_Test);

   --  Test a digit inside a declaration-free short cluster (-n5)
   procedure Test_Short_Option_Cluster_Digits (T : in out Lexer_Test);

   --  Test short option with equals value (-o=value)
   procedure Test_Short_Option_With_Equals_Value (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Long Options
   ---------------------------------------------------------------------------

   --  Test single long option (--verbose)
   procedure Test_Single_Long_Option (T : in out Lexer_Test);

   --  Test long option with equals value (--file=test.txt)
   procedure Test_Long_Option_With_Equals_Value (T : in out Lexer_Test);

   --  Test long option with empty value (--file=)
   procedure Test_Long_Option_With_Empty_Value (T : in out Lexer_Test);

   --  Test multiple long options
   procedure Test_Multiple_Long_Options (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Mixed Options and Arguments
   ---------------------------------------------------------------------------

   --  Test options mixed with positional arguments
   procedure Test_Options_With_Positional_Args (T : in out Lexer_Test);

   --  Test complex command line with various elements
   procedure Test_Complex_Command_Line (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Delimiter and Stdio
   ---------------------------------------------------------------------------

   --  Test "--" delimiter forces remaining as positional
   procedure Test_Delimiter_Forces_Positional (T : in out Lexer_Test);

   --  Test "-" stdio marker
   procedure Test_Stdio_Marker (T : in out Lexer_Test);

   --  Test delimiter with options after it
   procedure Test_Options_After_Delimiter (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Variadic Separator
   ---------------------------------------------------------------------------

   --  Test "++" variadic separator basic recognition
   procedure Test_Variadic_Separator_Simple (T : in out Lexer_Test);

   --  Test "++" with surrounding positional arguments
   procedure Test_Variadic_Separator_With_Args (T : in out Lexer_Test);

   --  Test "++" followed by options (normal parsing continues)
   procedure Test_Variadic_Separator_With_Options (T : in out Lexer_Test);

   --  Test multiple "++" in same command line
   procedure Test_Variadic_Separator_Multiple (T : in out Lexer_Test);

   --  Test "++" at end of input
   procedure Test_Variadic_Separator_At_End (T : in out Lexer_Test);

   --  Test "++" does not affect parsing after it (unlike --)
   procedure Test_Variadic_Separator_Does_Not_Force_Positional (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Capacity (W1-RA, llr_8_parse.50)
   ---------------------------------------------------------------------------

   --  A token stream past the token capacity is a checked lexer error naming
   --  the limit, never a bounded-container or precondition failure.
   --  @relation(FUNC-PARSE-001)
   procedure Test_Capacity_Overflow_Is_Error (T : in out Lexer_Test);

   --  A 60-character declared short-option cluster tokenizes cleanly: it no
   --  longer relies on the removed ``Max_Tokens - 50`` precondition margin.
   --  @relation(FUNC-PARSE-018)
   procedure Test_Short_Cluster_No_Exception (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Quoted Strings
   ---------------------------------------------------------------------------

   --  Test double-quoted argument
   procedure Test_Double_Quoted_Argument (T : in out Lexer_Test);

   --  Test single-quoted argument
   procedure Test_Single_Quoted_Argument (T : in out Lexer_Test);

   --  Test quoted argument with spaces
   procedure Test_Quoted_With_Spaces (T : in out Lexer_Test);

   --  Test escaped characters in quotes
   procedure Test_Escaped_Characters (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Edge Cases
   ---------------------------------------------------------------------------

   --  Test empty input
   procedure Test_Empty_Input (T : in out Lexer_Test);

   --  Test whitespace only input
   procedure Test_Whitespace_Only (T : in out Lexer_Test);

   --  Test input with multiple spaces between arguments
   procedure Test_Multiple_Spaces (T : in out Lexer_Test);

   --  Test long option names with hyphens (--my-option)
   procedure Test_Long_Option_With_Hyphens (T : in out Lexer_Test);

   --  Test long option names with underscores (--my_option)
   procedure Test_Long_Option_With_Underscores (T : in out Lexer_Test);

   --  Test long option names with non-ASCII letters (--café), regression for T6.
   --  @relation(FUNC-PARSE-001)
   procedure Test_Long_Option_Non_ASCII_Letter (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Token Vector API
   ---------------------------------------------------------------------------

   --  Test Tokenize_Args function with pre-split arguments
   procedure Test_Tokenize_Args (T : in out Lexer_Test);

   --  Test Tokenize_Args / Tokenize_Args_With_Options keep non-ASCII
   --  elements as the same code points (no UTF-8 byte round-trip)
   procedure Test_Tokenize_Args_Non_ASCII (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - POSIX Option-Aware Tokenization (Guideline 5)
   ---------------------------------------------------------------------------

   --  Test option with numeric attached value (-p1234)
   procedure Test_Option_Aware_Numeric_Value (T : in out Lexer_Test);

   --  Test option with all-letter attached value (-ftext)
   procedure Test_Option_Aware_Letter_Value (T : in out Lexer_Test);

   --  Test flag followed by option with value (-vp1234)
   procedure Test_Option_Aware_Flag_Then_Option (T : in out Lexer_Test);

   --  Test multiple flags followed by option with value (-abcp1234)
   procedure Test_Option_Aware_Multi_Flag_Then_Option (T : in out Lexer_Test);

   --  Test combined flags only (-abc with all flags)
   procedure Test_Option_Aware_All_Flags (T : in out Lexer_Test);

   --  Test option missing required value (-p alone)
   procedure Test_Option_Aware_Missing_Value (T : in out Lexer_Test);

   --  Test fallback to heuristic when no option defs provided
   procedure Test_Option_Aware_No_Defs_Fallback (T : in out Lexer_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for lexer tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_CLI_Parsing_Lexer_Tests;
