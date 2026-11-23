-------------------------------------------------------------------------------
--  Aclida_Execution_Machine_Tests - Traces of the Execution Machine (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Execution_Machine;

package body Aclida_Execution_Machine_Tests is

   use AUnit.Assertions;

   package EM renames Aclida.CLI.Execution_Machine;

   use type EM.Action_Kind;
   use type EM.Stop_Status;
   use type EM.Hook_Point;
   use type EM.Restore_Choice;
   use type EM.Stage_Kind;
   use type EM.Machine;

   package Caller is new AUnit.Test_Caller (Machine_Test);

   ---------------------------------------------------------------------------
   --  Helpers

   function Obs
     (Phase       : EM.Run_Phase := EM.Phase_Other;
      Exit_Code   : Integer := 0;
      Should_Exit : Boolean := False;
      Writes      : EM.Write_Count := 0;
      Recorded    : Boolean := False) return EM.Observed
   is ((Phase            => Phase,
        Exit_Code        => Exit_Code,
        Should_Exit      => Should_Exit,
        Writes           => Writes,
        Message_Recorded => Recorded));

   --  The next action is Kind (and the stage, when given).
   procedure Expect_Kind (Act : EM.Action; Kind : EM.Action_Kind; Message : String) is
   begin
      Assert (Act.Kind = Kind, Message & "; got " & EM.Action_Kind'Image (Act.Kind));
   end Expect_Kind;

   --  Chain_Next of the machine; its action is widened to EM.Action, the type the tests compare.
   procedure Chain_Next
     (Run : in out EM.Machine; Continuation : EM.Token; Observed_In : EM.Observed; Act : out EM.Action)
   is
      Chain : EM.Chain_Action;
   begin
      EM.Chain_Next (Run, Continuation, Observed_In, Chain);
      Act := (Kind => Chain.Kind, Frame => Chain.Frame, others => <>);
   end Chain_Next;

   --  The run stops with the given outcome.
   procedure Expect_Stop
     (Run : in out EM.Machine; Status : EM.Stop_Status; Exit_Code : Integer; Raised : Boolean; Message : String)
   is
      Act : EM.Action;
   begin
      EM.Next (Run, Act);
      Assert
        (Act.Kind = EM.Stop
         and then Act.Result.Status = Status
         and then Act.Result.Exit_Code = Exit_Code
         and then Act.Result.Callback_Raised = Raised,
         Message
         & "; got kind "
         & EM.Action_Kind'Image (Act.Kind)
         & " status "
         & EM.Stop_Status'Image (Act.Result.Status)
         & " exit"
         & Integer'Image (Act.Result.Exit_Code));
   end Expect_Stop;

   --  Start a run with no middleware, no predicate and no hook, and the stage
   --  entry of the pre stage done (Chain_End) and the stage handed to predicates.
   procedure Start_Plain
     (Run             : out EM.Machine;
      Handler_Count   : EM.Middleware_Count := 0;
      Pre_Count       : EM.Middleware_Count := 0;
      Predicate_Total : EM.Predicate_Count := 0;
      Initial         : EM.Observed := (others => <>))
   is
      Act : EM.Action;
   begin
      EM.Start (Run, True, Pre_Count, Handler_Count, Initial);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Stage, "the pre stage starts");
      Chain_Next (Run, EM.Token_Of (Run, 0), Initial, Act);
      if Pre_Count = 0 then
         Expect_Kind (Act, EM.Chain_End, "an empty pre stage ends at once");
      end if;
      EM.Stage_Done (Run, Initial, Predicate_Total);
   end Start_Plain;

   --  From the end of the pre stage, through the pre hooks, to the start of the handler stage.
   procedure Enter_Handler_Stage (Run : in out EM.Machine) is
      Act : EM.Action;
   begin
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the pre hooks run before the handler stage");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Stage, "the handler stage starts");
      Assert (Act.Stage = EM.Stage_Handler_Chain, "the stage is the handler stage");
   end Enter_Handler_Stage;

   --  Run the handler of a stage that has no middleware: the stage entry is frame 0 and
   --  the handler is frame 1. Returns the observed state after the handler.
   procedure Run_Handler_Only (Run : in out EM.Machine; Observed : EM.Observed; Result : EM.Frame_Result) is
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Stage, "the handler stage starts");
      Chain_Next (Run, EM.Token_Of (Run, 0), Observed, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler is the frame after the stage entry");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), Result, Observed, True, Restore);
      EM.Stage_Done (Run, Observed, 0);
   end Run_Handler_Only;

   ---------------------------------------------------------------------------
   --  Sequencing

   procedure Test_No_Handler_Stops_At_Once (T : in out Machine_Test) is
      --@covers llr_1_cmd.45
      pragma Unreferenced (T);
      Run : EM.Machine;
   begin
      EM.Start (Run, False, 0, 0, Obs);
      Expect_Stop (Run, EM.No_Handler, 0, False, "no handler stops with No_Handler");
   end Test_No_Handler_Stops_At_Once;

   procedure Test_Plain_Run_Succeeds_After_Handler (T : in out Machine_Test) is
      --@covers llr_1_cmd.29
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "no predicate: the pre hooks run");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Run_Handler_Only (Run, Obs, EM.Returned);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after the handler");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Expect_Stop (Run, EM.Success, 0, False, "a plain run succeeds");
   end Test_Plain_Run_Succeeds_After_Handler;

   procedure Test_Predicates_Hold_In_Order_Before_Handler (T : in out Machine_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Predicate_Total => 2);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the first predicate");
      Assert (Act.Predicate = 1, "predicates are numbered from 1");
      EM.Report_Predicate (Run, EM.Predicate_Holds, Obs, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the second predicate after the first holds");
      Assert (Act.Predicate = 2, "the second predicate is numbered 2");
      EM.Report_Predicate (Run, EM.Predicate_Holds, Obs, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "every predicate holds: the pre hooks, then the handler");
   end Test_Predicates_Hold_In_Order_Before_Handler;

   procedure Test_Prerequisite_Rejection_Stops_Before_Hooks (T : in out Machine_Test) is
      --@covers llr_1_cmd.31
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the predicate is evaluated");
      EM.Report_Predicate (Run, EM.Predicate_Not_Holds, Obs, True);
      --  The rejection is a failure (exit code 1), and the run ends before the pre hooks.
      Expect_Stop (Run, EM.Prerequisite_Error, 1, False, "a rejected prerequisite stops the run");
   end Test_Prerequisite_Rejection_Stops_Before_Hooks;

   procedure Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Handler_Count => 1, Predicate_Total => 1);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the predicate is evaluated");
      EM.Report_Predicate (Run, EM.Predicate_Raised, Obs, True);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "a raising predicate: the post hooks run, not the pre hooks");
      Assert (Act.Point = EM.Point_Post_Handler, "the point is the post-handler point");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      --  Clean state at the raise: a callback error with exit 3.
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a raising predicate is a callback error");
   end Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler;

   procedure Test_In_Hook_Held_Only_During_A_Hook_Point (T : in out Machine_Test) is
      --@covers llr_1_cmd.46
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      Assert (EM.Context_In_Hook (Run), "the pre hooks run with the freeze of a hook held");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Assert (not EM.Context_In_Hook (Run), "the flag is released after the point");
   end Test_In_Hook_Held_Only_During_A_Hook_Point;

   ---------------------------------------------------------------------------
   --  Middleware frames

   procedure Test_Pre_Stage_Raise_Stops_Without_Post_Hooks (T : in out Machine_Test) is
      --@covers llr_1_cmd.40
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      EM.Start (Run, True, 1, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the pre-stage middleware runs");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Raised, Obs, True, Restore);
      Assert (Restore = EM.From_Snapshot, "a frame that did not call Next restores its snapshot");
      EM.Stage_Done (Run, Obs, 0);
      --  A raise in the pre stage: callback error, exit 3, and the run stops with no post hooks.
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a pre-stage raise is a callback error, with no post hooks");
   end Test_Pre_Stage_Raise_Stops_Without_Post_Hooks;

   procedure Test_Pre_Stage_Error_Stops_With_Middleware_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.41
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      EM.Start (Run, True, 1, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the pre-stage middleware runs");
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 1), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      Assert (Restore = EM.Keep, "a normal return restores nothing");
      EM.Stage_Done (Run, Obs (EM.Phase_Error, 1, True, 1, True), 0);
      Expect_Stop (Run, EM.Middleware_Error, 1, False, "a pre-stage error is a middleware error");
   end Test_Pre_Stage_Error_Stops_With_Middleware_Error;

   procedure Test_Handler_Stage_Raise_Runs_Post_Hooks_Then_Callback_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.42
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the handler-stage middleware runs");
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "its Next runs the handler");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Raised, Obs, True, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Obs, False, Restore);
      EM.Stage_Done (Run, Obs, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "a handler raise runs the post hooks");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a handler raise is a callback error with exit 3");
   end Test_Handler_Stage_Raise_Runs_Post_Hooks_Then_Callback_Error;

   procedure Test_One_Shot_Next_Is_Noop (T : in out Machine_Test) is
      --@covers llr_1_cmd.25
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Before  : EM.Machine;
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the middleware runs its frame");
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the first Next of the middleware runs the handler");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Obs, False, Restore);
      --  The middleware is running again: its second Next is a no-op.
      Before := Run;
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Noop, "a second Next of the middleware is a no-op");
      Assert (Run = Before, "a no-op Next changes nothing");
   end Test_One_Shot_Next_Is_Noop;

   procedure Test_Frames_Return_Innermost_First (T : in out Machine_Test) is
      --@covers llr_1_cmd.27
      --@covers llr_1_cmd.28
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 2);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the first middleware");
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the second middleware");
      Chain_Next (Run, EM.Token_Of (Run, 2), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler is the frame after the last middleware");
      Assert (Act.Frame = 3, "the handler is frame 3");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 3), EM.Returned, Obs, False, Restore);
      Assert (Run.Activation = 2, "after the handler, the second middleware is running");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Obs, False, Restore);
      Assert (Run.Activation = 1, "after the second middleware, the first is running");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Obs, False, Restore);
      Assert (Run.Activation = 0, "after the first middleware, the stage entry is running");
   end Test_Frames_Return_Innermost_First;

   procedure Test_Raise_After_Next_Keeps_Checkpoint (T : in out Machine_Test) is
      --@covers llr_1_cmd.33
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      --  The handler sets exit code 2 and returns.
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Obs (Exit_Code => 2), False, Restore);
      --  The middleware then sets exit code 9 and raises: its own effect is discarded.
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Raised, Obs (Exit_Code => 9), True, Restore);
      Assert (Restore = EM.From_Checkpoint, "a frame that called Next restores its checkpoint");
      EM.Stage_Done (Run, Obs (Exit_Code => 9), 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (Exit_Code => 2), False);
      --  The chain below kept exit 2: success with exit 2, and the raise is recorded.
      Expect_Stop (Run, EM.Success, 2, True, "the raise keeps the outcome of the chain below it");
   end Test_Raise_After_Next_Keeps_Checkpoint;

   procedure Test_Outer_Error_After_Inner_Raise_Is_Not_Kept (T : in out Machine_Test) is
      --@covers llr_1_cmd.33
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 2);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Raised, Obs, True, Restore);
      --  The outer middleware then sets an error and returns normally.
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 1), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      EM.Stage_Done (Run, Obs (EM.Phase_Error, 1, True, 1, True), 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (EM.Phase_Error, 1, True, 1, True), False);
      --  The inner raise is the first failure: a callback error with exit 3.
      Expect_Stop (Run, EM.Callback_Error, 3, True, "the first failure, the raise, is kept");
   end Test_Outer_Error_After_Inner_Raise_Is_Not_Kept;

   procedure Test_Stale_Token_Is_Not_Live (T : in out Machine_Test) is
      --@covers llr_1_cmd.26
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Stale   : EM.Token;
   begin
      EM.Start (Run, True, 1, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Stale := EM.Token_Of (Run, 1);
      EM.Frame_Returned (Run, Stale, EM.Returned, Obs, False, Restore);
      Assert (not EM.Is_Live (Run, Stale), "the token of a returned frame is not live");
      Assert (EM.Is_Live (Run, EM.Token_Of (Run, 0)), "the token of the running frame is live");
   end Test_Stale_Token_Is_Not_Live;

   ---------------------------------------------------------------------------
   --  Status corners

   --  Changed by human decision 2026-11-08 (plan step 8): a failure recorded before the Next of a middleware freezes
   --  the exit code for the handler and everything after it, so the handler's exit 4 does not overwrite the recorded
   --  error's exit code 1.
   procedure Test_Outer_Error_Before_Next_Freezes_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.34
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      --  The middleware records its error before its Next (1 write, exit 1); its Next freezes the exit code.
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs (EM.Phase_Error, 1, True, 1, True), Act);
      Assert (EM.Context_Frozen (Run), "a failure recorded before Next freezes the exit code for the handler");
      --  The handler's set of exit code 4 is refused by the frozen context: the observed state keeps exit 1.
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 2), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 1), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      EM.Stage_Done (Run, Obs (EM.Phase_Error, 1, True, 1, True), 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (EM.Phase_Error, 1, True, 1, True), False);
      Expect_Stop (Run, EM.Middleware_Error, 1, False, "the recorded error's exit code 1 is kept");
   end Test_Outer_Error_Before_Next_Freezes_Exit;

   procedure Test_Failure_During_Next_Freezes_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.34
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      --  The handler writes an error during the Next of the middleware: one write, exit 1.
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 2), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      Assert (EM.Context_Frozen (Run), "a failure written during the Next freezes the frame's exit code");
      EM.Frame_Returned
        (Run, EM.Token_Of (Run, 1), EM.Returned, Obs (EM.Phase_Error, 1, True, 1, True), False, Restore);
      Assert (not EM.Context_Frozen (Run), "the freeze ends with the frame");
   end Test_Failure_During_Next_Freezes_Exit;

   procedure Test_Post_Hook_Rejection_After_Failure_Keeps_Recorded (T : in out Machine_Test) is
      --@covers llr_1_cmd.36
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Failed  : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Failed, False, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Failed, False, Restore);
      EM.Stage_Done (Run, Failed, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after the failed handler stage");
      EM.Report_Hooks (Run, EM.Hook_Rejected_After_Failure, Failed, True);
      --  The recorded failure of the handler stage is kept (a middleware error); the rejection does not replace it.
      Expect_Stop (Run, EM.Middleware_Error, 1, False, "a rejecting post hook keeps the recorded failure");
   end Test_Post_Hook_Rejection_After_Failure_Keeps_Recorded;

   procedure Test_Post_Hook_Raise_On_Clean_Run_Is_Callback_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.38
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Run_Handler_Only (Run, Obs, EM.Returned);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Obs, True);
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a post-hook raise on a clean run is a callback error");
   end Test_Post_Hook_Raise_On_Clean_Run_Is_Callback_Error;

   procedure Test_Pre_Hook_Raise_Is_Callback_Error_Without_Post_Hooks (T : in out Machine_Test) is
      --@covers llr_1_cmd.37
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Obs, True);
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a pre-hook raise is a callback error, with no post hooks");
   end Test_Pre_Hook_Raise_Is_Callback_Error_Without_Post_Hooks;

   procedure Test_Pre_Hook_Rejection_Is_Pre_Hook_Rejected (T : in out Machine_Test) is
      --@covers llr_1_cmd.39
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Error, Obs, True);
      Expect_Stop (Run, EM.Pre_Hook_Rejected, 0, False, "a pre-hook rejection has no exit code of its own");
   end Test_Pre_Hook_Rejection_Is_Pre_Hook_Rejected;

   procedure Test_Post_Hook_Rejection_Is_Post_Hook_Rejected (T : in out Machine_Test) is
      --@covers llr_1_cmd.35
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      Run_Handler_Only (Run, Obs, EM.Returned);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Error, Obs, True);
      Expect_Stop (Run, EM.Post_Hook_Rejected, 0, False, "a post-hook rejection on a clean run");
   end Test_Post_Hook_Rejection_Is_Post_Hook_Rejected;

   procedure Test_Handler_Error_With_Stage_Middleware_Is_Middleware_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.43
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Failed  : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Failed, False, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Failed, False, Restore);
      EM.Stage_Done (Run, Failed, 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Failed, False);
      --  The handler's error with a handler-stage middleware is a middleware error.
      Expect_Stop (Run, EM.Middleware_Error, 1, False, "an error with a handler-stage middleware");
   end Test_Handler_Error_With_Stage_Middleware_Is_Middleware_Error;

   procedure Test_Should_Exit_After_Pre_Stage_Is_Success (T : in out Machine_Test) is
      --@covers llr_1_cmd.44
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      EM.Start (Run, True, 0, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      EM.Stage_Done (Run, Obs (Exit_Code => 5, Should_Exit => True), 0);
      Expect_Stop (Run, EM.Success, 5, False, "a request to exit after the pre stage is a success with its code");
   end Test_Should_Exit_After_Pre_Stage_Is_Success;

   procedure Test_Two_Runs_Are_Independent (T : in out Machine_Test) is
      --@covers llr_1_cmd.47
      pragma Unreferenced (T);
      Left  : EM.Machine;
      Right : EM.Machine;
      Act   : EM.Action;
   begin
      Start_Plain (Left, Predicate_Total => 1);
      Start_Plain (Right);
      EM.Next (Left, Act);
      EM.Report_Predicate (Left, EM.Predicate_Not_Holds, Obs, True);
      EM.Next (Right, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the second run is not affected by the first");
      Expect_Stop (Left, EM.Prerequisite_Error, 1, False, "the first run stops on its rejection");
   end Test_Two_Runs_Are_Independent;

   ---------------------------------------------------------------------------
   --  Suite

   procedure Test_Pre_Hook_Rejection_After_Failure_Is_Pre_Hook_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.39
      pragma Unreferenced (T);
      Run    : EM.Machine;
      Act    : EM.Action;
      Failed : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the predicate is evaluated");
      --  The predicate holds, but a failure is recorded: the pre hooks still run and reject after it.
      EM.Report_Predicate (Run, EM.Predicate_Holds, Failed, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the pre hooks run");
      EM.Report_Hooks (Run, EM.Hook_Rejected_After_Failure, Failed, True);
      Expect_Stop
        (Run, EM.Pre_Hook_Error, 1, False, "a pre-hook rejection after a recorded failure is a pre-hook error");
   end Test_Pre_Hook_Rejection_After_Failure_Is_Pre_Hook_Error;

   procedure Test_Post_Hook_Raise_After_Failure_Keeps_Recorded_Status (T : in out Machine_Test) is
      --@covers llr_1_cmd.49
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Failed  : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler runs");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Failed, False, Restore);
      EM.Stage_Done (Run, Failed, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after the handler");
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Failed, True);
      --  The handler's recorded failure is kept; a raise after it does not replace the status.
      Expect_Stop (Run, EM.Handler_Error, 1, True, "a post-hook raise after a recorded failure keeps the status");
   end Test_Post_Hook_Raise_After_Failure_Keeps_Recorded_Status;

   procedure Test_Handler_Exit_Request_Without_Failure_Is_Success (T : in out Machine_Test) is
      --@covers llr_1_cmd.44
      pragma Unreferenced (T);
      Run       : EM.Machine;
      Act       : EM.Action;
      Restore   : EM.Restore_Choice;
      Requested : constant EM.Observed := Obs (Exit_Code => 4, Should_Exit => True);
   begin
      Start_Plain (Run);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler runs");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Requested, False, Restore);
      EM.Stage_Done (Run, Requested, 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Requested, False);
      Expect_Stop (Run, EM.Success, 4, False, "a handler's exit request with no failure is a success with its code");
   end Test_Handler_Exit_Request_Without_Failure_Is_Success;

   procedure Test_Pre_Stage_Raise_After_Failure_Is_Middleware_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.40
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Failed  : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      EM.Start (Run, True, 2, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the inner middleware runs");
      --  The inner middleware records the failure and returns; the outer one then raises after its Next.
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Failed, False, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Raised, Failed, True, Restore);
      Assert (Restore = EM.From_Checkpoint, "the raising frame restores its checkpoint");
      EM.Stage_Done (Run, Failed, 0);
      --  The recorded failure is the outcome: a middleware error, not a callback error.
      Expect_Stop (Run, EM.Middleware_Error, 1, True, "a raise after a recorded failure is a middleware error");
   end Test_Pre_Stage_Raise_After_Failure_Is_Middleware_Error;

   procedure Test_Predicate_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Handler_Count => 1, Predicate_Total => 1);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Evaluate_Predicate, "the predicate is evaluated");
      --  No error recorded, exit code 2: the raise is reported and the exit code is kept.
      EM.Report_Predicate (Run, EM.Predicate_Raised, Obs (Exit_Code => 2), True);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after the raising predicate");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (Exit_Code => 2), False);
      Expect_Stop (Run, EM.Success, 2, True, "a raising predicate with exit code 2 keeps the exit code");
   end Test_Predicate_Raise_With_Exit_Code_Keeps_Exit;

   procedure Test_Predicate_Raise_After_Recorded_Error_Is_Middleware_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run    : EM.Machine;
      Act    : EM.Action;
      Failed : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Raised, Failed, True);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Failed, False);
      --  The recorded error keeps its status and exit code.
      Expect_Stop (Run, EM.Middleware_Error, 1, True, "a raising predicate after a recorded error keeps the error");
   end Test_Predicate_Raise_After_Recorded_Error_Is_Middleware_Error;

   procedure Test_Pre_Hook_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.37
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the pre hooks run");
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Obs (Exit_Code => 2), True);
      --  Exit code 2 with no error: the raise is reported with that exit code, and no post hook runs.
      Expect_Stop (Run, EM.Success, 2, True, "a pre-hook raise with exit code 2 keeps the exit code");
   end Test_Pre_Hook_Raise_With_Exit_Code_Keeps_Exit;

   procedure Test_Pre_Hook_Raise_After_Recorded_Error_Is_Middleware_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.37
      pragma Unreferenced (T);
      Run    : EM.Machine;
      Act    : EM.Action;
      Failed : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      --  The predicate holds, but an error is recorded before the pre hooks.
      EM.Report_Predicate (Run, EM.Predicate_Holds, Failed, False);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Failed, True);
      Expect_Stop (Run, EM.Middleware_Error, 1, True, "a pre-hook raise after a recorded error keeps the error");
   end Test_Pre_Hook_Raise_After_Recorded_Error_Is_Middleware_Error;

   procedure Test_Post_Hook_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.38
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Exited  : constant EM.Observed := Obs (Exit_Code => 2);
   begin
      Start_Plain (Run);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler runs");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Exited, False, Restore);
      EM.Stage_Done (Run, Exited, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after the handler");
      EM.Report_Hooks (Run, EM.Hook_Callback_Raised, Exited, True);
      --  No error recorded, exit code 2: the raise is reported and the exit code is kept.
      Expect_Stop (Run, EM.Success, 2, True, "a post-hook raise with exit code 2 keeps the exit code");
   end Test_Post_Hook_Raise_With_Exit_Code_Keeps_Exit;

   procedure Test_Pre_Stage_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.40
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Exited  : constant EM.Observed := Obs (Exit_Code => 2);
   begin
      EM.Start (Run, True, 2, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      --  The inner middleware sets exit code 2 and returns; the outer one then raises after its Next.
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Returned, Exited, False, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Raised, Exited, True, Restore);
      EM.Stage_Done (Run, Exited, 0);
      Expect_Stop (Run, EM.Success, 2, True, "a pre-stage raise with exit code 2 keeps the exit code");
   end Test_Pre_Stage_Raise_With_Exit_Code_Keeps_Exit;

   procedure Test_Handler_Raise_With_Exit_Code_Keeps_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.42
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Exited  : constant EM.Observed := Obs (Exit_Code => 2);
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Exited, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler runs with exit code 2 set before it");
      --  The handler raises: its effects are discarded, and the exit code 2 set before it is kept.
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Raised, Obs (Exit_Code => 9), True, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Exited, False, Restore);
      EM.Stage_Done (Run, Exited, 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Exited, False);
      Expect_Stop (Run, EM.Success, 2, True, "a handler raise with exit code 2 keeps the exit code");
   end Test_Handler_Raise_With_Exit_Code_Keeps_Exit;

   procedure Test_Handler_Raise_After_Earlier_Error_Keeps_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.42
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Failed  : constant EM.Observed := Obs (EM.Phase_Error, 1, True, 1, True);
   begin
      Start_Plain (Run, Handler_Count => 1);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      --  The middleware records the error, then its Next runs the handler, which raises.
      Chain_Next (Run, EM.Token_Of (Run, 1), Failed, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler runs after the recorded error");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 2), EM.Raised, Failed, True, Restore);
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Failed, False, Restore);
      EM.Stage_Done (Run, Failed, 0);
      EM.Next (Run, Act);
      EM.Report_Hooks (Run, EM.Hook_Continue, Failed, False);
      --  A phase transition keeps a recorded failure (main b6861651): the handler's entry keeps the error phase, so
      --  the restored state at the raise records the error, and its status and exit code are kept.
      Expect_Stop (Run, EM.Middleware_Error, 1, True, "a handler raise after a recorded error keeps the error");
   end Test_Handler_Raise_After_Earlier_Error_Keeps_Error;

   procedure Test_Stage_Without_Handler_Ends_At_Chain_End (T : in out Machine_Test) is
      --@covers llr_1_cmd.29
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
   begin
      --  A pre stage has no handler: after its one middleware calls Next, the chain ends; no handler is selected.
      EM.Start (Run, True, 1, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the middleware of the stage runs");
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Chain_End, "a stage without a handler ends its chain after its middleware");
      Assert (Act.Kind /= EM.Run_Handler, "no handler is selected for a stage without one");
      EM.Frame_Returned (Run, EM.Token_Of (Run, 1), EM.Returned, Obs, False, Restore);
      EM.Stage_Done (Run, Obs, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "after the stage, the run goes on to the pre hooks");
   end Test_Stage_Without_Handler_Ends_At_Chain_End;

   --  llr_1_cmd.34: the machine's freeze indication. The freeze flag is the one
   --  the machine sets itself: a middleware frame calls its Next with a
   --  recorded failure (frozen) or without one (not frozen). The indication
   --  then holds for a later status that records a failure, whether by the
   --  error phase or by a recorded message, and not for a clean status.
   procedure Test_Failure_Predicates_Truth_Table (T : in out Machine_Test) is
      --@covers llr_1_cmd.34
      pragma Unreferenced (T);

      --  Run a pre stage whose one middleware calls Next on Status; return
      --  the freeze flag the machine holds after that Next.
      function Frozen_After_Next (Status : EM.Observed) return Boolean is
         Run : EM.Machine;
         Act : EM.Action;
      begin
         EM.Start (Run, True, 1, 0, Obs);
         EM.Next (Run, Act);
         Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
         Chain_Next (Run, EM.Token_Of (Run, 1), Status, Act);
         Expect_Kind (Act, EM.Chain_End, "the pre stage ends when its middleware calls Next");
         return Run.Current.Frozen;
      end Frozen_After_Next;

      Frozen     : constant Boolean := Frozen_After_Next (Obs (EM.Phase_Error, 1, True, 1, True));
      Not_Frozen : constant Boolean := Frozen_After_Next (Obs);
   begin
      Assert (Frozen, "a Next called with a recorded failure freezes the exit code");
      Assert (not Not_Frozen, "a Next called without a failure does not freeze the exit code");
      Assert
        (EM.Failure_Frozen (Obs (EM.Phase_Error), Frozen, False),
         "after the freezing Next, a failure in the error phase is frozen");
      Assert
        (EM.Failure_Frozen (Obs (EM.Phase_Other, 0, False, 0, True), Frozen, False),
         "after the freezing Next, a failure recorded as a message is frozen");
      Assert (not EM.Failure_Frozen (Obs, Frozen, False), "after the freezing Next, a clean status is not frozen");
      Assert
        (not EM.Failure_Frozen (Obs (EM.Phase_Error), Not_Frozen, False),
         "a failure recorded after a Next that did not freeze is not frozen");
   end Test_Failure_Predicates_Truth_Table;

   --  llr_1_cmd.26: a token of an earlier stage's frame is not live while the
   --  same frame number is active in a later chain (its generation is stale).
   procedure Test_Stale_Generation_In_Same_Frame_Is_Not_Live (T : in out Machine_Test) is
      --@covers llr_1_cmd.26
      pragma Unreferenced (T);
      Run     : EM.Machine;
      Act     : EM.Action;
      Restore : EM.Restore_Choice;
      Stale   : EM.Token;
   begin
      EM.Start (Run, True, 1, 1, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Stale := EM.Token_Of (Run, 1);
      Chain_Next (Run, Stale, Obs, Act);
      Expect_Kind (Act, EM.Chain_End, "the pre stage ends after its middleware");
      EM.Frame_Returned (Run, Stale, EM.Returned, Obs, False, Restore);
      EM.Stage_Done (Run, Obs, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the pre hooks run before the handler stage");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Stage, "the handler stage starts its own chain");
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Enter_Middleware, "the handler stage enters its middleware as frame 1");
      Assert (not EM.Is_Live (Run, Stale), "the token of the earlier frame 1 is not live in the later chain");
      Assert (EM.Is_Live (Run, EM.Token_Of (Run, 1)), "the token of the current frame 1 is live");
   end Test_Stale_Generation_In_Same_Frame_Is_Not_Live;

   --  llr_1_cmd.32: a predicate that raises when no error is recorded (not the
   --  error phase, though a text is recorded) and the exit code is 5 skips the
   --  pre-handler hooks and the handler, selects the post-handler hooks, and
   --  keeps exit code 5 with the raise recorded as an error.
   procedure Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Raised, Obs (EM.Phase_Prerequisites, 5, False, 0, True), True);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the raise selects hooks, not the handler");
      Assert (Act.Point = EM.Point_Post_Handler, "the raise selects the post-handler hooks");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (EM.Phase_Error, 5, True, 1, True), False);
      Expect_Stop (Run, EM.Success, 5, True, "a raise after a recorded text keeps the exit code of the run");
   end Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit;

   --  llr_1_cmd.32: a predicate that raises when no error is recorded (not the
   --  error phase, though a text is recorded) and the exit code is 0 skips the
   --  pre-handler hooks and the handler, selects the post-handler hooks, and
   --  ends as a callback error with exit code 3.
   procedure Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Raised, Obs (EM.Phase_Other, 0, False, 0, True), True);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the raise selects hooks, not the handler");
      Assert (Act.Point = EM.Point_Post_Handler, "the raise selects the post-handler hooks");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (EM.Phase_Error, 0, True, 1, True), False);
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a raise on a recorded text is a callback error with code 3");
   end Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error;

   --  llr_1_cmd.32: a post hook that fails after a predicate raised keeps the
   --  raise's outcome.
   procedure Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome (T : in out Machine_Test) is
      --@covers llr_1_cmd.32
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Raised, Obs, False);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the post hooks run after a raise");
      Assert (Act.Point = EM.Point_Post_Handler, "the raise selects the post-handler hooks");
      EM.Report_Hooks (Run, EM.Hook_Error, Obs (EM.Phase_Error, 3, True, 1, False), False);
      Expect_Stop (Run, EM.Callback_Error, 3, True, "a post hook error after a raise keeps the raise's outcome");
   end Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome;

   --  llr_1_cmd.44: a pre hook that requests an exit with no failure ends the
   --  run with success and the requested code.
   procedure Test_Pre_Hook_Exit_Request_Is_Success (T : in out Machine_Test) is
      --@covers llr_1_cmd.44
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      EM.Start (Run, True, 0, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      EM.Stage_Done (Run, Obs, 0);
      EM.Next (Run, Act);
      Expect_Kind (Act, EM.Run_Hooks, "the pre hooks run");
      EM.Report_Hooks (Run, EM.Hook_Continue, Obs (Exit_Code => 5, Should_Exit => True), False);
      Expect_Stop (Run, EM.Success, 5, False, "a pre hook's request to exit with no failure is a success");
   end Test_Pre_Hook_Exit_Request_Is_Success;

   --  llr_1_cmd.31: a predicate that does not hold, on a state that already
   --  reports an error, is decided as a prerequisite error and selects no
   --  pre-handler hook (the run stops). The recorded-text checks pin the
   --  machine's bookkeeping on the way; they are not claimed against an LLR.
   procedure Test_Rejection_On_Error_State_Records_No_Text (T : in out Machine_Test) is
      --@covers llr_1_cmd.31
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      --  A recorded text stays recorded when the rejection carries none.
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Not_Holds, Obs (EM.Phase_Error, 2, True, 1, True), False);
      Assert (Run.Current.Status.Message_Recorded, "a recorded text is kept when the rejection has none");
      Expect_Stop (Run, EM.Prerequisite_Error, 2, False, "a rejection keeps the exit code of the error state");

      --  A rejection with a text on a state with none records it.
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Not_Holds, Obs (EM.Phase_Error, 2, True, 1, False), True);
      Assert (Run.Current.Status.Message_Recorded, "a rejection's text is recorded on a state with none");
      Expect_Stop (Run, EM.Prerequisite_Error, 2, False, "a rejection keeps the error state's exit code");

      --  A rejection with no text on a state with none records nothing.
      Start_Plain (Run, Predicate_Total => 1);
      EM.Next (Run, Act);
      EM.Report_Predicate (Run, EM.Predicate_Not_Holds, Obs (EM.Phase_Error, 2, True, 1, False), False);
      Assert (not Run.Current.Status.Message_Recorded, "no text is recorded when neither side has one");
      Expect_Stop (Run, EM.Prerequisite_Error, 2, False, "a rejection keeps the error state's exit code");
   end Test_Rejection_On_Error_State_Records_No_Text;

   --  llr_1_cmd.34: a middleware that records a failure and calls Next when
   --  no stage follows freezes the exit code of the run.
   procedure Test_Chain_End_After_Failure_Freezes_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.34
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      EM.Start (Run, True, 1, 0, Obs);
      EM.Next (Run, Act);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs (EM.Phase_Error, 1, True, 1, True), Act);
      Expect_Kind (Act, EM.Chain_End, "the pre stage ends when its middleware calls Next");
      Assert (Run.Current.Frozen, "a Next that ends the chain after a recorded failure freezes the exit code");
   end Test_Chain_End_After_Failure_Freezes_Exit;

   --  llr_1_cmd.53: a rejected predicate records the failure-text flag as the flag already recorded or
   --  the rejection's text, when a failure is recorded, and as the rejection's text otherwise. Only the
   --  flag is asserted.
   procedure Test_Rejection_Records_Text_Flag (T : in out Machine_Test) is
      --@covers llr_1_cmd.53
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;

      procedure Reject (Status : EM.Observed; Text_Present : Boolean; Expected : Boolean; Message : String) is
      begin
         Start_Plain (Run, Predicate_Total => 1);
         EM.Next (Run, Act);
         EM.Report_Predicate (Run, EM.Predicate_Not_Holds, Status, Text_Present);
         Assert (Run.Current.Status.Message_Recorded = Expected, Message);
      end Reject;
   begin
      Reject
        (Obs (EM.Phase_Error, 2, True, 1, True),
         False,
         True,
         "a recorded text is kept when the rejection has none");
      Reject
        (Obs (EM.Phase_Error, 2, True, 1, False),
         True,
         True,
         "a rejection's text is recorded when a failure without text is recorded");
      Reject
        (Obs (EM.Phase_Error, 2, True, 1, False),
         False,
         False,
         "no text is recorded when a failure without text is recorded and the rejection has none");
      Reject (Obs, True, True, "a rejection's text is recorded when no failure is recorded");
      Reject (Obs, False, False, "no text is recorded when no failure is recorded and the rejection has none");
   end Test_Rejection_Records_Text_Flag;

   --  llr_1_cmd.54: a Next called by the running handler frame answers Chain_End. The driver gives the
   --  handler no continuation, so the frame is reached through the machine's own precondition only.
   procedure Test_Next_From_Running_Handler_Ends_Chain (T : in out Machine_Test) is
      --@covers llr_1_cmd.54
      pragma Unreferenced (T);
      Run : EM.Machine;
      Act : EM.Action;
   begin
      Start_Plain (Run);
      Enter_Handler_Stage (Run);
      Chain_Next (Run, EM.Token_Of (Run, 0), Obs, Act);
      Expect_Kind (Act, EM.Run_Handler, "the handler is the frame entered by the stage entry");
      Chain_Next (Run, EM.Token_Of (Run, 1), Obs, Act);
      Expect_Kind (Act, EM.Chain_End, "a Next from the running handler frame ends the chain");
   end Test_Next_From_Running_Handler_Ends_Chain;

   --  llr_1_cmd.55: while a hook runs, a recorded failure's exit code is frozen even when no Next is in
   --  progress (the In_Hook operand of Failure_Frozen, with Frozen false).
   procedure Test_Hook_Freezes_Recorded_Failure_Exit (T : in out Machine_Test) is
      --@covers llr_1_cmd.55
      pragma Unreferenced (T);
   begin
      Assert
        (EM.Failure_Frozen (Obs (EM.Phase_Error, 2, True, 1, True), False, True),
         "a recorded failure is frozen while a hook runs, with no Next in progress");
   end Test_Hook_Freezes_Recorded_Failure_Exit;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_No_Handler_Stops_At_Once", Test_No_Handler_Stops_At_Once'Access));
      S.Add_Test
        (Caller.Create ("Test_Plain_Run_Succeeds_After_Handler", Test_Plain_Run_Succeeds_After_Handler'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicates_Hold_In_Order_Before_Handler", Test_Predicates_Hold_In_Order_Before_Handler'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Rejection_Stops_Before_Hooks", Test_Prerequisite_Rejection_Stops_Before_Hooks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler",
            Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler'Access));
      S.Add_Test
        (Caller.Create
           ("Test_In_Hook_Held_Only_During_A_Hook_Point", Test_In_Hook_Held_Only_During_A_Hook_Point'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Raise_Stops_Without_Post_Hooks", Test_Pre_Stage_Raise_Stops_Without_Post_Hooks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Error_Stops_With_Middleware_Error",
            Test_Pre_Stage_Error_Stops_With_Middleware_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Stage_Raise_Runs_Post_Hooks_Then_Callback_Error",
            Test_Handler_Stage_Raise_Runs_Post_Hooks_Then_Callback_Error'Access));
      S.Add_Test (Caller.Create ("Test_One_Shot_Next_Is_Noop", Test_One_Shot_Next_Is_Noop'Access));
      S.Add_Test (Caller.Create ("Test_Frames_Return_Innermost_First", Test_Frames_Return_Innermost_First'Access));
      S.Add_Test
        (Caller.Create ("Test_Raise_After_Next_Keeps_Checkpoint", Test_Raise_After_Next_Keeps_Checkpoint'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Outer_Error_After_Inner_Raise_Is_Not_Kept", Test_Outer_Error_After_Inner_Raise_Is_Not_Kept'Access));
      S.Add_Test (Caller.Create ("Test_Stale_Token_Is_Not_Live", Test_Stale_Token_Is_Not_Live'Access));
      S.Add_Test
        (Caller.Create ("Test_Outer_Error_Before_Next_Freezes_Exit", Test_Outer_Error_Before_Next_Freezes_Exit'Access));
      S.Add_Test
        (Caller.Create ("Test_Failure_During_Next_Freezes_Exit", Test_Failure_During_Next_Freezes_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Rejection_After_Failure_Keeps_Recorded",
            Test_Post_Hook_Rejection_After_Failure_Keeps_Recorded'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Raise_On_Clean_Run_Is_Callback_Error",
            Test_Post_Hook_Raise_On_Clean_Run_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Raise_Is_Callback_Error_Without_Post_Hooks",
            Test_Pre_Hook_Raise_Is_Callback_Error_Without_Post_Hooks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Rejection_Is_Pre_Hook_Rejected", Test_Pre_Hook_Rejection_Is_Pre_Hook_Rejected'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Rejection_Is_Post_Hook_Rejected", Test_Post_Hook_Rejection_Is_Post_Hook_Rejected'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Error_With_Stage_Middleware_Is_Middleware_Error",
            Test_Handler_Error_With_Stage_Middleware_Is_Middleware_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Should_Exit_After_Pre_Stage_Is_Success", Test_Should_Exit_After_Pre_Stage_Is_Success'Access));
      S.Add_Test (Caller.Create ("Test_Two_Runs_Are_Independent", Test_Two_Runs_Are_Independent'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Rejection_After_Failure_Is_Pre_Hook_Error",
            Test_Pre_Hook_Rejection_After_Failure_Is_Pre_Hook_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Raise_After_Failure_Keeps_Recorded_Status",
            Test_Post_Hook_Raise_After_Failure_Keeps_Recorded_Status'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Exit_Request_Without_Failure_Is_Success",
            Test_Handler_Exit_Request_Without_Failure_Is_Success'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Raise_After_Failure_Is_Middleware_Error",
            Test_Pre_Stage_Raise_After_Failure_Is_Middleware_Error'Access));

      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_With_Exit_Code_Keeps_Exit", Test_Predicate_Raise_With_Exit_Code_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_After_Recorded_Error_Is_Middleware_Error",
            Test_Predicate_Raise_After_Recorded_Error_Is_Middleware_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Raise_With_Exit_Code_Keeps_Exit", Test_Pre_Hook_Raise_With_Exit_Code_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Raise_After_Recorded_Error_Is_Middleware_Error",
            Test_Pre_Hook_Raise_After_Recorded_Error_Is_Middleware_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Raise_With_Exit_Code_Keeps_Exit", Test_Post_Hook_Raise_With_Exit_Code_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Raise_With_Exit_Code_Keeps_Exit", Test_Pre_Stage_Raise_With_Exit_Code_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Raise_With_Exit_Code_Keeps_Exit", Test_Handler_Raise_With_Exit_Code_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Raise_After_Earlier_Error_Keeps_Error",
            Test_Handler_Raise_After_Earlier_Error_Keeps_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Stage_Without_Handler_Ends_At_Chain_End", Test_Stage_Without_Handler_Ends_At_Chain_End'Access));
      S.Add_Test
        (Caller.Create ("Test_Failure_Predicates_Truth_Table", Test_Failure_Predicates_Truth_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Stale_Generation_In_Same_Frame_Is_Not_Live",
            Test_Stale_Generation_In_Same_Frame_Is_Not_Live'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit",
            Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error",
            Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome",
            Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome'Access));
      S.Add_Test
        (Caller.Create ("Test_Pre_Hook_Exit_Request_Is_Success", Test_Pre_Hook_Exit_Request_Is_Success'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Chain_End_After_Failure_Freezes_Exit", Test_Chain_End_After_Failure_Freezes_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Rejection_On_Error_State_Records_No_Text",
            Test_Rejection_On_Error_State_Records_No_Text'Access));
      S.Add_Test
        (Caller.Create ("Test_Rejection_Records_Text_Flag", Test_Rejection_Records_Text_Flag'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Next_From_Running_Handler_Ends_Chain", Test_Next_From_Running_Handler_Ends_Chain'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Freezes_Recorded_Failure_Exit", Test_Hook_Freezes_Recorded_Failure_Exit'Access));

      return S;
   end Suite;

end Aclida_Execution_Machine_Tests;
