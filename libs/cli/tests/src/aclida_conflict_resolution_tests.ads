-------------------------------------------------------------------------------
--  Aclida_Conflict_Resolution_Tests - Unit Tests for Conflict Resolution
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for FUNC-PARSE-005 Conflict Resolution Strategy.
--
--  @description
--  This package provides unit tests covering the conflict resolution system:
--    - Strategy configuration on Root_Command
--    - Per-command option registration (Add_Flag/Add_Option with Command_Id)
--    - Origin tracking on Extended_Option
--    - Level-aware context accessors (Get_Local_Option, Get_Root_Option, etc.)
--    - Strategy resolution (Local_Priority, Global_Priority, Strict_Error, Merge)
--    - Backward compatibility with existing root-only registration API
--
--  Test groups:
--    Group 1: Strategy configuration (Set/Get_Conflict_Strategy)
--    Group 2: Per-command option registration
--    Group 3: Origin tracking (Origin_Command_Id on Extended_Option)
--    Group 4: Context level-aware accessors
--    Group 5: Strategy resolution logic
--    Group 6: Backward compatibility
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-005)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Conflict_Resolution_Tests is

   --  Test fixture for conflict resolution tests
   type Conflict_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Group 1: Strategy Configuration Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test that default conflict strategy is Local_Priority
   procedure Test_Default_Strategy_Is_Local_Priority (T : in out Conflict_Test);

   --  Test setting strategy to Global_Priority
   procedure Test_Set_Strategy_Global_Priority (T : in out Conflict_Test);

   --  Test setting strategy to Strict_Error
   procedure Test_Set_Strategy_Strict_Error (T : in out Conflict_Test);

   --  Test setting strategy to Merge_Values
   procedure Test_Set_Strategy_Merge_Values (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Group 2: Per-Command Option Registration Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test adding a flag to a subcommand via per-command Add_Flag
   procedure Test_Add_Flag_To_Subcommand (T : in out Conflict_Test);

   --  Test adding an option to a subcommand via per-command Add_Option
   procedure Test_Add_Option_To_Subcommand (T : in out Conflict_Test);

   --  Test adding a typed constrained option to a subcommand
   procedure Test_Add_Typed_Option_To_Subcommand (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Group 3: Origin Tracking Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test that Extended_Option defaults Origin_Command_Id to No_Command
   procedure Test_Extended_Option_Default_Origin (T : in out Conflict_Test);

   --  Test setting Origin_Command_Id on an Extended_Option
   procedure Test_Extended_Option_Set_Origin (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Group 4: Context Level-Aware Accessor Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test Get_Local_Option returns only the local command's option
   procedure Test_Context_Get_Local_Option (T : in out Conflict_Test);

   --  Test Get_Root_Option returns only root-origin option
   procedure Test_Context_Get_Root_Option (T : in out Conflict_Test);

   --  Test Get_Parent_Option returns parent's option in 3-level hierarchy
   procedure Test_Context_Get_Parent_Option (T : in out Conflict_Test);

   --  Test Get_Option_Chain returns all values root-to-leaf order
   procedure Test_Context_Get_Option_Chain (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Group 5: Strategy Resolution Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test Local_Priority returns leaf value when same option at root and leaf
   procedure Test_Local_Priority_Returns_Leaf (T : in out Conflict_Test);

   --  Test Global_Priority returns root value when same option at root and leaf
   procedure Test_Global_Priority_Returns_Root (T : in out Conflict_Test);

   --  Test Strict_Error returns value when option at single level only
   procedure Test_Strict_Error_Single_Level_OK (T : in out Conflict_Test);

   --  Test Strict_Error returns no value when the same option has two origins
   procedure Test_Strict_Error_Multi_Level_Conflict (T : in out Conflict_Test);

   --  Test Merge_Values chain contains all values from all levels
   procedure Test_Merge_Values_Combines (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Group 6: Backward Compatibility Tests @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Test existing Add_Flag(Root, Flag) pattern still works
   procedure Test_Root_Only_Flag_Still_Works (T : in out Conflict_Test);

   --  Test existing Add_Option(Root, Opt) pattern still works
   procedure Test_Root_Only_Option_Still_Works (T : in out Conflict_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for conflict resolution tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Conflict_Resolution_Tests;
