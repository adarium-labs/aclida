-------------------------------------------------------------------------------
--  Aclida_CLI_Parsing_Parser_Tests - Unit Tests for Parser
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Parsing.Parser package.
--
--  @description
--  This package provides unit tests covering all parser functionality:
--    - Simple positional arguments
--    - Short options with/without values
--    - Long options with/without values
--    - Flags (boolean options)
--    - Delimiter handling
--    - Stdio marker
--    - Option definitions and validation
--    - Error handling
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-021) @relation(FUNC-PARSE-022)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_CLI_Parsing_Parser_Tests is

   --  Test fixture for parser tests
   type Parser_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Basic Parsing
   ---------------------------------------------------------------------------

   --  Test parsing single positional argument
   procedure Test_Single_Positional (T : in out Parser_Test);

   --  Test parsing multiple positional arguments
   procedure Test_Multiple_Positionals (T : in out Parser_Test);

   --  Test parsing empty input
   procedure Test_Empty_Input (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Short Options
   ---------------------------------------------------------------------------

   --  Test parsing single short flag
   procedure Test_Short_Flag (T : in out Parser_Test);

   --  Test parsing short option with value
   procedure Test_Short_Option_With_Value (T : in out Parser_Test);

   --  Test parsing multiple short flags
   procedure Test_Multiple_Short_Flags (T : in out Parser_Test);

   --  Test parsing combined short flags
   procedure Test_Combined_Short_Flags (T : in out Parser_Test);

   --  Regression guard for the built-in help/version bundled-dispatch path:
   --  the parser MUST surface both 'h' and 'V' as separate AST flag nodes for
   --  inputs like "-hV" and "-Vh".  Root_Command.Run depends on AST.Has_Flag
   --  to detect bundled help/version flags after parsing.
   procedure Test_Builtin_Help_Version_Bundle (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Long Options
   ---------------------------------------------------------------------------

   --  Test parsing single long flag
   procedure Test_Long_Flag (T : in out Parser_Test);

   --  Test parsing long option with equals value
   procedure Test_Long_Option_With_Equals (T : in out Parser_Test);

   --  Test parsing multiple long options
   procedure Test_Multiple_Long_Options (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Mixed Parsing
   ---------------------------------------------------------------------------

   --  Test options mixed with positional arguments
   procedure Test_Mixed_Options_And_Args (T : in out Parser_Test);

   --  Test complex command line
   procedure Test_Complex_Command (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Delimiter and Stdio
   ---------------------------------------------------------------------------

   --  Test delimiter forces positional
   procedure Test_Delimiter_Forces_Positional (T : in out Parser_Test);

   --  Test stdio marker
   procedure Test_Stdio_Marker (T : in out Parser_Test);

   --  Test options after delimiter become positional
   procedure Test_Options_After_Delimiter (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Variadic Separator
   ---------------------------------------------------------------------------

   --  Test variadic separator is recorded in parse tree
   procedure Test_Variadic_Separator_In_Tree (T : in out Parser_Test);

   --  Test Has_Variadic_Sep flag is set
   procedure Test_Has_Variadic_Sep_Flag (T : in out Parser_Test);

   --  Test multiple variadic separators are all recorded
   procedure Test_Multiple_Variadic_Separators (T : in out Parser_Test);

   --  Test variadic separator with options after
   procedure Test_Variadic_Sep_Then_Options (T : in out Parser_Test);

   --  Test variadic separator with variadic option values before it
   procedure Test_Variadic_Option_Before_Sep (T : in out Parser_Test);

   --  Test variadic separator then another option after variadic values
   procedure Test_Variadic_Option_Sep_Then_Option (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Parse_String Interface
   ---------------------------------------------------------------------------

   --  Test Parse_String with simple input
   procedure Test_Parse_String_Simple (T : in out Parser_Test);

   --  Test Parse_String with complex input
   procedure Test_Parse_String_Complex (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Definitions
   ---------------------------------------------------------------------------

   --  Test Parse_With_Options with valid options
   procedure Test_Valid_Options (T : in out Parser_Test);

   --  Test Parse_With_Options with unknown option
   procedure Test_Unknown_Option_Error (T : in out Parser_Test);

   --  Test Parse_With_Options with missing required value
   procedure Test_Missing_Value_Error (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Variadic Options
   ---------------------------------------------------------------------------

   --  Test variadic option consuming multiple space-separated values
   procedure Test_Variadic_Option_Multiple_Values (T : in out Parser_Test);

   --  Test variadic option followed by a flag
   procedure Test_Variadic_Option_Followed_By_Flag (T : in out Parser_Test);

   --  Test variadic option followed by positional args after delimiter
   procedure Test_Variadic_Option_Followed_By_Positional (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Parse Tree Queries
   ---------------------------------------------------------------------------

   --  Test Has_Option query
   procedure Test_Has_Option_Query (T : in out Parser_Test);

   --  Test the first option node value by name
   procedure Test_Option_Node_Value_Query (T : in out Parser_Test);

   --  Test Has_Flag query
   procedure Test_Has_Flag_Query (T : in out Parser_Test);

   --  Test Get_Argument query
   procedure Test_Get_Argument_Query (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Capacity (W1-RA, llr_8_parse.50)
   ---------------------------------------------------------------------------

   --  600 positional tokens parse: the hard-coded 500-node AST cap is gone.
   --  @relation(FUNC-PARSE-002)
   procedure Test_Six_Hundred_Positionals_Succeed (T : in out Parser_Test);

   --  A token stream past the derived node capacity is a checked parse error
   --  naming the limit, never a precondition failure.
   procedure Test_Parser_Capacity_Overflow_Is_Error (T : in out Parser_Test);

   --  Collector mode stops at MAX_UNKNOWN_PARAMETERS with a parse error.
   --  @relation(FUNC-PARSE-007)
   procedure Test_Collector_Capacity_Overflow_Is_Error (T : in out Parser_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for parser tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_CLI_Parsing_Parser_Tests;
