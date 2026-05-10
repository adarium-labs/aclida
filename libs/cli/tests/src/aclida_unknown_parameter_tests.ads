-------------------------------------------------------------------------------
--  Aclida_Unknown_Parameter_Tests - Unit Tests for Unknown Parameter Handling
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for FUNC-PARSE-007 Unknown Parameter Handling.
--
--  @description
--  This package provides unit tests covering all three unknown parameter modes:
--    - Mode_Strict: Error on unknown options (default behavior)
--    - Mode_Permissive: Silently ignore unknown options
--    - Mode_Collector: Store unknown options for later retrieval
--
--  Test groups:
--    Group 1: Mode configuration on Root_Command
--    Group 2: Parser strict mode behavior
--    Group 3: Parser permissive mode behavior
--    Group 4: Parser collector mode behavior
--    Group 5: Context integration (unknown parameter access)
--    Group 6: AST unknown parameter storage
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-007)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Unknown_Parameter_Tests is

   --  Test fixture for unknown parameter tests
   type Unknown_Param_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Group 1: Mode Configuration Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that default unknown parameter mode is Strict
   procedure Test_Default_Mode_Is_Strict (T : in out Unknown_Param_Test);

   --  Test setting mode to Permissive
   procedure Test_Set_Mode_Permissive (T : in out Unknown_Param_Test);

   --  Test setting mode to Collector
   procedure Test_Set_Mode_Collector (T : in out Unknown_Param_Test);

   --  Test per-command mode override on a subcommand
   procedure Test_Set_Per_Command_Mode (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Group 2: Parser Strict Mode Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that strict mode rejects unknown long option
   procedure Test_Strict_Rejects_Unknown_Long_Option (T : in out Unknown_Param_Test);

   --  Test that strict mode rejects unknown short option
   procedure Test_Strict_Rejects_Unknown_Short_Option (T : in out Unknown_Param_Test);

   --  Test that strict mode accepts known options
   procedure Test_Strict_Accepts_Known_Options (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Group 3: Parser Permissive Mode Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that permissive mode ignores unknown long option
   procedure Test_Permissive_Ignores_Unknown_Long_Option (T : in out Unknown_Param_Test);

   --  Test that permissive mode ignores unknown short option
   procedure Test_Permissive_Ignores_Unknown_Short_Option (T : in out Unknown_Param_Test);

   --  Test that permissive mode preserves known options
   procedure Test_Permissive_Preserves_Known_Options (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Group 4: Parser Collector Mode Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that collector mode stores unknown long option
   procedure Test_Collector_Stores_Unknown_Long_Option (T : in out Unknown_Param_Test);

   --  Test that collector mode captures --unknown=foo value
   procedure Test_Collector_Stores_Unknown_With_Equals_Value (T : in out Unknown_Param_Test);

   --  Test that collector mode stores multiple unknowns
   procedure Test_Collector_Stores_Multiple_Unknowns (T : in out Unknown_Param_Test);

   --  Test Is_Long flag for long vs short unknown options
   procedure Test_Collector_Unknown_Is_Long (T : in out Unknown_Param_Test);

   --  Test that collector mode preserves known options alongside unknowns
   procedure Test_Collector_Preserves_Known_Options (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Group 5: Context Integration Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that a fresh context has no unknown parameters
   procedure Test_Context_No_Unknown_Parameters_By_Default (T : in out Unknown_Param_Test);

   --  Test adding and retrieving unknown parameter from context
   procedure Test_Context_Add_And_Retrieve_Unknown (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Group 6: AST Tests @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Test that an empty parse tree has zero unknowns
   procedure Test_AST_Empty_Tree_No_Unknowns (T : in out Unknown_Param_Test);

   --  Test adding an unknown to the parse tree
   procedure Test_AST_Add_Unknown (T : in out Unknown_Param_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for unknown parameter tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Unknown_Parameter_Tests;
