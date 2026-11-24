-------------------------------------------------------------------------------
--  Aclida_Command_Tests - Unit Tests for Command Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CMD-006)
--    @relation(FUNC-CMD-007)
--    @relation(FUNC-PARSE-006)

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Command package.
--
--  @description
--  This package provides unit tests covering all command functionality:
--    - Simple commands (no subcommands)
--    - Nested subcommands (2-3 levels deep)
--    - Command aliases
--    - Command navigation (parent/child traversal)
--    - Subcommand resolution from parsed input
--    - Error cases (unknown subcommand)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Command_Tests is

   --  Test fixture for command tests
   type Command_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Basic Command Creation
   ---------------------------------------------------------------------------

   --  Test creating a simple command
   procedure Test_Make_Command (T : in out Command_Test);

   --  Test creating a root command
   procedure Test_Make_Root_Command (T : in out Command_Test);

   --  Test command name and description accessors
   procedure Test_Command_Accessors (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Aliases
   ---------------------------------------------------------------------------

   --  Test adding and retrieving aliases
   procedure Test_Command_Aliases (T : in out Command_Test);

   --  Test name matching with aliases
   procedure Test_Matches_Name_With_Aliases (T : in out Command_Test);

   --  Test case-insensitive matching
   procedure Test_Case_Insensitive_Matching (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Registry
   ---------------------------------------------------------------------------

   --  Test creating empty registry
   procedure Test_Default_Registry_Is_Empty (T : in out Command_Test);

   --  Test adding commands to registry
   procedure Test_Initialize_Root (T : in out Command_Test);
   procedure Test_Initialize_Root_Resets_Registry (T : in out Command_Test);
   procedure Test_Add_Subcommand_Attaches_Fresh_Leaf (T : in out Command_Test);
   procedure Test_Update_Command_Keeps_Topology (T : in out Command_Test);
   procedure Test_Circular_Dependency_Deep_Chain (T : in out Command_Test);

   --  Test getting commands by ID
   procedure Test_Get_Command (T : in out Command_Test);

   --  Test root command detection
   procedure Test_Root_Command_Detection (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Subcommand Hierarchy
   ---------------------------------------------------------------------------

   --  Test adding subcommands
   procedure Test_Add_Subcommand (T : in out Command_Test);

   --  Test nested subcommands (2 levels)
   procedure Test_Nested_Subcommands_2_Levels (T : in out Command_Test);

   --  Test deeply nested subcommands (3 levels)
   procedure Test_Nested_Subcommands_3_Levels (T : in out Command_Test);

   --  Test parent-child relationships
   procedure Test_Parent_Child_Relationships (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Navigation
   ---------------------------------------------------------------------------

   --  Test finding subcommand by name
   procedure Test_Find_Subcommand (T : in out Command_Test);

   --  Test finding subcommand by alias
   procedure Test_Find_Subcommand_By_Alias (T : in out Command_Test);

   --  Test finding non-existent subcommand
   procedure Test_Find_Unknown_Subcommand (T : in out Command_Test);

   --  Test getting parent command
   procedure Test_Get_Parent_Command (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Resolution
   ---------------------------------------------------------------------------

   --  Test resolution with no arguments (root only)
   procedure Test_Resolve_Root_Only (T : in out Command_Test);

   --  Test resolution with one subcommand
   procedure Test_Resolve_One_Subcommand (T : in out Command_Test);

   --  Test resolution with nested subcommands
   procedure Test_Resolve_Nested_Subcommands (T : in out Command_Test);

   --  Test resolution with unknown subcommand
   procedure Test_Resolve_Unknown_Subcommand (T : in out Command_Test);

   --  Test resolution with remaining arguments
   procedure Test_Resolve_With_Remaining_Args (T : in out Command_Test);

   --  Test resolution with explicit root matching
   procedure Test_Resolve_Explicit_Root (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Resolution with Parse Tree
   ---------------------------------------------------------------------------

   --  Test resolution from parsed input
   procedure Test_Resolve_From_Parse_Tree (T : in out Command_Test);

   --  Test resolution with mixed commands and arguments
   procedure Test_Resolve_Mixed_Commands_Args (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Error Handling
   ---------------------------------------------------------------------------

   --  Test resolution with no root command
   procedure Test_Resolve_No_Root_Error (T : in out Command_Test);

   --  Test circular dependency detection
   procedure Test_Circular_Dependency_Detection (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Modes (FUNC-CMD-006, FUNC-CMD-007) @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
   ---------------------------------------------------------------------------

   --  Test default command mode is Normal
   procedure Test_Default_Mode_Is_Normal (T : in out Command_Test);

   --  Test creating direct mode command
   procedure Test_Make_Direct_Command (T : in out Command_Test);

   --  Test creating hybrid mode command
   procedure Test_Make_Hybrid_Command (T : in out Command_Test);

   --  Test setting mode on existing command
   procedure Test_Set_Mode (T : in out Command_Test);

   --  Test Set_Direct_Mode convenience procedure
   procedure Test_Set_Direct_Mode (T : in out Command_Test);

   --  Test Set_Hybrid_Mode convenience procedure
   procedure Test_Set_Hybrid_Mode (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Direct Mode Resolution (FUNC-CMD-006) @relation(FUNC-CMD-006)
   ---------------------------------------------------------------------------

   --  Test direct mode skips subcommand resolution
   procedure Test_Direct_Mode_Skips_Resolution (T : in out Command_Test);

   --  Test direct mode with subcommands defined (still skipped)
   procedure Test_Direct_Mode_Ignores_Subcommands (T : in out Command_Test);

   --  Test direct mode in nested command
   procedure Test_Direct_Mode_In_Nested_Command (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hybrid Mode Resolution (FUNC-CMD-007) @relation(FUNC-CMD-007)
   ---------------------------------------------------------------------------

   --  Test hybrid mode matches subcommand first
   procedure Test_Hybrid_Mode_Matches_Subcommand (T : in out Command_Test);

   --  Test hybrid mode treats unmatched as positional arg
   procedure Test_Hybrid_Mode_Positional_Fallback (T : in out Command_Test);

   --  Test hybrid mode with mixed subcommand and args
   procedure Test_Hybrid_Mode_Mixed_Resolution (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Conflict Resolution (FUNC-PARSE-006) @relation(FUNC-PARSE-006)
   ---------------------------------------------------------------------------

   --  Test subcommand wins over positional argument
   procedure Test_Subcommand_Priority (T : in out Command_Test);

   --  Test ambiguous name resolved as subcommand
   procedure Test_Ambiguous_Name_As_Subcommand (T : in out Command_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for command tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Command_Tests;
