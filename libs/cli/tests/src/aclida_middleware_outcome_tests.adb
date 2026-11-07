-------------------------------------------------------------------------------
--  Aclida_Middleware_Outcome_Tests - Pins Middleware, Predicate and Driver Outcomes (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Strings.Fixed;
with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.Hooks;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.Defaults;

package body Aclida_Middleware_Outcome_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Exec renames Aclida.CLI.Execution;
   package Hks renames Aclida.CLI.Hooks;
   package Pri renames Aclida.CLI.Prerequisites;
   package Fixed renames Ada.Strings.Fixed;

   use type Exec.Execution_Status;

   ---------------------------------------------------------------------------
   --  Test State Tracking
   ---------------------------------------------------------------------------

   Outcome_Log : String_Type := Empty_String;

   procedure Clear_Log is
   begin
      Outcome_Log := Empty_String;
   end Clear_Log;

   procedure Append_Log (Msg : String) is
   begin
      if Length (Outcome_Log) > 0 then
         Outcome_Log := Outcome_Log & Character_Type'(',');
      end if;
      Outcome_Log := Outcome_Log & Msg;
   end Append_Log;

   function Get_Log return String is
   begin
      return As_UTF_8 (Outcome_Log);
   end Get_Log;

   --  What a post hook observes of the run: the error state, the exit code and the error message.
   Seen_Has_Error : Boolean := False;
   Seen_Exit_Code : Integer := 0;
   Seen_Message   : String_Type := Empty_String;

   procedure Observe (Context : Ctx.Execution_Context) is
   begin
      Seen_Has_Error := Ctx.Has_Error (Context);
      Seen_Exit_Code := Ctx.Get_Exit_Code (Context);
      Seen_Message := Ctx.Get_Error_Message (Context);
   end Observe;

   --  Nested run started from a middleware: its status and exit code, kept for the test.
   Nested_Status    : Exec.Execution_Status := Exec.Exec_Success;
   Nested_Exit_Code : Integer := 0;
   Nested_Raised    : Boolean := False;

   --  The run of a nested Execute_Command (own engine and context, see the test).
   Nested_Engine  : Exec.Execution_Engine := Exec.Create_Engine;
   Nested_Context : Ctx.Execution_Context;

   --  An engine with no handler and no middleware: its run is never started,
   --  the precondition of Execute_Command fails first.
   Empty_Engine : constant Exec.Execution_Engine := Exec.Create_Engine;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   function Text_Contains (Text : String_Type; Fragment : String) return Boolean is
   begin
      return Fixed.Index (As_UTF_8 (Text), Fragment) > 0;
   end Text_Contains;

   --  Context for command ID 1
   function Create_Test_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      return Ctx.Create_Context (1, Path);
   end Create_Test_Context;

   --  Context of a command definition, for the predicate stage (which reads the definition).
   function Create_Context_For (Command_Definition : Cmd.Command) return Ctx.Execution_Context is
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Context.Command_Definition := Command_Definition;
      Ctx.Set_Command_Name (Context, Cmd.Get_Name (Command_Definition));
      return Context;
   end Create_Context_For;

   ---------------------------------------------------------------------------
   --  Handlers
   ---------------------------------------------------------------------------

   procedure Simple_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler");
   end Simple_Handler;

   procedure Exit_Four_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Exit_Code (Context, 4);
   end Exit_Four_Handler;

   procedure Nested_Raising_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("nested_handler");
      raise Program_Error with "nested boom";
   end Nested_Raising_Handler;

   ---------------------------------------------------------------------------
   --  Post Hooks
   ---------------------------------------------------------------------------

   --  Legacy post hook: observes the run and logs; it does not reject.
   procedure Observe_Post_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Observe (Context);
      Append_Log ("post_observe");
   end Observe_Post_Hook;

   --  Named post hook: observes the run, logs, and rejects with the default message.
   procedure Observe_And_Reject_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Observe (Context);
      Append_Log ("post_reject");
      Result := Hks.Hook_Types.Hook_Error;
   end Observe_And_Reject_Post_Hook;

   ---------------------------------------------------------------------------
   --  Middleware
   ---------------------------------------------------------------------------

   --  Raises before Next: the handler does not run.
   procedure Inner_Raise_Before_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_raise_before");
      raise Program_Error with "middleware boom";
   end Inner_Raise_Before_Next;

   --  Calls Next, then raises: the outcome of the chain below is kept.
   procedure Raise_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_raise_after");
      raise Program_Error with "middleware boom";
   end Raise_After_Next;

   --  Calls Next, sets an error of its own, then raises: the error is discarded at the checkpoint.
   procedure Own_Error_After_Next_Then_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("own error after next"));
      raise Program_Error with "middleware boom";
   end Own_Error_After_Next_Then_Raise;

   --  Calls Next, then raises a second, different exception.
   procedure Raise_Outer_Boom_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      raise Program_Error with "outer boom";
   end Raise_Outer_Boom_After_Next;

   --  Calls Next, then sets an error (no raise).
   procedure Error_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("outer error"));
      Append_Log ("mw_error_after_next");
   end Error_After_Next;

   --  Calls Next; the inner middleware raised; then sets an error.
   procedure Error_After_Inner_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("outer error"));
      Append_Log ("mw_error_after_inner");
   end Error_After_Inner_Raise;

   --  Calls Next; the inner middleware raised; then sets a non-zero exit code.
   procedure Exit_Five_After_Inner_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Exit_Code (Context, 5);
      Append_Log ("mw_exit_after_inner");
   end Exit_Five_After_Inner_Raise;

   --  Calls Next twice; the first call's chain raised, so the second is a no-op.
   procedure Twice_Proceed (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Twice_Proceed;

   --  Runs a run of its own (the nested engine) before it continues the outer chain.
   procedure Outer_Runs_Raising_Nested_Run (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      Nested_Result : Exec.Execution_Result;
   begin
      Append_Log ("mw_before");
      Exec.Execute_Command (Nested_Engine, Nested_Context, Nested_Result);
      Nested_Status := Nested_Result.Status;
      Nested_Exit_Code := Exec.Exit_Code_Of (Nested_Result);
      Nested_Raised := Nested_Result.Callback_Raised;
      Append_Log ("mw_nested_done");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Outer_Runs_Raising_Nested_Run;

   --  Calls Execute_Command on a context without a command: a precondition failure in this frame.
   procedure Nested_Run_Without_Command (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      Empty_Context : Ctx.Execution_Context := Ctx.Create_Context;
      Nested_Result : Exec.Execution_Result;
   begin
      Append_Log ("mw_before");
      Exec.Execute_Command (Empty_Engine, Empty_Context, Nested_Result);
      Append_Log ("mw_after_nested");
      Exec.Proceed (Next, Context);
   end Nested_Run_Without_Command;

   --  Pre-stage middleware: runs before the predicates.
   procedure Pre_Stage_Logger (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_pre");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_pre_after");
   end Pre_Stage_Logger;

   --  Handler-stage middleware: runs after the predicates, before the handler.
   procedure Handler_Stage_Logger (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_stage");
      Exec.Proceed (Next, Context);
   end Handler_Stage_Logger;

   ---------------------------------------------------------------------------
   --  Predicates
   ---------------------------------------------------------------------------

   function Gate_Closed (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return False;
   end Gate_Closed;

   function Gate_Raises (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return (raise Program_Error with "guard exploded");
   end Gate_Raises;

   ---------------------------------------------------------------------------
   --  Test Cases - Status Corners of an Enclosing Middleware (study 8.6)
   ---------------------------------------------------------------------------

   procedure Test_Outer_Error_After_Next_Then_Post_Hook_Rejects (T : in out Outcome_Test) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_After_Next'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Result := Exec.Execute_Command (Engine, Context);

      --  The middleware error is not a raise, so a rejecting post hook replaces the status.
      Assert
        (Result.Status = Exec.Exec_Post_Hook_Rejected,
         "a rejecting post hook replaces the status of a middleware error that did not raise");
      Assert (not Result.Callback_Raised, "no middleware raised");
      Assert (Length (Exec.Error_Message_Of (Result)) > 0, "the rejection carries its default message");
      Assert (Seen_Has_Error, "the post hook observes the middleware error");
      Assert (Seen_Exit_Code = 1, "the post hook observes exit code 1 (the default error code)");
      Assert (Seen_Message = To_String_Type ("outer error"), "the post hook observes the middleware message");
      Assert (Get_Log = "mw_before,handler,mw_error_after_next,post_reject", "the handler ran, then the post hook");
   end Test_Outer_Error_After_Next_Then_Post_Hook_Rejects;

   procedure Test_Outer_Exit_After_Inner_Raise_Is_Kept (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Exit_Five_After_Inner_Raise'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Inner_Raise_Before_Next'Access, Priority => 200);
      Result := Exec.Execute_Command (Engine, Context);

      --  No error is set, so the non-zero exit code the outer middleware chose is the run's exit code.
      Assert (Result.Status = Exec.Exec_Success, "a non-zero exit code after a raise keeps the success status");
      Assert (Exec.Exit_Code_Of (Result) = 5, "the outer middleware's exit code 5 is kept, not 3");
      Assert (Result.Callback_Raised, "the inner raise is still reported");
      Assert (Text_Contains (Result.Callback_Message, "middleware boom"), "the raise message is reported");
      Assert (Get_Log = "mw_before,mw_raise_before,mw_exit_after_inner", "the handler does not run");
   end Test_Outer_Exit_After_Inner_Raise_Is_Kept;

   procedure Test_Outer_Error_After_Inner_Raise_Is_Kept (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_After_Inner_Raise'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Inner_Raise_Before_Next'Access, Priority => 200);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  The outer error is the run's status; the exit code is the one the error set (1), not 3.
      Assert (Result.Status = Exec.Exec_Middleware_Error, "the outer error is kept as the run's status");
      Assert (Exec.Error_Message_Of (Result) = To_String_Type ("outer error"), "the outer message is kept");
      Assert (Exec.Exit_Code_Of (Result) = 1, "the exit code of the outer error is 1");
      Assert (Result.Callback_Raised, "the inner raise is still reported");
      Assert (Text_Contains (Result.Callback_Message, "middleware boom"), "the inner raise message is reported");
      Assert (Seen_Has_Error, "the post hook observes the error");
      Assert (Seen_Exit_Code = 1, "the post hook observes exit code 1");
      Assert (Seen_Message = To_String_Type ("outer error"), "the post hook observes the outer message");
      Assert
        (Get_Log = "mw_before,mw_raise_before,mw_error_after_inner,post_observe",
         "the post hook runs once; the handler does not");
   end Test_Outer_Error_After_Inner_Raise_Is_Kept;

   procedure Test_Raise_After_Next_Rejecting_Post_Hook_Joins_Message (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "the raise keeps its status over the rejection");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Text_Contains (Result.Callback_Message, "middleware boom"), "the raise message is kept");
      Assert
        (Text_Contains (Result.Callback_Message, "; "),
         "the rejection is joined to the raise message; got: " & As_UTF_8 (Result.Callback_Message));
      Assert (Seen_Has_Error, "the post hook observes the callback error");
      Assert (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the post hook observes exit code 3");
      Assert (Text_Contains (Seen_Message, "middleware boom"), "the post hook observes the raise message");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "the rejecting post hook runs once");
   end Test_Raise_After_Next_Rejecting_Post_Hook_Joins_Message;

   procedure Test_Second_Raise_Keeps_First_Message (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Outer_Boom_After_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Inner_Raise_Before_Next'Access, Priority => 200);
      Result := Exec.Execute_Command (Engine, Context);

      --  The inner raise came first; the outer raise after its Next does not replace the message.
      Assert (Result.Status = Exec.Exec_Callback_Error, "the run is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Text_Contains (Result.Callback_Message, "middleware boom"), "the first raise message is kept");
      Assert (not Text_Contains (Result.Callback_Message, "outer boom"), "the second raise message is not reported");
      Assert (Get_Log = "mw_before,mw_raise_before", "the handler does not run");
   end Test_Second_Raise_Keeps_First_Message;

   procedure Test_Next_After_Inner_Raise_Is_No_Op (T : in out Outcome_Test) is
      --@covers llr_1_cmd.20 llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Twice_Proceed'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Inner_Raise_Before_Next'Access, Priority => 200);
      Result := Exec.Execute_Command (Engine, Context);

      --  The second Next, after the raise, neither runs the handler nor changes the outcome.
      Assert (Result.Status = Exec.Exec_Callback_Error, "the raise is the run's outcome");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Get_Log = "mw_before,mw_raise_before,mw_after", "the second Next is a no-op; the handler does not run");
   end Test_Next_After_Inner_Raise_Is_No_Op;

   procedure Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Own_Error_After_Next_Then_Raise'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  The checkpoint after Next keeps the handler's exit code 4 and drops the frame's own error.
      Assert (Result.Status = Exec.Exec_Success, "the handler's exit code keeps the run a success status");
      Assert (Exec.Exit_Code_Of (Result) = 4, "the handler's exit code 4 is kept, not 3");
      Assert (Result.Callback_Raised, "the raise is still reported");
      Assert (Get_Log = "mw_before,handler", "the handler ran before the raise");
   end Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit;

   ---------------------------------------------------------------------------
   --  Test Cases - Driver Failures and Nested Runs Inside a Chain (study 8.2)
   ---------------------------------------------------------------------------

   procedure Test_Precondition_Failure_In_Middleware_Is_Callback_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      --  Pinned for E-pull migration (study 8.2). The precondition Has_Command of the
      --  nested Execute_Command fails inside this middleware frame. Today the chain
      --  catches it as a raise: the run is a callback error with exit 3 and the
      --  assertion name in its message, not a driver fault. The handler does not run;
      --  the post hook observes the callback error.
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Nested_Run_Without_Command'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Callback_Error, "a precondition failure in a middleware frame is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Result.Callback_Raised, "the failure is reported as a raise");
      Assert
        (Text_Contains (Result.Callback_Message, "ASSERTION"),
         "the message names the assertion exception; got: " & As_UTF_8 (Result.Callback_Message));
      Assert (Seen_Has_Error, "the post hook observes the callback error");
      Assert (Get_Log = "mw_before,post_observe", "the frame does not continue; the handler does not run");
   end Test_Precondition_Failure_In_Middleware_Is_Callback_Error;

   procedure Test_Nested_Run_Raise_Does_Not_Change_Outer_Status (T : in out Outcome_Test) is
      --@covers llr_1_cmd.17 llr_1_cmd.21
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Nested_Engine := Exec.Create_Engine;
      Nested_Context := Create_Test_Context;
      Nested_Status := Exec.Exec_Success;
      Nested_Exit_Code := 0;
      Nested_Raised := False;

      Exec.Attach_Handler (Nested_Engine, 1, Nested_Raising_Handler'Access);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Runs_Raising_Nested_Run'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  The nested run has its own chain and outcome; the outer run continues and succeeds.
      Assert (Nested_Status = Exec.Exec_Callback_Error, "the nested run is a callback error");
      Assert (Nested_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the nested run exits 3");
      Assert (Nested_Raised, "the nested raise is reported to the nested run only");
      Assert (Result.Status = Exec.Exec_Success, "the outer run is not changed by the nested raise");
      Assert (Exec.Exit_Code_Of (Result) = 0, "the outer exit code is 0");
      Assert (not Result.Callback_Raised, "the outer run reports no raise");
      Assert
        (Get_Log = "mw_before,nested_handler,mw_nested_done,handler,mw_after",
         "the outer chain continues after the nested run");
   end Test_Nested_Run_Raise_Does_Not_Change_Outer_Status;

   ---------------------------------------------------------------------------
   --  Test Cases - Predicates Between the Middleware Stages
   ---------------------------------------------------------------------------

   procedure Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware (T : in out Outcome_Test) is
      --@covers llr_2_cmd_prerequisites.4 llr_2_cmd_prerequisites.5
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command (To_String_Type ("ship"), To_String_Type ("Ship release"));
      Context            : Ctx.Execution_Context := Create_Test_Context;
      Result             : Exec.Execution_Result;
   begin
      Clear_Log;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Gate_Closed'Access, Predicate_Name => To_String_Type ("gate")));
      Context := Create_Context_For (Command_Definition);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Pre_Stage_Logger'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Middleware (Engine, 1, Handler_Stage_Logger'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  The predicates sit between the two stages: the pre-stage middleware ran first.
      Assert (Result.Status = Exec.Exec_Prerequisite_Error, "a failing predicate is a prerequisite error");
      Assert (Exec.Exit_Code_Of (Result) = 1, "a failed prerequisite exits with the error code 1");
      Assert
        (Get_Log = "mw_pre,mw_pre_after",
         "only the pre-stage middleware ran; no handler-stage middleware, handler or post hook");
   end Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware;

   procedure Test_Predicate_Raise_Skips_Handler_Stage_And_Post_Hooks (T : in out Outcome_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command (To_String_Type ("ship"), To_String_Type ("Ship release"));
      Context            : Ctx.Execution_Context := Create_Test_Context;
      Result             : Exec.Execution_Result;
   begin
      Clear_Log;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Gate_Raises'Access, Predicate_Name => To_String_Type ("guard")));
      Context := Create_Context_For (Command_Definition);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Handler_Stage_Logger'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  A raising predicate is a callback error, and it ends the run before the handler stage.
      Assert (Result.Status = Exec.Exec_Callback_Error, "a raising predicate is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Result.Callback_Raised, "the raise is reported");
      Assert (Text_Contains (Result.Callback_Message, "guard exploded"), "the predicate message is reported");
      Assert (Get_Log = "", "no handler-stage middleware, handler or post hook runs after a raising predicate");
   end Test_Predicate_Raise_Skips_Handler_Stage_And_Post_Hooks;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Outcome_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test
        (Caller.Create
           ("Test_Outer_Error_After_Next_Then_Post_Hook_Rejects",
            Test_Outer_Error_After_Next_Then_Post_Hook_Rejects'Access));
      S.Add_Test
        (Caller.Create ("Test_Outer_Exit_After_Inner_Raise_Is_Kept", Test_Outer_Exit_After_Inner_Raise_Is_Kept'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Outer_Error_After_Inner_Raise_Is_Kept", Test_Outer_Error_After_Inner_Raise_Is_Kept'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raise_After_Next_Rejecting_Post_Hook_Joins_Message",
            Test_Raise_After_Next_Rejecting_Post_Hook_Joins_Message'Access));
      S.Add_Test
        (Caller.Create ("Test_Second_Raise_Keeps_First_Message", Test_Second_Raise_Keeps_First_Message'Access));
      S.Add_Test (Caller.Create ("Test_Next_After_Inner_Raise_Is_No_Op", Test_Next_After_Inner_Raise_Is_No_Op'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit",
            Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Precondition_Failure_In_Middleware_Is_Callback_Error",
            Test_Precondition_Failure_In_Middleware_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Nested_Run_Raise_Does_Not_Change_Outer_Status",
            Test_Nested_Run_Raise_Does_Not_Change_Outer_Status'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware",
            Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_Skips_Handler_Stage_And_Post_Hooks",
            Test_Predicate_Raise_Skips_Handler_Stage_And_Post_Hooks'Access));

      return S;
   end Suite;

end Aclida_Middleware_Outcome_Tests;
