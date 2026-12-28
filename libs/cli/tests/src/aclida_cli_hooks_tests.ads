--------------------------------------------------------------------------------
--  Aclida_CLI_Hooks_Tests - Unit Tests for Expanded Hook Points
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HOOK-001) -- Parse-time hooks (On_Pre_Parse)
--    @relation(FUNC-HOOK-002) -- Validation-time hooks (On_Validation_Success)
--    @relation(FUNC-HOOK-003) -- Named hook points
--    @relation(FUNC-HOOK-004) -- Hook result propagation
--    @relation(FUNC-HOOK-005) -- SPARK-compatible hook state
--    @relation(FUNC-HOOK-006) -- Global lifecycle hooks
--    @relation(FUNC-HOOK-007) -- Hook composition and deterministic ordering

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Hooks package and the
--  expanded hook-point infrastructure in Aclida.CLI.Execution.
--
--  @description
--  This package provides unit tests covering the expanded hook points feature:
--    - Hook point enumeration (Hook_Point_Name) completeness and values
--    - Hook_Result enumeration values and control flow semantics
--    - Hook_Context scope-limited key-value store
--    - Hook registration (per-command and global) via Hook_Vector operations
--    - Deterministic priority ordering and registration-order tie-breaking
--    - Short-circuit vs. always-run semantics by hook point category
--    - Global lifecycle hook descriptors (On_Initialize, On_Finalize)
--    - SPARK compatibility (closed registry: private hook vector and entry)
--    - Backward compatibility (Pre_Run_Hook / Post_Run_Hook subtypes)
--    - Declared hook-rejection exit status at all six rejection points
--      (llr_3_hooks.14), plain and sysexits, with the hook message on stderr

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_CLI_Hooks_Tests is

   --  Test fixture for hook point tests
   type Hooks_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Point Enumeration (FUNC-HOOK-003)
   ---------------------------------------------------------------------------

   --  Test that Hook_Point_Name has exactly 10 enumeration values
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_Count (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Initialize
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006)
   procedure Test_Hook_Point_Name_On_Initialize (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Pre_Parse
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-001)
   procedure Test_Hook_Point_Name_On_Pre_Parse (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Post_Parse
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Post_Parse (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Validation_Success
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-002)
   procedure Test_Hook_Point_Name_On_Validation_Success (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Validation_Failure
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Validation_Failure (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Command_Not_Found
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Command_Not_Found (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Parse_Error
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Parse_Error (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Pre_Handler
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Pre_Handler (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Post_Handler
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Post_Handler (T : in out Hooks_Test);

   --  Test that Hook_Point_Name contains On_Finalize
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006)
   procedure Test_Hook_Point_Name_On_Finalize (T : in out Hooks_Test);

   --  Test that Get_Hook_Point_Count returns 10
   --  @relation(FUNC-HOOK-003)
   procedure Test_Get_Hook_Point_Count (T : in out Hooks_Test);

   --  Test that Hook_Point_Name enumeration order follows execution pipeline
   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_Pipeline_Order (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Result (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  Test that Hook_Result has Hook_Continue value
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Continue (T : in out Hooks_Test);

   --  Test that Hook_Result has Hook_Short_Circuit value
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Short_Circuit (T : in out Hooks_Test);

   --  Test that Hook_Result has Hook_Error value
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Error (T : in out Hooks_Test);

   --  Test Hook_Result enumeration completeness (has exactly 3 values)
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Enumerations (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Context (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  Test creating an empty Hook_Context
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Empty (T : in out Hooks_Test);

   --  Test inserting and retrieving entries in Hook_Context
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Insert_And_Retrieve (T : in out Hooks_Test);

   --  Test Hook_Context_Equal matches by key only
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Equal_By_Key (T : in out Hooks_Test);

   --  Non-ASCII round trips of the callback boundary (ADR-0045)
   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Carries_Non_ASCII_Between_Hooks (T : in out Hooks_Test);
   procedure Test_Hook_Error_Text_Keeps_Non_ASCII_Message (T : in out Hooks_Test);
   procedure Test_Hook_Handle_Callback_Text_Non_ASCII (T : in out Hooks_Test);
   procedure Test_Legacy_Pre_Hook_Callback_Text_Non_ASCII (T : in out Hooks_Test);
   procedure Test_Legacy_Post_Hook_Callback_Text_Non_ASCII (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Registration (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Test registering a per-command hook via Register_Hook_In_Vector
   --  @relation(FUNC-HOOK-007)
   procedure Test_Register_Hook_In_Vector_Increments_Count (T : in out Hooks_Test);

   --  Test registering a global hook via Register_Global_Hook_In_Vector
   --  @relation(FUNC-HOOK-007)
   procedure Test_Register_Global_Hook_In_Vector_Increments_Count (T : in out Hooks_Test);

   --  Test Hook_Count_In_Vector returns 0 for empty vector
   --  @relation(FUNC-HOOK-007)
   procedure Test_Hook_Count_Empty_Vector (T : in out Hooks_Test);

   --  Test that multiple hooks at same point increase count
   --  @relation(FUNC-HOOK-007)
   procedure Test_Multiple_Hooks_Same_Point (T : in out Hooks_Test);

   --  Test that hooks at different points are counted separately
   --  @relation(FUNC-HOOK-007)
   procedure Test_Hooks_Different_Points_Counted_Separately (T : in out Hooks_Test);

   --  Test Is_Global_Hook_Registered_In_Vector returns True for global hook
   --  @relation(FUNC-HOOK-007)
   procedure Test_Is_Global_Hook_Registered_True (T : in out Hooks_Test);

   --  Test Is_Global_Hook_Registered_In_Vector returns False for per-command hook
   --  @relation(FUNC-HOOK-007)
   procedure Test_Is_Global_Hook_Registered_False_For_Per_Command (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Deterministic Ordering (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Test that hooks with lower priority execute first (ascending order)
   --  @relation(FUNC-HOOK-007)
   procedure Test_Hook_Priority_Ordering (T : in out Hooks_Test);

   --  Test that hooks with equal priority maintain registration order
   --  @relation(FUNC-HOOK-007)
   procedure Test_Hook_Registration_Order_Tiebreaking (T : in out Hooks_Test);

   --  Test global hooks execute before per-command hooks at same priority
   --  @relation(FUNC-HOOK-007)
   procedure Test_Global_Before_Per_Command_Same_Priority (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Short-Circuit Semantics (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Test Lifecycle points stop on Hook_Error
   --  @relation(FUNC-HOOK-007)
   procedure Test_Lifecycle_Stops_On_Error (T : in out Hooks_Test);

   --  Test Lifecycle points stop on Hook_Short_Circuit
   --  @relation(FUNC-HOOK-007)
   procedure Test_Lifecycle_Stops_On_Short_Circuit (T : in out Hooks_Test);

   --  Test Event points run all hooks regardless of result
   --  @relation(FUNC-HOOK-007)
   procedure Test_Event_Runs_All_Hooks (T : in out Hooks_Test);

   --  Test Guaranteed points stop only on Hook_Error (Short_Circuit = Continue)
   --  @relation(FUNC-HOOK-007)
   procedure Test_Guaranteed_Stops_Only_On_Error (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Global Lifecycle Hooks (FUNC-HOOK-006)
   ---------------------------------------------------------------------------

   --  Test On_Initialize descriptor has category Guaranteed
   --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Test_On_Initialize_Descriptor_Category (T : in out Hooks_Test);

   --  Test On_Finalize descriptor has category Guaranteed
   --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Test_On_Finalize_Descriptor_Category (T : in out Hooks_Test);

   --  Test On_Initialize descriptor Runs_On_Error is False
   --  @relation(FUNC-HOOK-006)
   procedure Test_On_Initialize_Descriptor_No_Error (T : in out Hooks_Test);

   --  Test On_Finalize descriptor Runs_On_Error is True
   --  @relation(FUNC-HOOK-006)
   procedure Test_On_Finalize_Descriptor_Runs_On_Error (T : in out Hooks_Test);

   --  Test On_Pre_Parse descriptor Receives_Raw_Args is True
   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-007)
   procedure Test_On_Pre_Parse_Receives_Raw_Args (T : in out Hooks_Test);

   --  Test error-condition points have category Event
   --  @relation(FUNC-HOOK-007)
   procedure Test_Error_Points_Are_Event_Category (T : in out Hooks_Test);

   --  Test lifecycle points (On_Post_Parse, On_Validation_Success) have
   --  category Lifecycle
   --  @relation(FUNC-HOOK-007)
   procedure Test_Lifecycle_Points_Category (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - SPARK Compatibility (FUNC-HOOK-005)
   ---------------------------------------------------------------------------

   --  Test that a legacy pre entry registered globally is not reported as a
   --  global named hook (llr_3_hooks.15: the registry is closed)
   --  @relation(FUNC-HOOK-005)
   procedure Test_Legacy_Global_Entry_Is_Not_Named_Global (T : in out Hooks_Test);

   --  A named global entry, a legacy pre entry and a legacy post entry in one
   --  registry: each callback runs only for its own kind (llr_3_hooks.17)
   --  @relation(FUNC-HOOK-005)
   procedure Test_Entry_Handle_Selected_By_Kind (T : in out Hooks_Test);

   --  Test that Hook_Vector is a formal container (SPARK.Containers.Formal.Vectors)
   --  @relation(FUNC-HOOK-005)
   procedure Test_Hook_Vector_Is_Formal_Container (T : in out Hooks_Test);

   --  Test Hook_Context is a formal container (SPARK.Containers.Formal.Vectors)
   --  @relation(FUNC-HOOK-005)
   procedure Test_Hook_Context_Is_Formal_Container (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Backward Compatibility
   ---------------------------------------------------------------------------

   --  Test that Pre_Run_Hook subtype exists in Execution package
   --  @relation(FUNC-HOOK-003) @relation(FUNC-CMD-004)
   procedure Test_Pre_Run_Hook_Subtype_Exists (T : in out Hooks_Test);

   --  Test that Post_Run_Hook subtype exists in Execution package
   --  @relation(FUNC-HOOK-003) @relation(FUNC-CMD-004)
   procedure Test_Post_Run_Hook_Subtype_Exists (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Rejection Exit Status (llr_3_hooks.14)
   ---------------------------------------------------------------------------

   --  A hook Error at On_Initialize exits with the declared hook-rejection code
   procedure Test_Hook_Rejection_On_Initialize (T : in out Hooks_Test);

   --  A hook Error at On_Pre_Parse exits with the declared code and prints
   --  its message on stderr
   procedure Test_Hook_Rejection_On_Pre_Parse_Prints_Message (T : in out Hooks_Test);

   --  A hook Error at On_Post_Parse exits with the declared code
   procedure Test_Hook_Rejection_On_Post_Parse (T : in out Hooks_Test);

   --  A hook Error at On_Validation_Success exits with the declared code
   procedure Test_Hook_Rejection_On_Validation_Success (T : in out Hooks_Test);

   --  A hook Error at On_Pre_Handler exits with the declared code
   procedure Test_Hook_Rejection_On_Pre_Handler (T : in out Hooks_Test);

   --  A hook Error at On_Post_Handler exits with the declared code
   procedure Test_Hook_Rejection_On_Post_Handler (T : in out Hooks_Test);

   --  Under Style_Sysexits the hook-rejection code is 78 (EX_CONFIG), still
   --  distinct from the 64 (EX_USAGE) usage-error code
   procedure Test_Hook_Rejection_Sysexits_Is_78 (T : in out Hooks_Test);

   --  A Short_Circuit at a parse point still ends the run with the hook code
   --  but prints nothing (no message)
   procedure Test_Hook_Rejection_Short_Circuit_No_Message (T : in out Hooks_Test);

   --  A hook that wrote an empty error supplied no message: the default text of the point is shown
   procedure Test_Short_Circuit_Empty_Hook_Message_Prints_Generic (T : in out Hooks_Test);

   --  A Short_Circuit at On_Pre_Handler is unchanged: the run proceeds
   procedure Test_Hook_Short_Circuit_Pre_Handler_Proceeds (T : in out Hooks_Test);

   --  RR0-F1: an application declaration of 78 (a reserved framework code)
   --  must not disable the sysexits hook-rejection code
   procedure Test_Explicit_78_Then_Hook_Still_Exits_78 (T : in out Hooks_Test);

   --  UC-F1: an application declaration of 64 (a reserved framework code)
   --  must not disable the sysexits usage-error code
   procedure Test_Explicit_64_Then_Usage_Still_Exits_64 (T : in out Hooks_Test);

   --  Switching Plain -> Sysexits -> None re-selects the framework's own
   --  usage and hook-rejection codes each time (llr_7_exit_codes.16)
   procedure Test_Style_Switch_Usage_And_Hook_Codes (T : in out Hooks_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for hook point tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_CLI_Hooks_Tests;
