-------------------------------------------------------------------------------
--  Aclida_CLI_Prerequisites_Tests - Unit Tests for Command Prerequisites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CMD-016)
--    @relation(FUNC-CMD-017)
--    @relation(FUNC-CMD-018)
--    @relation(FUNC-CMD-019)
--    @relation(FUNC-CMD-020)
--    @relation(FUNC-CMD-021)

--  @summary
--  TDD test suite for declarative command prerequisites.
--
--  @description
--  This package provides AUnit tests covering the prerequisites contract:
--    - Declarative registration on commands and subcommands
--    - Builder coverage for all supported prerequisite kinds
--    - Ordered evaluation and short-circuit behaviour
--    - Failure message propagation and execution integration
--    - Middleware bypass support and SPARK-compatible predicates

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_CLI_Prerequisites_Tests is

   type Prerequisites_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Registration (FUNC-CMD-016)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-016)
   procedure Test_Add_Prerequisite_Registers_In_Order (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-016)
   procedure Test_Prerequisites_Are_Associated_With_Specific_Commands (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Prerequisite Kinds (FUNC-CMD-017)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-017)
   procedure Test_Metadata_Prerequisite_Builders (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-017)
   procedure Test_Filesystem_Prerequisite_Builders (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-017)
   procedure Test_Environment_Prerequisite_Builders (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-017)
   procedure Test_Predicate_Prerequisite_Builder (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Evaluation Order (FUNC-CMD-018)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Chain_Uses_Registration_Order (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Chain_Short_Circuits_On_Failure (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Predicate_Record_Without_Registration_Is_Not_Satisfied (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Predicate_Calls_Only_The_Named_Predicate (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Pre_Stage_Command_Swap_To_Fewer_Prerequisites_Uses_Current_Command (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Pre_Stage_Command_Swap_To_More_Prerequisites_Uses_Current_Command (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-018)
   procedure Test_Raising_Predicate_Is_Callback_Raised (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-020)
   procedure Test_Raising_Predicate_Exits_Internal (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-020)
   procedure Test_Raising_Predicate_Run_Reports_Callback_Error (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Failure Reporting (FUNC-CMD-019)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-019)
   procedure Test_Custom_Failure_Message_Is_Reported (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-019)
   procedure Test_Default_Failure_Message_Is_Informative (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-019)
   procedure Test_Prerequisite_Failure_Message_Round_Trips_UTF_8 (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-019)
   procedure Test_Non_ASCII_Failure_Message_Is_Reported_Verbatim (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-019)
   procedure Test_Non_ASCII_Default_Failure_Message_Is_Reported (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Execution Integration (FUNC-CMD-020)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-020)
   --  @relation(FUNC-CMD-019)
   procedure Test_Execution_Prerequisite_Failure_Stops_Pre_Hooks_And_Handler (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-020)
   procedure Test_Phase_Order_Places_Prerequisites_Between_Validation_And_Pre_Hooks (T : in out Prerequisites_Test);

   --  @relation(FUNC-CMD-020)
   procedure Test_Pre_Prerequisite_Middleware_Can_Bypass_Checks (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - SPARK Compatibility (FUNC-CMD-021)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-021)
   procedure Test_Spark_Compatible_Predicate_Is_Represented (T : in out Prerequisites_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_CLI_Prerequisites_Tests;
