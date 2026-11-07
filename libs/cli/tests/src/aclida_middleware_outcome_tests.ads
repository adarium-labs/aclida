-------------------------------------------------------------------------------
--  Aclida_Middleware_Outcome_Tests - Pins Middleware, Predicate and Driver Outcomes
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Regression tests that pin the observable outcome of the execution chain
--  before the E-pull migration (docs/plans/studies/s1-middleware-next-2026-11.md,
--  sections 8.2, 8.6 and 11.2).
--
--  @description
--  The tests record what the current libs/cli code does in the status corners
--  of an enclosing middleware (an error or an exit code set around an inner
--  raise), in the first-failure rule at each boundary, in a precondition
--  failure raised inside a middleware frame, in a nested run started from a
--  middleware, and in the predicate stage that sits between the pre-stage and
--  the handler-stage middleware. A test that fails after the migration reports
--  a change of behaviour to be decided; it is not a test to adjust.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Middleware_Outcome_Tests is

   --  Test fixture for the middleware outcome tests
   type Outcome_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Status Corners of an Enclosing Middleware (study 8.6)
   ---------------------------------------------------------------------------

   --  An outer middleware sets an error after Next returned normally; a
   --  rejecting post hook then ends the run.
   procedure Test_Outer_Error_After_Next_Then_Post_Hook_Rejects (T : in out Outcome_Test);

   --  An outer middleware sets a non-zero exit code after its inner middleware raised.
   procedure Test_Outer_Exit_After_Inner_Raise_Is_Kept (T : in out Outcome_Test);

   --  An outer middleware sets an error after its inner middleware raised.
   procedure Test_Outer_Error_After_Inner_Raise_Is_Kept (T : in out Outcome_Test);

   --  A raise after Next, then a rejecting post hook: the raise keeps its status, the message is joined.
   procedure Test_Raise_After_Next_Rejecting_Post_Hook_Joins_Message (T : in out Outcome_Test);

   --  Two raises in one chain: the message of the first raising frame is kept.
   procedure Test_Second_Raise_Keeps_First_Message (T : in out Outcome_Test);

   --  A raise below a middleware that calls Next twice: the second call is a no-op.
   procedure Test_Next_After_Inner_Raise_Is_No_Op (T : in out Outcome_Test);

   --  A raise after Next: the frame's own error is discarded; the exit code the handler chose is kept.
   procedure Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Driver Failures and Nested Runs Inside a Chain (study 8.2)
   ---------------------------------------------------------------------------

   --  A precondition failure of Execute_Command, called from a middleware frame, is a callback error.
   procedure Test_Precondition_Failure_In_Middleware_Is_Callback_Error (T : in out Outcome_Test);

   --  A run nested in a middleware: its own raise does not change the status of the outer run.
   procedure Test_Nested_Run_Raise_Does_Not_Change_Outer_Status (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Predicates Between the Middleware Stages
   ---------------------------------------------------------------------------

   --  A failing predicate: only the pre-stage middleware ran; the handler-stage middleware, the handler and the
   --  post hooks did not.
   procedure Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware (T : in out Outcome_Test);

   --  A raising predicate: a callback error; the handler-stage middleware and the post hooks do not run.
   procedure Test_Predicate_Raise_Skips_Handler_Stage_And_Post_Hooks (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for the middleware outcome tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Middleware_Outcome_Tests;
