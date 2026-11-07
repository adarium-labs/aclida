-------------------------------------------------------------------------------
--  S1 test driver: the libs/cli middleware AUnit tests (aclida_execution_tests),
--  ported to the proved-core spike (ADR-0042 S1). Off code.
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Port notes (per test body, the assertions and inputs are the same):
--    * Assert records a failure and prints its message (AUnit Assert).
--    * Global state of the tests (Execution_Log, Seen_*, counters, Nested_*)
--      is package state here, as in the libs test package.
--    * Diagnostics.Reported is S1_Context.Reported; each test starts with it empty
--      (the libs test set-up does the same).
--    * Hook_Ctx (the libs Hook_Context parameter) is not modelled: no ported
--      test reads it.
--    * Messages built from exceptions use the libs templates; the command name
--      is the command id (the ported tests do not assert it).

with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with S1_Context;
with S1_Engine;

package body S1_Tests is

   package Ctx renames S1_Context;
   package Exec renames S1_Engine;

   use type Exec.Execution_Status;
   use Ada.Strings.Unbounded;

   Exit_Internal : constant Integer := S1_Context.Exit_Internal;

   Failed_Assertions : Natural := 0;

   procedure Assert (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         Failed_Assertions := Failed_Assertions + 1;
         Ada.Text_IO.Put_Line ("      assertion failed: " & Message);
      end if;
   end Assert;

   ---------------------------------------------------------------------------
   --  Test state tracking (verbatim from the libs test package)
   ---------------------------------------------------------------------------

   Execution_Log : Unbounded_String;

   procedure Clear_Log is
   begin
      Execution_Log := Null_Unbounded_String;
   end Clear_Log;

   procedure Append_Log (Msg : String) is
   begin
      if Length (Execution_Log) > 0 then
         Execution_Log := Execution_Log & ',';
      end if;
      Execution_Log := Execution_Log & Msg;
   end Append_Log;

   function Get_Log return String is
   begin
      return To_String (Execution_Log);
   end Get_Log;

   ---------------------------------------------------------------------------
   --  Test handlers
   ---------------------------------------------------------------------------

   procedure Simple_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler");
   end Simple_Handler;

   procedure Error_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, "Handler error");
      Append_Log ("handler_error");
   end Error_Handler;

   ---------------------------------------------------------------------------
   --  Test hooks
   ---------------------------------------------------------------------------

   procedure Pre_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre1");
   end Pre_Hook_1;

   Seen_Has_Error : Boolean := False;
   Seen_Exit_Code : Integer := 0;
   Seen_Message   : Unbounded_String;

   procedure Observe_Post_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Seen_Has_Error := Ctx.Has_Error (Context);
      Seen_Exit_Code := Ctx.Get_Exit_Code (Context);
      Seen_Message := To_Unbounded_String (Ctx.Get_Error_Message (Context));
   end Observe_Post_Hook;

   procedure Post_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post1");
   end Post_Hook_1;

   procedure Post_Hook_Error (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, "Post-hook error");
      Append_Log ("post_error");
   end Post_Hook_Error;

   --  A named post hook that rejects (Hook_Error without a message).
   procedure Rejecting_Post_Hook (Context : in out Ctx.Execution_Context; Result : out Exec.Hook_Result_Kind) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post_reject");
      Result := Exec.Hook_Error;
   end Rejecting_Post_Hook;

   procedure Raising_Post_Hook_Engine (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post_raise");
      raise Program_Error with "post boom";
   end Raising_Post_Hook_Engine;

   ---------------------------------------------------------------------------
   --  Test middleware
   ---------------------------------------------------------------------------

   procedure Middleware_Log (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Middleware_Log;

   procedure Middleware_A (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_a_after");
   end Middleware_A;

   procedure Middleware_B (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_b_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_b_after");
   end Middleware_B;

   procedure Middleware_Global (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_global_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_global_after");
   end Middleware_Global;

   procedure Middleware_Error (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
      pragma Unreferenced (Next);
   begin
      Ctx.Set_Error (Context, "Middleware error");
      Append_Log ("mw_error");
   end Middleware_Error;

   --  Re-entrancy fixtures: a middleware that calls Next twice, and a
   --  middleware that runs a complete nested chain before continuing.
   Twice_Handler_Calls : Natural := 0;
   Outer_Nested_Calls  : Natural := 0;
   Inner_Nested_Calls  : Natural := 0;
   Nested_Mw_Engine    : Exec.Execution_Engine;
   Nested_Mw_Context   : Ctx.Execution_Context;

   procedure Count_Twice_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Twice_Handler_Calls := Twice_Handler_Calls + 1;
      Append_Log ("handler");
   end Count_Twice_Handler;

   procedure Middleware_Next_Twice (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Middleware_Next_Twice;

   procedure Nested_Inner_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("inner_mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("inner_mw_after");
   end Nested_Inner_Middleware;

   procedure Outer_Runs_Nested_Chain (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
      Result : Exec.Execution_Result;
   begin
      Append_Log ("outer_mw_before");
      Exec.Execute_Command (Nested_Mw_Engine, Nested_Mw_Context, Result);
      Append_Log ("outer_mw_nested_done");
      Exec.Proceed (Next, Context);
      Append_Log ("outer_mw_after");
   end Outer_Runs_Nested_Chain;

   procedure Nested_Outer_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Outer_Nested_Calls := Outer_Nested_Calls + 1;
      Append_Log ("outer_handler");
   end Nested_Outer_Handler;

   procedure Nested_Inner_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Inner_Nested_Calls := Inner_Nested_Calls + 1;
      Append_Log ("inner_handler");
   end Nested_Inner_Handler;

   --  Short-circuit fixtures (RRD3-F3, A15).
   Short_Circuit_Handler_Calls : Natural := 0;

   procedure Middleware_A_Next_Twice (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_a_after");
   end Middleware_A_Next_Twice;

   procedure Middleware_B_Short_Circuit (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_b_only");
   end Middleware_B_Short_Circuit;

   procedure Count_Short_Circuit_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Short_Circuit_Handler_Calls := Short_Circuit_Handler_Calls + 1;
      Append_Log ("handler");
   end Count_Short_Circuit_Handler;

   --  Raising-middleware fixtures (ADR-0042, layer 3).
   procedure Raise_Before_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_raise_before");
      raise Program_Error with "middleware boom";
   end Raise_Before_Next;

   procedure Raise_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_raise_after");
      raise Program_Error with "middleware boom";
   end Raise_After_Next;

   procedure Own_Effects_Then_Raise_Before_Next
     (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation)
   is
      pragma Unreferenced (Next);
   begin
      Ctx.Set_Exit_Code (Context, 5);
      Ctx.Set_Error (Context, "own error before next");
      raise Program_Error with "middleware boom";
   end Own_Effects_Then_Raise_Before_Next;

   procedure Own_Effects_Then_Raise_After_Next
     (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, "own error after next");
      raise Program_Error with "middleware boom";
   end Own_Effects_Then_Raise_After_Next;

   procedure Report_Then_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
      pragma Unreferenced (Next);
   begin
      Ctx.Report (Context, Ctx.Error_Diagnostic ("mw-diag", "middleware reported"));
      raise Program_Error with "middleware boom";
   end Report_Then_Raise;

   procedure Failing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Error (Context, "handler error");
   end Failing_Handler;

   procedure Exit_Four_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Exit_Code (Context, 4);
   end Exit_Four_Handler;

   procedure Raising_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler_raise");
      raise Program_Error with "handler boom";
   end Raising_Handler;

   procedure Exit_Four_Then_Raise_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler_raise");
      Ctx.Set_Exit_Code (Context, 4);
      raise Program_Error with "handler boom";
   end Exit_Four_Then_Raise_Handler;

   procedure Report_Then_Raise_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler_raise");
      Ctx.Report (Context, Ctx.Error_Diagnostic ("test-report", "reported"));
      raise Program_Error with "handler boom";
   end Report_Then_Raise_Handler;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Create_Test_Context return Ctx.Execution_Context is
   begin
      return Ctx.Create_Context (1);
   end Create_Test_Context;

   --  Escape fixtures: a middleware keeps its continuation past its frame
   --  (Saved_Inner) or past its stage (Saved_Outer).
   Saved_Outer : Exec.Continuation;
   Saved_Inner : Exec.Continuation;

   procedure Keep_Next_Then_Proceed (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Saved_Outer := Next;
      Exec.Proceed (Next, Context);
      Append_Log ("mw_kept");
   end Keep_Next_Then_Proceed;

   procedure Keep_Inner_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Saved_Inner := Next;
      Exec.Proceed (Next, Context);
      Append_Log ("mw_inner_kept");
   end Keep_Inner_Next;

   --  Outer middleware: runs the chain, then retries the continuation of the
   --  inner frame, which has returned by then.
   procedure Outer_Retries_Inner_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_outer_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Saved_Inner, Context);
      Append_Log ("mw_after_stale");
   end Outer_Retries_Inner_Next;

   --  A continuation of an earlier run, used in the middle of a later run whose
   --  slot was reused: the run id differs, so it is rejected.
   procedure Proceed_Saved_Outer_Then_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Saved_Outer, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Proceed_Saved_Outer_Then_Next;

   ---------------------------------------------------------------------------
   --  Test bodies (aclida_execution_tests.adb, middleware section)
   ---------------------------------------------------------------------------

   procedure Test_Single_Middleware is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_before,handler,mw_after", "Middleware should wrap handler");
   end Test_Single_Middleware;

   procedure Test_Middleware_Chain is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert
        (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Middleware chain should nest correctly");
   end Test_Middleware_Chain;

   procedure Test_Middleware_Wrapping is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,mw_before,handler,mw_after,post1", "Full execution order should be correct");
   end Test_Middleware_Wrapping;

   procedure Test_Global_Middleware is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Middleware (Engine, Middleware_Global'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_global_before,handler,mw_global_after", "Global middleware should wrap");
   end Test_Global_Middleware;

   procedure Test_Middleware_Error is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error");
      Assert (Get_Log = "mw_error", "Middleware error should stop chain");
   end Test_Middleware_Error;

   procedure Test_Middleware_Raise_Before_Next is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raising middleware should be a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should be flagged for the root command");
      Assert (Get_Log = "mw_raise_before", "The handler must not run after a raise before Next");
   end Test_Middleware_Raise_Before_Next;

   procedure Test_Middleware_Raise_After_Next_Handler_Ok is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "An exit-0 run becomes a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Get_Log = "mw_before,handler,mw_raise_after", "The handler runs before the raise");
   end Test_Middleware_Raise_After_Next_Handler_Ok;

   procedure Test_Middleware_Raise_After_Next_Handler_Error is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "The handler error should keep its status");
      Assert (Exec.Error_Message_Of (Result) = "handler error", "The handler error should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after", "The handler runs before the raise");
   end Test_Middleware_Raise_After_Next_Handler_Error;

   procedure Test_Middleware_Raise_After_Next_Handler_Exit_Code is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Success, "A non-zero exit code is a success status with a raise");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
   end Test_Middleware_Raise_After_Next_Handler_Exit_Code;

   procedure Test_Middleware_Raise_Discards_Own_Effects_Before_Next is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Own_Effects_Then_Raise_Before_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The own error must be discarded");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3, not 5");
      Assert (Get_Log = "", "The handler must not run");
   end Test_Middleware_Raise_Discards_Own_Effects_Before_Next;

   procedure Test_Middleware_Raise_Discards_Own_Effects_After_Next is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Own_Effects_Then_Raise_After_Next'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The own error after Next must be discarded");
      Assert (Get_Log = "handler", "The handler runs before the raise");
   end Test_Middleware_Raise_Discards_Own_Effects_After_Next;

   procedure Test_Middleware_Report_Then_Raise is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Before  : constant Natural := Ctx.Reported_Count;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Report_Then_Raise'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "Report then raise is a callback error");
      Assert
        (Ctx.Reported_Count = Before, "The reported diagnostic of the raising middleware must be discarded");
   end Test_Middleware_Report_Then_Raise;

   procedure Test_Middleware_Raise_Stops_Rest_Of_Chain is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise in the inner middleware is a callback error");
      Assert
        (Get_Log = "mw_a_before,mw_raise_before,mw_a_after",
         "The outer middleware continues after the raise; the handler does not run");
   end Test_Middleware_Raise_Stops_Rest_Of_Chain;

   procedure Test_Middleware_Raise_Pre_Stage is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raise before the prerequisites is a callback error");
      Assert (Get_Log = "mw_raise_before", "Neither the predicates nor the handler run");
   end Test_Middleware_Raise_Pre_Stage;

   procedure Test_Middleware_Raise_Runs_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise with an exit-0 run is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post1", "The post hook runs exactly once after the raise");
   end Test_Middleware_Raise_Runs_Post_Hook;

   procedure Test_Middleware_Raise_Before_Handler_Runs_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise before Next is a callback error");
      Assert (Get_Log = "mw_raise_before,post1", "The post hook runs once; the handler does not");
   end Test_Middleware_Raise_Before_Handler_Runs_Post_Hook;

   procedure Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Success, "A non-zero exit code is kept with a raise");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code 4 should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post1", "The post hook runs exactly once after the raise");
   end Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook;

   procedure Test_Middleware_Raise_Then_Post_Hook_Raises is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Raising_Post_Hook_Engine'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The middleware raise keeps its callback error status");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should be reported");
      Assert
        (Get_Log = "mw_before,handler,mw_raise_after,post_raise",
         "The raising post hook runs once, after the middleware raise");
   end Test_Middleware_Raise_Then_Post_Hook_Raises;

   procedure Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3 is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Hook (Engine, Exec.On_Post_Handler, Rejecting_Post_Hook'Access, 1);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise keeps its callback error status over the rejection");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "The rejecting post hook runs once");
   end Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3;

   procedure Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Hook (Engine, Exec.On_Post_Handler, Rejecting_Post_Hook'Access, 1);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Success, "The handler's non-zero exit code keeps the success status");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code 4 should be kept over the rejection");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "The rejecting post hook runs once");
   end Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code;

   procedure Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raise before the prerequisites is a callback error");
      Assert (Get_Log = "mw_raise_before", "No handler and no post hook after a pre-stage raise");
   end Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook;

   procedure Test_Middleware_Pre_Stage_Error_Skips_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "A pre-stage middleware error is a middleware error");
      Assert (Get_Log = "mw_error", "No handler and no post hook after a pre-stage middleware error");
   end Test_Middleware_Pre_Stage_Error_Skips_Post_Hook;

   procedure Test_Middleware_Handler_Exception_Is_Callback_Error is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raising handler is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Result.Callback_Raised, "The handler exception should be reported");
      Assert (Get_Log = "mw_a_before,handler_raise,mw_a_after", "The middleware continues after the handler failure");
   end Test_Middleware_Handler_Exception_Is_Callback_Error;

   procedure Test_Handler_Raise_After_Exit_Code_Is_3 is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Then_Raise_Handler'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3, not 4");
   end Test_Handler_Raise_After_Exit_Code_Is_3;

   procedure Test_Handler_Raise_Under_Two_Middlewares is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error under two middlewares");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert
        (Get_Log = "mw_a_before,mw_b_before,handler_raise,mw_b_after,mw_a_after",
         "Both middlewares continue after Next, the handler ran once");
   end Test_Handler_Raise_Under_Two_Middlewares;

   procedure Test_Handler_Raise_Runs_Post_Hook_Once is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Get_Log = "handler_raise,post1", "The post hook runs exactly once after the raising handler");
   end Test_Handler_Raise_Runs_Post_Hook_Once;

   procedure Test_Handler_Raise_Discards_Report is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Report_Then_Raise_Handler'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Exit_Internal, "Exit code should be 3");
      Assert (Ctx.Reported_Count = 0, "The handler's report is discarded");
   end Test_Handler_Raise_Discards_Report;

   procedure Test_Handler_Raise_Post_Hook_Observes_Error is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := False;
      Seen_Exit_Code := 0;
      Seen_Message := Null_Unbounded_String;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Seen_Has_Error, "The post hook observes the callback error in the run's state");
      Assert
        (Seen_Exit_Code = Exit_Internal, "The post hook observes exit code 3, got" & Integer'Image (Seen_Exit_Code));
      Assert (Length (Seen_Message) > 0, "The post hook observes the callback message");
   end Test_Handler_Raise_Post_Hook_Observes_Error;

   procedure Test_Middleware_Raise_Post_Hook_Observes_Error is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := False;
      Seen_Exit_Code := 0;
      Seen_Message := Null_Unbounded_String;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The middleware raise is a callback error");
      Assert (Seen_Has_Error, "The post hook observes the middleware's callback error in the run's state");
      Assert
        (Seen_Exit_Code = Exit_Internal, "The post hook observes exit code 3, got" & Integer'Image (Seen_Exit_Code));
      Assert (Length (Seen_Message) > 0, "The post hook observes the callback message");
   end Test_Middleware_Raise_Post_Hook_Observes_Error;

   procedure Test_Exit_Four_Then_Middleware_Raise_Observes_4 is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := True;
      Seen_Exit_Code := 0;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler's exit code 4 is the run's code");
      Assert (not Seen_Has_Error, "First failure wins: no callback error is recorded over exit code 4");
      Assert (Seen_Exit_Code = 4, "The post hook observes exit code 4, got" & Integer'Image (Seen_Exit_Code));
   end Test_Exit_Four_Then_Middleware_Raise_Observes_4;

   procedure Test_Raising_Post_Hook_Ends_Its_Point is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Raising_Post_Hook_Engine'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raising post hook is a callback error");
      Assert
        (Get_Log = "handler,post_raise",
         "The later post hook of the same point does not run after a raise, got: " & Get_Log);
   end Test_Raising_Post_Hook_Ends_Its_Point;

   procedure Test_Middleware_Short_Circuit_No_Next is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Count_Short_Circuit_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_B_Short_Circuit'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "A short-circuit without an error is a success");
      Assert (Get_Log = "mw_b_only", "A middleware that does not call Next stops the chain");
   end Test_Middleware_Short_Circuit_No_Next;

   procedure Test_Middleware_Chain_Is_Per_Run is
      Raising_Engine : Exec.Execution_Engine := Exec.Create_Engine;
      Clean_Engine   : Exec.Execution_Engine := Exec.Create_Engine;
      Context        : Ctx.Execution_Context := Create_Test_Context;
      Result         : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Raising_Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Raising_Engine, 1, Raise_Before_Next'Access);
      Clear_Log;
      Exec.Execute_Command (Raising_Engine, Context, Result);
      Assert (Result.Status = Exec.Exec_Callback_Error, "The first run raises");

      Exec.Attach_Handler (Clean_Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Clean_Engine, 1, Middleware_Log'Access);
      Context := Create_Test_Context;
      Clear_Log;
      Exec.Execute_Command (Clean_Engine, Context, Result);
      Assert (Exec.Is_Success (Result), "The following run completes normally");
      Assert (Get_Log = "mw_before,handler,mw_after", "The following run runs its full chain");
   end Test_Middleware_Chain_Is_Per_Run;

   procedure Test_Middleware_Priority is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Add in reverse priority order to verify sorting
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 50);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 25);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Priority should determine order");
   end Test_Middleware_Priority;

   procedure Test_Middleware_Next_Called_Twice is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Twice_Handler_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Count_Twice_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Next_Twice'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert
        (Twice_Handler_Calls = 1,
         "a second Next must be a no-op, handler ran" & Natural'Image (Twice_Handler_Calls) & " times");
      Assert (Get_Log = "mw_before,handler,mw_after", "the second Next must not re-enter; log: " & Get_Log);
   end Test_Middleware_Next_Called_Twice;

   procedure Test_Nested_Middleware_Chains_Independent is
      Engine        : Exec.Execution_Engine := Exec.Create_Engine;
      Outer_Context : Ctx.Execution_Context := Create_Test_Context;
      Result        : Exec.Execution_Result;
   begin
      Clear_Log;
      Outer_Nested_Calls := 0;
      Inner_Nested_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Nested_Outer_Handler'Access);
      Exec.Attach_Handler (Engine, 2, Nested_Inner_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Runs_Nested_Chain'Access);
      Exec.Register_Middleware (Engine, 2, Nested_Inner_Middleware'Access);
      Nested_Mw_Engine := Engine;
      Nested_Mw_Context := Ctx.Create_Context (2);
      Exec.Execute_Command (Engine, Outer_Context, Result);

      Assert (Exec.Is_Success (Result), "Outer execution should succeed");
      Assert (Outer_Nested_Calls = 1, "the outer handler runs once, got" & Natural'Image (Outer_Nested_Calls));
      Assert (Inner_Nested_Calls = 1, "the inner handler runs once, got" & Natural'Image (Inner_Nested_Calls));
      Assert
        (Get_Log
         = "outer_mw_before,inner_mw_before,inner_handler,inner_mw_after,"
           & "outer_mw_nested_done,outer_handler,outer_mw_after",
         "nested chains must be independent; log: " & Get_Log);
   end Test_Nested_Middleware_Chains_Independent;

   procedure Test_Second_Next_After_Short_Circuit_Is_No_Op is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Short_Circuit_Handler_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Count_Short_Circuit_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A_Next_Twice'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_B_Short_Circuit'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert
        (Short_Circuit_Handler_Calls = 0,
         "the handler must not run after a short-circuiting inner middleware, ran"
         & Natural'Image (Short_Circuit_Handler_Calls) & " times");
      Assert
        (Get_Log = "mw_a_before,mw_b_only,mw_a_after",
         "the second Next must not re-dispatch past the short-circuit; log: " & Get_Log);
   end Test_Second_Next_After_Short_Circuit_Is_No_Op;

   procedure Test_Error_From_Handler is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error status");
      Assert (Exec.Exit_Code_Of (Result) /= 0, "Exit code should be non-zero");
   end Test_Error_From_Handler;

   procedure Test_Error_From_Middleware is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error status");
   end Test_Error_From_Middleware;

   procedure Test_Error_From_Post_Hook is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_Error'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Post_Hook_Error, "Should return post-hook error status");
      Assert (Get_Log = "handler,post_error", "Handler should run before post-hook error");
   end Test_Error_From_Post_Hook;

   --  Added: the continuation is a value; a copy kept past its stage is
   --  rejected by the slot check, and no run state is read.
   procedure Test_Escaped_Continuation_After_Stage_Is_Rejected is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Before  : Natural;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Keep_Next_Then_Proceed'Access);
      Exec.Execute_Command (Engine, Context, Result);
      Assert (Get_Log = "handler,mw_kept", "The stage ran and returned: " & Get_Log);

      --  The stage is over. The kept continuation names a released slot.
      Before := Exec.Stale_Rejections;
      Clear_Log;
      Exec.Proceed (Saved_Outer, Context);
      Assert (Exec.Stale_Rejections = Before + 1, "A continuation kept past its stage is rejected");
      Assert (Get_Log = "", "A rejected continuation runs nothing");

      --  A later stage reuses the slot under a new run id. The continuation of
      --  the earlier run, used in the middle of the new run, is rejected.
      Engine := Exec.Create_Engine;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Proceed_Saved_Outer_Then_Next'Access);
      Context := Create_Test_Context;
      Before := Exec.Stale_Rejections;
      Clear_Log;
      Exec.Execute_Command (Engine, Context, Result);
      Assert (Exec.Stale_Rejections = Before + 1, "A continuation of an earlier run is rejected after slot reuse");
      Assert (Get_Log = "mw_before,handler,mw_after", "Only the new run's log remains: " & Get_Log);
   end Test_Escaped_Continuation_After_Stage_Is_Rejected;

   --  Added: a continuation of a frame that already returned is rejected by the
   --  core token, inside the same stage.
   procedure Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Before  : Natural;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Retries_Inner_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Keep_Inner_Next'Access, Priority => 200);
      Before := Exec.Stale_Rejections;
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Stale_Rejections = Before + 1, "A continuation of a returned frame is rejected");
      Assert
        (Get_Log = "mw_outer_before,handler,mw_inner_kept,mw_after_stale",
         "The rejected Proceed runs nothing: " & Get_Log);
   end Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected;

   --  Added: the driver's per-action check. A stage of one middleware and a
   --  handler emits Enter and Run_Handler, and each is paired with its callback
   --  (2 pairs per run); a stage with no handler emits Chain_End only.
   procedure Test_Driver_Per_Action_Pairs is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Pairs   : Natural;
      Stages  : Natural;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Pairs := Exec.Action_Pairs_Checked;
      Stages := Exec.Stages_Checked;
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Action_Pairs_Checked - Pairs = 2, "one middleware and the handler: two pairs");
      Assert (Exec.Stages_Checked - Stages = 2, "the pre stage and the handler stage are both checked");
   end Test_Driver_Per_Action_Pairs;

   --  Added (P1-b): an enclosing middleware's effect after an inner raise is part
   --  of the state the chain leaves, so it decides the status (main:
   --  Raised_Callback_Result runs after the chain returns, no freeze).
   procedure Outer_Sets_Error_After_Inner_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, "outer error after inner raise");
      Append_Log ("mw_a_after");
   end Outer_Sets_Error_After_Inner_Next;

   procedure Outer_Sets_Exit_After_Inner_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Continuation) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Exit_Code (Context, 5);
      Append_Log ("mw_a_after");
   end Outer_Sets_Exit_After_Inner_Next;

   procedure Test_Outer_Error_After_Inner_Raise_Is_Kept is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Sets_Error_After_Inner_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "The outer error after the raise is the run's error");
      Assert
        (Exec.Error_Message_Of (Result) = "outer error after inner raise",
         "The outer error message is the run's message, got: " & Exec.Error_Message_Of (Result));
      Assert (Result.Callback_Raised, "The inner raise is still reported");
      Assert (Get_Log = "mw_a_before,mw_raise_before,mw_a_after", "The outer middleware resumes: " & Get_Log);
   end Test_Outer_Error_After_Inner_Raise_Is_Kept;

   procedure Test_Outer_Exit_After_Inner_Raise_Is_Kept is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Sets_Exit_After_Inner_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Priority => 200);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Result.Status = Exec.Exec_Success, "A non-zero exit code set after the raise keeps the success status");
      Assert (Exec.Exit_Code_Of (Result) = 5, "The outer exit code 5 is the run's code, got" & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert (Result.Callback_Raised, "The inner raise is still reported");
   end Test_Outer_Exit_After_Inner_Raise_Is_Kept;

   --  Added (P2-a): each kind of action the core emits is counted. One
   --  middleware that calls Next twice, and a handler: the pre stage emits
   --  Chain_End; the handler stage emits Enter and Run_Handler, paired with their
   --  callbacks, and a second Next emits Noop.
   procedure Test_Driver_Action_Kinds is
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Pairs   : constant Natural := Exec.Action_Pairs_Checked;
      Noops   : constant Natural := Exec.Noop_Actions;
      Ends    : constant Natural := Exec.Chain_End_Actions;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Next_Twice'Access);
      Exec.Execute_Command (Engine, Context, Result);

      Assert (Exec.Action_Pairs_Checked - Pairs = 2, "Enter and Run_Handler are paired with their callbacks");
      Assert (Exec.Noop_Actions - Noops = 1, "the second Next is one Noop action");
      Assert (Exec.Chain_End_Actions - Ends = 1, "the pre stage without middleware or handler is one Chain_End");
   end Test_Driver_Action_Kinds;

   ---------------------------------------------------------------------------
   --  The harness
   ---------------------------------------------------------------------------

   type Test_Procedure is access procedure;

   type Test_Case is record
      Name : Unbounded_String;
      Run  : Test_Procedure;
   end record;

   function T (Name : String; Run : Test_Procedure) return Test_Case
   is (Name => To_Unbounded_String (Name), Run => Run);

   Cases : constant array (Positive range <>) of Test_Case :=
     [T ("Test_Single_Middleware", Test_Single_Middleware'Access),
      T ("Test_Middleware_Chain", Test_Middleware_Chain'Access),
      T ("Test_Middleware_Wrapping", Test_Middleware_Wrapping'Access),
      T ("Test_Global_Middleware", Test_Global_Middleware'Access),
      T ("Test_Middleware_Error", Test_Middleware_Error'Access),
      T ("Test_Middleware_Raise_Before_Next", Test_Middleware_Raise_Before_Next'Access),
      T ("Test_Middleware_Raise_After_Next_Handler_Ok", Test_Middleware_Raise_After_Next_Handler_Ok'Access),
      T ("Test_Middleware_Raise_After_Next_Handler_Error", Test_Middleware_Raise_After_Next_Handler_Error'Access),
      T ("Test_Middleware_Raise_After_Next_Handler_Exit_Code",
         Test_Middleware_Raise_After_Next_Handler_Exit_Code'Access),
      T ("Test_Middleware_Raise_Discards_Own_Effects_Before_Next",
         Test_Middleware_Raise_Discards_Own_Effects_Before_Next'Access),
      T ("Test_Middleware_Raise_Discards_Own_Effects_After_Next",
         Test_Middleware_Raise_Discards_Own_Effects_After_Next'Access),
      T ("Test_Middleware_Report_Then_Raise", Test_Middleware_Report_Then_Raise'Access),
      T ("Test_Middleware_Raise_Stops_Rest_Of_Chain", Test_Middleware_Raise_Stops_Rest_Of_Chain'Access),
      T ("Test_Middleware_Raise_Pre_Stage", Test_Middleware_Raise_Pre_Stage'Access),
      T ("Test_Middleware_Raise_Runs_Post_Hook", Test_Middleware_Raise_Runs_Post_Hook'Access),
      T ("Test_Middleware_Raise_Before_Handler_Runs_Post_Hook",
         Test_Middleware_Raise_Before_Handler_Runs_Post_Hook'Access),
      T ("Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook",
         Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook'Access),
      T ("Test_Middleware_Raise_Then_Post_Hook_Raises", Test_Middleware_Raise_Then_Post_Hook_Raises'Access),
      T ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3",
         Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3'Access),
      T ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code",
         Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code'Access),
      T ("Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook", Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook'Access),
      T ("Test_Middleware_Pre_Stage_Error_Skips_Post_Hook", Test_Middleware_Pre_Stage_Error_Skips_Post_Hook'Access),
      T ("Test_Middleware_Handler_Exception_Is_Callback_Error",
         Test_Middleware_Handler_Exception_Is_Callback_Error'Access),
      T ("Test_Handler_Raise_After_Exit_Code_Is_3", Test_Handler_Raise_After_Exit_Code_Is_3'Access),
      T ("Test_Handler_Raise_Under_Two_Middlewares", Test_Handler_Raise_Under_Two_Middlewares'Access),
      T ("Test_Handler_Raise_Runs_Post_Hook_Once", Test_Handler_Raise_Runs_Post_Hook_Once'Access),
      T ("Test_Handler_Raise_Discards_Report", Test_Handler_Raise_Discards_Report'Access),
      T ("Test_Handler_Raise_Post_Hook_Observes_Error", Test_Handler_Raise_Post_Hook_Observes_Error'Access),
      T ("Test_Middleware_Raise_Post_Hook_Observes_Error", Test_Middleware_Raise_Post_Hook_Observes_Error'Access),
      T ("Test_Exit_Four_Then_Middleware_Raise_Observes_4", Test_Exit_Four_Then_Middleware_Raise_Observes_4'Access),
      T ("Test_Raising_Post_Hook_Ends_Its_Point", Test_Raising_Post_Hook_Ends_Its_Point'Access),
      T ("Test_Middleware_Short_Circuit_No_Next", Test_Middleware_Short_Circuit_No_Next'Access),
      T ("Test_Middleware_Chain_Is_Per_Run", Test_Middleware_Chain_Is_Per_Run'Access),
      T ("Test_Middleware_Priority", Test_Middleware_Priority'Access),
      T ("Test_Middleware_Next_Called_Twice", Test_Middleware_Next_Called_Twice'Access),
      T ("Test_Nested_Middleware_Chains_Independent", Test_Nested_Middleware_Chains_Independent'Access),
      T ("Test_Second_Next_After_Short_Circuit_Is_No_Op", Test_Second_Next_After_Short_Circuit_Is_No_Op'Access),
      T ("Test_Error_From_Handler", Test_Error_From_Handler'Access),
      T ("Test_Error_From_Middleware", Test_Error_From_Middleware'Access),
      T ("Test_Error_From_Post_Hook", Test_Error_From_Post_Hook'Access),
      T ("ADDED Test_Escaped_Continuation_After_Stage_Is_Rejected",
         Test_Escaped_Continuation_After_Stage_Is_Rejected'Access),
      T ("ADDED Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected",
         Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected'Access),
      T ("ADDED Test_Driver_Per_Action_Pairs", Test_Driver_Per_Action_Pairs'Access),
      T ("ADDED Test_Driver_Action_Kinds", Test_Driver_Action_Kinds'Access),
      T ("ADDED Test_Outer_Error_After_Inner_Raise_Is_Kept", Test_Outer_Error_After_Inner_Raise_Is_Kept'Access),
      T ("ADDED Test_Outer_Exit_After_Inner_Raise_Is_Kept", Test_Outer_Exit_After_Inner_Raise_Is_Kept'Access)];

   Passed : Natural := 0;
   Failed : Natural := 0;

   procedure Run_All is
   begin
   Ada.Text_IO.Put_Line ("S1 test driver: libs/cli middleware tests on the proved core");
   for C of Cases loop
      Failed_Assertions := 0;
      S1_Context.Clear_Reported;
      Clear_Log;
      begin
         C.Run.all;
      exception
         when E : others =>
            Failed_Assertions := Failed_Assertions + 1;
            Ada.Text_IO.Put_Line ("      raised: " & Ada.Exceptions.Exception_Name (E) & ": "
                                  & Ada.Exceptions.Exception_Message (E));
      end;
      if Failed_Assertions = 0 then
         Passed := Passed + 1;
         Ada.Text_IO.Put_Line ("PASS  " & To_String (C.Name));
      else
         Failed := Failed + 1;
         Ada.Text_IO.Put_Line ("FAIL  " & To_String (C.Name) & " (" & Natural'Image (Failed_Assertions) & " failed)");
      end if;
   end loop;

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line
     ("Tests:" & Natural'Image (Cases'Length) & ", passed:" & Natural'Image (Passed)
      & ", failed:" & Natural'Image (Failed));
   Ada.Text_IO.Put_Line
     ("Stale continuations rejected in the session:" & Natural'Image (Exec.Stale_Rejections)
      & "; per-action pairs checked:" & Natural'Image (Exec.Action_Pairs_Checked)
      & "; stages checked:" & Natural'Image (Exec.Stages_Checked));

   if Failed /= 0 then
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
   end Run_All;

end S1_Tests;
