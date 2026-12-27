-------------------------------------------------------------------------------
--  Aclida_Middleware_Outcome_Tests - Pins Middleware, Predicate and Driver Outcomes
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Regression tests that pin the observable outcome of the execution chain
--  before the E-pull migration (docs/plans/studies/s1-middleware-next-2026-11.md,
--  sections 8.2, 8.6 and 11.2), and the first-failure-wins rule (human decision
--  2026-11-07).
--
--  @description
--  The tests record what the libs/cli code does in the status corners of an
--  enclosing middleware around a raise or an error, in the first-failure rule
--  at each boundary (raise, plain error, hook rejection), in a precondition
--  failure raised inside a middleware frame, in a nested Execute_Command started from a
--  middleware, and in the predicate stage between the pre-stage and the
--  handler-stage middleware. A test that fails after a later change reports a
--  change of behaviour to be decided; it is not a test to adjust.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Middleware_Outcome_Tests is

   --  Test fixture for the middleware outcome tests
   type Outcome_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Status Corners of an Enclosing Middleware (study 8.6)
   ---------------------------------------------------------------------------

   --  An outer middleware sets an error after Next returned normally; a
   --  rejecting post hook then ends the run. The middleware's error is kept.
   procedure Test_Outer_Error_After_Next_Then_Post_Hook_Rejects (T : in out Outcome_Test);

   --  An outer middleware sets a non-zero exit code after its inner middleware raised. The raise is the first failure.
   procedure Test_Outer_Exit_After_Inner_Raise_Does_Not_Replace_Raise (T : in out Outcome_Test);

   --  An outer middleware sets an error after its inner middleware raised. The raise is the first failure.
   procedure Test_Outer_Error_After_Inner_Raise_Does_Not_Replace_Raise (T : in out Outcome_Test);

   --  A raise after Next, then a rejecting post hook: the raise keeps its status and its message is not repeated.
   procedure Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message (T : in out Outcome_Test);

   --  Two raises in one chain: the message of the first raising frame is kept.
   procedure Test_Second_Raise_Keeps_First_Message (T : in out Outcome_Test);

   --  A raise below a middleware that calls Next twice: the second call is a no-op.
   procedure Test_Next_After_Inner_Raise_Is_No_Op (T : in out Outcome_Test);

   --  A raise after Next: the frame's own error is discarded; the exit code the handler chose is kept.
   procedure Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - First Failure Wins for Plain Errors and Rejections (human decision 2026-11-07)
   ---------------------------------------------------------------------------

   --  A handler error, then a rejecting post hook: the handler's status is kept.
   procedure Test_Handler_Error_Then_Post_Hook_Rejects_Keeps_Handler_Status (T : in out Outcome_Test);

   --  A post hook sets an error, then a later post hook rejects: the post hook's error is kept.
   procedure Test_Post_Hook_Error_Then_Rejection_Keeps_First_Error (T : in out Outcome_Test);

   --  A pre hook sets an error, then a later pre hook rejects with its own text: the first error is kept, and the
   --  rejection is reported after "; ".
   procedure Test_Pre_Hook_Error_Then_Rejection_Keeps_First_Error (T : in out Outcome_Test);

   --  A middleware error, then a handler error in the same chain: the middleware's error is kept.
   procedure Test_Middleware_Error_Then_Handler_Error_Keeps_First_Error (T : in out Outcome_Test);

   --  known limitation, pinned for E-pull migration (human decision 2026-11-07): an outer middleware's error before its
   --  Next is overwritten in exit code by the handler's exit code 4; the message is kept. Records today's behaviour.
   procedure Test_Outer_Error_Then_Handler_Exit_Is_Frozen (T : in out Outcome_Test);

   --  A handler error, then an outer middleware error: the handler's error is kept.
   procedure Test_Handler_Error_Then_Outer_Error_Keeps_First_Error (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Driver Failures and Nested Execute_Command Inside a Chain (study 8.2)
   ---------------------------------------------------------------------------

   --  A middleware sets an exit code after its Next, below which a failure was recorded: the exit code stays frozen.
   procedure Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen (T : in out Outcome_Test);

   --  Next succeeds with no failure below it; the middleware then sets an error and exit code 4. The exit code is the
   --  frame's own choice, not frozen (review of acebdf9, point 1).
   procedure Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit (T : in out Outcome_Test);

   --  A post hook sets an error and then an exit code after the handler's error: the exit code stays frozen at 1.
   procedure Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen (T : in out Outcome_Test);

   --  A later plain error that a post hook sets and does not reject is reported after the first error.
   procedure Test_Later_Plain_Error_Text_Is_Reported_After_First (T : in out Outcome_Test);

   --  A rejection after a later plain error reports its text after both.
   procedure Test_Later_Rejection_Text_Joins_Later_Plain_Errors (T : in out Outcome_Test);

   --  A later error that repeats a recorded text is not reported twice.
   procedure Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated (T : in out Outcome_Test);

   --  A non-zero exit code chosen before a raise is kept, and the raise stays observable by the post hooks.
   procedure Test_Predicate_Raise_Keeps_Exit_And_Is_Observed (T : in out Outcome_Test);

   --  A post hook that clears the error state keeps the first failure; the later error is appended.
   procedure Test_Post_Hook_Clear_Error_Keeps_First_Failure (T : in out Outcome_Test);

   --  A middleware after its Next that clears the error state keeps the first failure.
   procedure Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure (T : in out Outcome_Test);

   --  A rejecting hook that sets no text reports the default rejection text after the first failure, once.
   procedure Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once (T : in out Outcome_Test);

   --  A rejecting hook that sets its own text reports it once, after the first failure.
   procedure Test_Rejection_With_Own_Text_After_Failure_Appends_Once (T : in out Outcome_Test);

   --  A later text equal to a part of an earlier one is still reported.
   procedure Test_Later_Text_Equal_To_A_Part_Is_Appended (T : in out Outcome_Test);

   --  A precondition failure of Execute_Command, called from a middleware frame, is a callback error.
   procedure Test_Precondition_Failure_In_Middleware_Is_Callback_Error (T : in out Outcome_Test);

   --  An Execute_Command nested in a middleware: its own raise does not change the status of the outer run.
   procedure Test_Nested_Run_Raise_Does_Not_Change_Outer_Status (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Predicates Between the Middleware Stages
   ---------------------------------------------------------------------------

   --  A failing predicate: only the pre-stage middleware ran; the handler-stage middleware, the handler and the
   --  post hooks did not.
   procedure Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware (T : in out Outcome_Test);

   --  A raising predicate is a raise: the handler-stage middleware and the handler do not run; the post hooks do,
   --  and observe the callback error (human decision 2026-11-07).
   procedure Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler (T : in out Outcome_Test);

   --  Driver pins (E-pull steps 3 and 4): a failure while the message of a raise is built propagates unchanged.
   procedure Test_Raise_Message_Failure_Propagates_Unchanged (T : in out Outcome_Test);

   --  Driver pins (E-pull step 5): a user assertion in a frame is a callback error; a driver fault propagates.
   procedure Test_User_Assertion_In_Middleware_Is_Callback_Error (T : in out Outcome_Test);
   procedure Test_User_Assertion_In_Handler_Is_Callback_Error (T : in out Outcome_Test);
   procedure Test_Raised_Message_Round_Trips_UTF_8 (T : in out Outcome_Test);
   procedure Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame (T : in out Outcome_Test);
   procedure Test_Assertion_In_Message_Construction_Propagates_Unchanged (T : in out Outcome_Test);

   --  Driver pins: the checkpoint of the latest completed Next, with a raise between two Next calls.
   procedure Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between (T : in out Outcome_Test);

   --  Driver pins: a diagnostic reported before a Next is kept after a raise below it.
   procedure Test_Diagnostic_Before_Next_Survives_Raise_Below (T : in out Outcome_Test);

   --  Driver checks (KI-048 P7b-2): each wrapper, given a precondition no driver path breaks, raises Driver_Fault.
   procedure Test_Driver_Fault_In_Handler_Propagates_Unchanged (T : in out Outcome_Test);
   procedure Test_Driver_Next_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Chain_Next_Not_Running_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Chain_Next_Dead_Token_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Frame_Returned_Frame_Zero_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Stage_Done_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Report_Predicate_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Report_Hooks_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Add_Null_Middleware_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Add_Full_Chain_Is_Driver_Fault (T : in out Outcome_Test);
   procedure Test_Driver_Settle_Divergent_Status_Is_Driver_Fault (T : in out Outcome_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for the middleware outcome tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Middleware_Outcome_Tests;
