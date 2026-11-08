-------------------------------------------------------------------------------
--  Aclida_Execution_Machine_Tests - Traces of the Execution Machine (E-pull core)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Pure traces of Aclida.CLI.Execution_Machine: the test plays the driver,
--  reports the observed outcomes, and checks the next action and the outcome.
--
--  @description
--  The traces mirror the middleware and error-propagation scenarios of
--  Aclida_Middleware_Outcome_Tests and the spike S1 (docs/plans/studies/
--  s1-middleware-next-2026-11.md, section 6). They check the sequencing
--  (prerequisites, pre hooks, middleware frames, handler, post hooks), the
--  one-shot continuation, the liveness of tokens, the freeze of a failure
--  written during a Next, and first-failure-wins. No libs/cli execution runs
--  here: the machine has no text and no user code.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Execution_Machine_Tests is

   type Machine_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Sequencing

   --  No handler attached: the run stops at once with No_Handler.
   procedure Test_No_Handler_Stops_At_Once (T : in out Machine_Test);

   --  No middleware, no predicate, no hook: the run succeeds after the handler.
   procedure Test_Plain_Run_Succeeds_After_Handler (T : in out Machine_Test);

   --  Predicates are evaluated in order, and the handler stage is requested only after every one holds.
   procedure Test_Predicates_Hold_In_Order_Before_Handler (T : in out Machine_Test);

   --  A predicate that does not hold stops the run before the pre hooks and the handler.
   procedure Test_Prerequisite_Rejection_Stops_Before_Hooks (T : in out Machine_Test);

   --  A raising predicate skips the pre hooks and the handler; the post hooks run and the run is a callback error.
   procedure Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler (T : in out Machine_Test);

   --  The hooks of a point run with the freeze flag of the hook held (In_Hook) and released after it.
   procedure Test_In_Hook_Held_Only_During_A_Hook_Point (T : in out Machine_Test);

   ---------------------------------------------------------------------------
   --  Middleware frames and the one-shot continuation

   --  A raise in the pre stage stops the run; the post hooks do not run.
   procedure Test_Pre_Stage_Raise_Stops_Without_Post_Hooks (T : in out Machine_Test);

   --  An error (no raise) in the pre stage is a middleware error; the run stops.
   procedure Test_Pre_Stage_Error_Stops_With_Middleware_Error (T : in out Machine_Test);

   --  A handler raise is a callback error after the post hooks (the failure is the raise, exit 3).
   procedure Test_Handler_Stage_Raise_Runs_Post_Hooks_Then_Callback_Error (T : in out Machine_Test);

   --  A second Next from a frame is a no-op: the machine does not change.
   procedure Test_One_Shot_Next_Is_Noop (T : in out Machine_Test);

   --  Frames are returned innermost first (LIFO): the activation goes back one frame at each return.
   procedure Test_Frames_Return_Innermost_First (T : in out Machine_Test);

   --  A middleware raise after its Next keeps the outcome of the chain below it (the checkpoint).
   procedure Test_Raise_After_Next_Keeps_Checkpoint (T : in out Machine_Test);

   --  An outer error written after an inner raise does not replace the raise (first failure wins).
   procedure Test_Outer_Error_After_Inner_Raise_Is_Not_Kept (T : in out Machine_Test);

   --  A token of a frame that returned is not live; the token of the running frame is.
   procedure Test_Stale_Token_Is_Not_Live (T : in out Machine_Test);

   ---------------------------------------------------------------------------
   --  Status corners

   --  Known limitation (pinned, c7f4fe7d): an error written before Next, then the handler's exit code 4: the run ends
   --  with exit 4 as a middleware error. The failure was not frozen.
   procedure Test_Outer_Error_Before_Next_Then_Exit_Four_Overwrites (T : in out Machine_Test);

   --  A failure written during a middleware's Next freezes the frame's exit code (Frozen flag).
   procedure Test_Failure_During_Next_Freezes_Exit (T : in out Machine_Test);

   --  A rejecting post hook after a middleware error keeps the middleware error, not a post hook error.
   procedure Test_Post_Hook_Rejection_After_Failure_Keeps_Recorded (T : in out Machine_Test);

   --  A post-hook raise on a clean run is a callback error with exit 3; the run keeps it.
   procedure Test_Post_Hook_Raise_On_Clean_Run_Is_Callback_Error (T : in out Machine_Test);

   --  A pre-hook raise is a callback error; the post hooks do not run.
   procedure Test_Pre_Hook_Raise_Is_Callback_Error_Without_Post_Hooks (T : in out Machine_Test);

   --  A pre hook that rejects is a pre-hook rejection (no exit code of its own).
   procedure Test_Pre_Hook_Rejection_Is_Pre_Hook_Rejected (T : in out Machine_Test);

   --  A post-hook rejection on a clean run is a post-hook rejection.
   procedure Test_Post_Hook_Rejection_Is_Post_Hook_Rejected (T : in out Machine_Test);

   --  A handler error with a handler-stage middleware is a middleware error (Had_Stage_Middleware).
   procedure Test_Handler_Error_With_Stage_Middleware_Is_Middleware_Error (T : in out Machine_Test);

   --  A successful run with a non-zero exit code after the pre stage ends with that exit code.
   procedure Test_Should_Exit_After_Pre_Stage_Is_Success (T : in out Machine_Test);

   --  Two runs are independent: no state is shared between machines.
   procedure Test_Two_Runs_Are_Independent (T : in out Machine_Test);

   ---------------------------------------------------------------------------
   --  Test Suite

   --  A pre-hook rejection after a failure recorded before the hooks is a pre-hook error (prior failure).
   procedure Test_Pre_Hook_Rejection_After_Failure_Is_Pre_Hook_Error (T : in out Machine_Test);

   --  A post-hook raise after a failure recorded by the handler keeps the handler's status and exit code.
   procedure Test_Post_Hook_Raise_After_Failure_Keeps_Recorded_Status (T : in out Machine_Test);

   --  A handler-stage exit request with no failure recorded is a success with the requested exit code.
   procedure Test_Handler_Exit_Request_Without_Failure_Is_Success (T : in out Machine_Test);

   --  A pre-stage raise after an inner middleware recorded a failure is a middleware error (prior failure).
   procedure Test_Pre_Stage_Raise_After_Failure_Is_Middleware_Error (T : in out Machine_Test);

   --  Exception states (llr_1_cmd.32, .37, .38, .40, .42): the raise with a non-zero exit code keeps that code.
   procedure Test_Predicate_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test);
   procedure Test_Pre_Hook_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test);
   procedure Test_Post_Hook_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test);
   procedure Test_Pre_Stage_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test);
   procedure Test_Handler_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test);

   --  Exception states: the raise after a recorded error is the recorded error's status (middleware error).
   procedure Test_Predicate_Raise_After_Recorded_Error_Is_Middleware_Error (T : in out Machine_Test);
   procedure Test_Pre_Hook_Raise_After_Recorded_Error_Is_Middleware_Error (T : in out Machine_Test);
   --  Handler raise after an earlier error: pins the main outcome (Set_Phase Handler clears the error phase).
   procedure Test_Handler_Raise_After_Earlier_Error_Keeps_Main_Outcome (T : in out Machine_Test);

   --  A stage without a handler ends its chain after its middleware (llr_1_cmd.29).
   procedure Test_Stage_Without_Handler_Ends_At_Chain_End (T : in out Machine_Test);

   --  Returns the test suite of the execution machine traces.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Execution_Machine_Tests;
