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
--  This package provides unit tests covering all execution functionality:
--    - Context creation and value access
--    - Handler attachment and execution
--    - Pre-run and post-run hooks
--    - Hook execution order and chaining
--    - Middleware wrapping and chaining
--    - Error propagation through the execution chain
--
--  Requirements Verification:
--    @relation(FUNC-VAL-008) @relation(FUNC-VAL-009)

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
   --  Test Cases - Argument Access
   ---------------------------------------------------------------------------

   --  Test adding and retrieving arguments by name
   procedure Test_Argument_By_Name (T : in out Execution_Test);

   --  Test retrieving arguments by index
   procedure Test_Argument_By_Index (T : in out Execution_Test);

   --  Test argument not found
   procedure Test_Argument_Not_Found (T : in out Execution_Test);

   --  Test argument with default
   procedure Test_Argument_With_Default (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Access
   ---------------------------------------------------------------------------

   --  Test adding and retrieving options
   procedure Test_Option_Access (T : in out Execution_Test);

   --  Test flag access
   procedure Test_Flag_Access (T : in out Execution_Test);

   --  Test short flag lookup resolves to long name
   procedure Test_Short_Flag_Lookup_By_Long_Name (T : in out Execution_Test);

   --  Test short flag lookup by single character
   procedure Test_Short_Flag_Lookup_By_Char (T : in out Execution_Test);

   --  Test flag with only long name (no short)
   procedure Test_Flag_Long_Name_Only (T : in out Execution_Test);

   --  Test multiple flags with short/long name combinations
   procedure Test_Multiple_Flags_Short_Long (T : in out Execution_Test);

   --  Test option not found
   procedure Test_Option_Not_Found (T : in out Execution_Test);

   --  Test option with default
   procedure Test_Option_With_Default (T : in out Execution_Test);

   --  Test multi-value option
   procedure Test_Multi_Value_Option (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Typed Argument Access
   ---------------------------------------------------------------------------

   --  Test adding and retrieving typed argument references
   procedure Test_Typed_Arg_Access (T : in out Execution_Test);

   --  Test typed argument with default value
   procedure Test_Typed_Arg_Default_Value (T : in out Execution_Test);

   --  Test Has_Typed_Arg check
   procedure Test_Has_Typed_Arg (T : in out Execution_Test);

   --  Test typed argument not found returns null
   procedure Test_Typed_Arg_Not_Found (T : in out Execution_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Metadata
   ---------------------------------------------------------------------------

   --  Test setting and getting metadata
   procedure Test_Metadata_Access (T : in out Execution_Test);

   --  Test metadata update
   procedure Test_Metadata_Update (T : in out Execution_Test);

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

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for execution tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Execution_Tests;
