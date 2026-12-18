-------------------------------------------------------------------------------
--  Aclida_Execution_Tests - Unit Tests for Execution Engine
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Execution package.
--
--  @description
--  This package provides unit tests covering execution functionality:
--    - Context creation and state accessors
--    - Level-aware option access (FUNC-PARSE-005, retained)
--    - Metadata key-value store
--    - Handler attachment and execution
--    - Pre-run and post-run hooks
--    - Hook execution order and chaining
--    - Middleware wrapping and chaining
--    - Error propagation through the execution chain
--
--  The former "Argument Access" and "Typed Argument Access" test sections have
--  been retired as part of EXECUTION-CONTEXT-NARROW because the APIs they
--  exercised (Get_Argument, Get_Argument_Ref, Get_Flag, Get_Option(Name),
--  Get_Option_Or, Get_Option_Values, Add_Argument, Add_Typed_Arg_Ref,
--  Has_Typed_Arg, Argument_Count) were deleted.
--  Behavioural equivalence is preserved through captured-handle tests in
--  Aclida_Handler_Captured_Arg_Access_Tests.
--
--  Requirements Verification:
--    @relation(FUNC-VAL-008)
--    @relation(FUNC-VAL-009)
--    @relation(FUNC-ECN-001)
--    @relation(FUNC-ECN-002)
--    @relation(FUNC-ECN-003)
--    @relation(FUNC-ECN-004)
--    @relation(FUNC-ECN-005)
--    @relation(FUNC-ECN-006)
--    @relation(FUNC-ECN-008)
--    @relation(FUNC-ECN-010)
--    @relation(FUNC-ECN-011)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Execution_Tests is

   --  Test fixture for execution tests
   type Execution_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Context Creation
   ---------------------------------------------------------------------------

   --  Test creating an empty context
   procedure Test_Create_Empty_Context (T : in out Execution_Test);

   --  Test creating context with command
   procedure Test_Create_Context_With_Command (T : in out Execution_Test);

   --  Test context state accessors
   procedure Test_Context_State_Accessors (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Level-Aware Option Access (FUNC-PARSE-005 retained)
   ---------------------------------------------------------------------------

   --  Test Add_Option and Option_Count on the execution context
   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Count_After_Add (T : in out Execution_Test);

   --  Test Get_Option with explicit Conflict_Strategy (retained FUNC-PARSE-005 API)
   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Access_With_Strategy (T : in out Execution_Test);

   --  Test Get_Local_Option returns value only from local level
   --  @relation(FUNC-ECN-011)
   procedure Test_Get_Local_Option (T : in out Execution_Test);

   --  Test Get_Option with strategy when option is absent returns Not-Found
   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Not_Found_Via_Strategy (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Metadata
   ---------------------------------------------------------------------------

   --  Test setting and getting metadata
   procedure Test_Metadata_Access (T : in out Execution_Test);

   --  Test metadata update
   procedure Test_Metadata_Update (T : in out Execution_Test);
   procedure Test_Metadata_Exact_Value_Non_ASCII (T : in out Execution_Test);
   procedure Test_Metadata_Key_Case_Insensitive (T : in out Execution_Test);
   procedure Test_Metadata_Fold_Matches_Backend (T : in out Execution_Test);
   procedure Test_Metadata_Full_Store_Keeps_First_Entries (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   --  Test creating empty engine
   procedure Test_Create_Engine (T : in out Execution_Test);

   --  Test attaching handler
   procedure Test_Attach_Handler (T : in out Execution_Test);

   --  Test handler replacement
   procedure Test_Handler_Replacement (T : in out Execution_Test);

   --  Test has handler check
   procedure Test_Has_Handler (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Execution
   ---------------------------------------------------------------------------

   --  Test basic handler execution
   procedure Test_Handler_Execution (T : in out Execution_Test);

   --  Test handler modifies context
   procedure Test_Handler_Modifies_Context (T : in out Execution_Test);

   --  Test execution without handler
   procedure Test_Execution_No_Handler (T : in out Execution_Test);

   --  Test the discriminated-result accessors and their guards
   procedure Test_Result_Accessors_Guard_By_Status (T : in out Execution_Test);

   --  Test that the exit-code presence is a function of Status alone
   procedure Test_Has_Exit_Code_Follows_Status (T : in out Execution_Test);

   --  Test handler sets error
   procedure Test_Handler_Error (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Pre-Run Hooks
   ---------------------------------------------------------------------------

   --  Test pre-hook execution
   procedure Test_Pre_Hook_Execution (T : in out Execution_Test);

   --  Test multiple pre-hooks (ordering by priority)
   procedure Test_Pre_Hook_Order (T : in out Execution_Test);

   --  Test global pre-hook
   procedure Test_Global_Pre_Hook (T : in out Execution_Test);

   --  Test pre-hook aborts execution
   procedure Test_Pre_Hook_Abort (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Post-Run Hooks
   ---------------------------------------------------------------------------

   --  Test post-hook execution
   procedure Test_Post_Hook_Execution (T : in out Execution_Test);

   --  Test multiple post-hooks (ordering by priority)
   procedure Test_Post_Hook_Order (T : in out Execution_Test);

   --  Test global post-hook
   procedure Test_Global_Post_Hook (T : in out Execution_Test);

   --  Test post-hooks run after handler error
   procedure Test_Post_Hook_After_Error (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Execution Order
   ---------------------------------------------------------------------------

   --  Test full hook order: pre -> handler -> post
   procedure Test_Full_Hook_Order (T : in out Execution_Test);

   --  Test mixed global and command-specific hooks
   procedure Test_Mixed_Hook_Order (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Middleware
   ---------------------------------------------------------------------------

   --  Test single middleware execution
   procedure Test_Single_Middleware (T : in out Execution_Test);

   --  Test middleware chain
   procedure Test_Middleware_Chain (T : in out Execution_Test);

   --  Test middleware wrapping
   procedure Test_Middleware_Wrapping (T : in out Execution_Test);

   --  Test global middleware
   procedure Test_Global_Middleware (T : in out Execution_Test);

   --  Test middleware error handling
   procedure Test_Middleware_Error (T : in out Execution_Test);

   --  Test middleware priority order
   procedure Test_Middleware_Priority (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Error Propagation
   ---------------------------------------------------------------------------

   --  Test error from handler
   procedure Test_Error_From_Handler (T : in out Execution_Test);

   --  Test error from middleware
   procedure Test_Error_From_Middleware (T : in out Execution_Test);

   --  Test error from post-hook
   procedure Test_Error_From_Post_Hook (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Integration
   ---------------------------------------------------------------------------

   --  Test full execution with hooks and middleware
   procedure Test_Full_Execution_Flow (T : in out Execution_Test);

   --  Test execution phases
   procedure Test_Execution_Phases (T : in out Execution_Test);

   procedure Test_Machine_Hook_Points_Hold_The_Flag (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for execution tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Execution_Tests;
