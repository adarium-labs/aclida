-------------------------------------------------------------------------------
--  Aclida_POSIX_Compliance_Tests - POSIX/getopt Compliance Test Suite
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for POSIX getopt compliance and edge cases.
--
--  @description
--  This package provides test cases derived from:
--    - POSIX.1-2008 getopt specification
--    - GNU getopt/getopt_long extensions
--    - Python argparse test suite (CPython)
--    - Rust clap parser test cases
--    - Real-world edge cases from various CLI libraries
--
--  Test categories:
--    1. Short options with arguments (attached, separated, negative values)
--    2. Bundled/combined short options
--    3. Long options (equals format, space-separated)
--    4. Long option prefix matching and ambiguity
--    5. Numeric options (-1, -2, etc.)
--    6. Double-dash terminator behavior
--    7. Strict order parsing (option consuming next argument)
--    8. Optional arguments (GNU extension)
--    9. Error cases (unknown options, missing arguments)
--   10. Special characters and edge cases

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_POSIX_Compliance_Tests is

   type POSIX_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Category 1: Short Options with Arguments
   ---------------------------------------------------------------------------

   --  Test: -x a (separated argument)
   procedure Test_Short_Option_Separated_Arg (T : in out POSIX_Test);

   --  Test: -xa (attached argument)
   procedure Test_Short_Option_Attached_Arg (T : in out POSIX_Test);

   --  Test: -x -1 (negative number as argument) - POSIX strict order
   procedure Test_Short_Option_Negative_Arg (T : in out POSIX_Test);

   --  Test: -x-1 (attached negative value)
   procedure Test_Short_Option_Attached_Negative (T : in out POSIX_Test);

   --  Test: -x -2.5 (negative float as argument)
   procedure Test_Short_Option_Negative_Float_Arg (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 2: Bundled/Combined Short Options
   ---------------------------------------------------------------------------

   --  Test: -abc (three flags bundled)
   procedure Test_Bundled_Flags (T : in out POSIX_Test);

   --  Test: -xza (flags + option with attached value)
   procedure Test_Bundled_With_Attached_Value (T : in out POSIX_Test);

   --  Test: -xz a (flags + option with separated value)
   procedure Test_Bundled_With_Separated_Value (T : in out POSIX_Test);

   --  Test: -x -za (separate flag, then option with attached)
   procedure Test_Separate_Then_Bundled (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 3: Long Options
   ---------------------------------------------------------------------------

   --  Test: --foo a (separated argument)
   procedure Test_Long_Option_Separated_Arg (T : in out POSIX_Test);

   --  Test: --foo=a (equals format)
   procedure Test_Long_Option_Equals_Arg (T : in out POSIX_Test);

   --  Test: --foo -2.5 (negative float as argument)
   procedure Test_Long_Option_Negative_Float (T : in out POSIX_Test);

   --  Test: --foo=-2.5 (equals with negative value)
   procedure Test_Long_Option_Equals_Negative (T : in out POSIX_Test);

   --  Test: --foo= (empty value with equals)
   procedure Test_Long_Option_Empty_Value (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 4: Long Option Prefix Matching
   ---------------------------------------------------------------------------

   --  Test: --verb matches --verbose when unambiguous
   procedure Test_Long_Option_Prefix_Match (T : in out POSIX_Test);

   --  Test: --ba is ambiguous between --badger and --bat
   procedure Test_Long_Option_Ambiguous_Prefix (T : in out POSIX_Test);

   --  Test: --bad matches --badger (unique prefix)
   procedure Test_Long_Option_Unique_Prefix (T : in out POSIX_Test);

   --  Test: exact match takes precedence (--ba option exists alongside --badger)
   procedure Test_Long_Option_Exact_Match_Precedence (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 5: Numeric Options (POSIX allows any printable char)
   ---------------------------------------------------------------------------

   --  Test: -1 a (numeric option with argument)
   procedure Test_Numeric_Option_With_Arg (T : in out POSIX_Test);

   --  Test: -1a (numeric option with attached argument)
   procedure Test_Numeric_Option_Attached_Arg (T : in out POSIX_Test);

   --  Test: -1-2 (numeric option with negative attached value)
   procedure Test_Numeric_Option_Negative_Value (T : in out POSIX_Test);

   --  Test: -12 (bundled numeric flags vs attached value ambiguity)
   procedure Test_Numeric_Bundled_Flags (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 6: Double-Dash Terminator
   ---------------------------------------------------------------------------

   --  Test: -- -a -b (everything after -- is positional)
   procedure Test_Double_Dash_Forces_Positional (T : in out POSIX_Test);

   --  Test: -x -- -y (option before, positional after)
   procedure Test_Double_Dash_Mid_Command (T : in out POSIX_Test);

   --  Test: -- alone
   procedure Test_Double_Dash_Alone (T : in out POSIX_Test);

   --  Test: --foo -- --bar (long option, delimiter, then positional)
   procedure Test_Double_Dash_With_Long_Options (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 7: Strict Order Parsing (getopt behavior)
   ---------------------------------------------------------------------------

   --  Test: -n -1 where -n requires arg (strict order consumes -1)
   --  This is the critical POSIX behavior many parsers get wrong!
   procedure Test_Strict_Order_Consumes_Next (T : in out POSIX_Test);

   --  Test: -s -d where -s requires arg (summary gets "-d" as value)
   procedure Test_Strict_Order_Option_As_Value (T : in out POSIX_Test);

   --  Test: -a -b c where -a is flag, -b requires arg
   procedure Test_Strict_Order_Mixed (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 8: Multiple Values (nargs equivalent)
   ---------------------------------------------------------------------------

   --  Test: -x a b c (option consuming multiple values)
   procedure Test_Multiple_Values_For_Option (T : in out POSIX_Test);

   --  Test: --files a b c (long option with multiple values)
   procedure Test_Long_Option_Multiple_Values (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 9: Error Cases
   ---------------------------------------------------------------------------

   --  Test: -z (unknown short option)
   procedure Test_Unknown_Short_Option (T : in out POSIX_Test);

   --  Test: --unknown (unknown long option)
   procedure Test_Unknown_Long_Option (T : in out POSIX_Test);

   --  Test: -x (option requiring argument at end of input)
   procedure Test_Missing_Required_Argument (T : in out POSIX_Test);

   --  Test: --foo (long option requiring argument at end)
   procedure Test_Long_Missing_Required_Argument (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 10: Edge Cases and Special Characters
   ---------------------------------------------------------------------------

   --  Test: empty string as argument value
   procedure Test_Empty_String_Argument (T : in out POSIX_Test);

   --  Test: argument containing equals sign
   procedure Test_Argument_With_Equals (T : in out POSIX_Test);

   --  Test: argument containing spaces (quoted)
   procedure Test_Argument_With_Spaces (T : in out POSIX_Test);

   --  Test: argument starting with dash but not an option
   procedure Test_Dash_Prefixed_Argument (T : in out POSIX_Test);

   --  Test: single dash alone (stdio marker)
   procedure Test_Single_Dash_Stdio (T : in out POSIX_Test);

   --  Test: option value containing quotes
   procedure Test_Value_With_Quotes (T : in out POSIX_Test);

   --  Test: unicode/special characters in values
   procedure Test_Unicode_In_Values (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 11: Complex Real-World Scenarios
   ---------------------------------------------------------------------------

   --  Test: git-style command: cmd --verbose -o file.txt subcommand --help
   procedure Test_Git_Style_Command (T : in out POSIX_Test);

   --  Test: find-style: -name "*.txt" -type f
   procedure Test_Find_Style_Command (T : in out POSIX_Test);

   --  Test: tar-style: -xvzf archive.tar.gz
   procedure Test_Tar_Style_Combined (T : in out POSIX_Test);

   --  Test: curl-style: -X POST -H "Content-Type: application/json" -d '{"key":"value"}'
   procedure Test_Curl_Style_Headers (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Category 12: Argparse-Derived Test Cases
   ---------------------------------------------------------------------------

   --  From Python argparse: TestOptionalsNargsOptional
   procedure Test_Optional_Argument_Present (T : in out POSIX_Test);
   procedure Test_Optional_Argument_Absent (T : in out POSIX_Test);

   --  From Python argparse: TestOptionalsDoubleDashPartialMatch
   procedure Test_Partial_Match_Badger_Bat (T : in out POSIX_Test);

   --  From Python argparse: TestOptionalsNumeric
   procedure Test_Argparse_Numeric_Options (T : in out POSIX_Test);

   --  From Python argparse: TestOptionalsChoices
   procedure Test_Options_With_Choices (T : in out POSIX_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_POSIX_Compliance_Tests;
