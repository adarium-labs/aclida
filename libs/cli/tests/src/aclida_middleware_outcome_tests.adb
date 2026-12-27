-------------------------------------------------------------------------------
--  Aclida_Middleware_Outcome_Tests - Pins Middleware, Predicate and Driver Outcomes (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida_Execution_Mirror;
with Ada.Assertions;
with Ada.Exceptions;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Context.Observation;
with Aclida.CLI.Execution_Machine;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Middleware_Chain;
with Aclida.CLI.Middleware_Chain.Callbacks;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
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
      Seen_Message := To_String_Type (Ctx.Get_Error_Message (Context));
   end Observe;

   --  Nested Execute_Command started from a middleware (a nested public Run is rejected, llr_1_cmd.18):
   --  its status and exit code, kept for the test.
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

   procedure Failing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Error (Context, To_String_Type ("handler error"));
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

   procedure Nested_Raising_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("nested_handler");
      raise Program_Error with "nested boom";
   end Nested_Raising_Handler;

   ---------------------------------------------------------------------------
   --  Hooks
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

   --  Legacy post hook: sets an error and continues.
   --  Legacy post hook: sets an error and then an exit code, and continues.
   procedure Post_Error_Then_Exit_Seven (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("post error"));
      Ctx.Set_Exit_Code (Context, 7);
      Append_Log ("post_error");
   end Post_Error_Then_Exit_Seven;

   --  Legacy post hook: sets the same error text as the handler, and continues.
   procedure Post_Repeats_Handler_Error (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("handler error"));
      Append_Log ("post_repeat");
   end Post_Repeats_Handler_Error;

   --  Named post hook: sets its own error text and rejects.
   procedure Post_Rejects_With_Text
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, To_String_Type ("post rejection"));
      Append_Log ("post_reject");
      Result := Hks.Hook_Types.Hook_Error;
   end Post_Rejects_With_Text;

   --  Pre-prerequisite middleware: chooses exit code 5 without failing, then continues.
   procedure Pre_Stage_Exit_Five (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_pre");
      Ctx.Set_Exit_Code (Context, 5);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_pre_after");
   end Pre_Stage_Exit_Five;

   --  Legacy post hook: clears the error state, then records a later error.
   procedure Post_Clear_Then_Set_Later (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Clear_Error (Context);
      Ctx.Set_Error (Context, To_String_Type ("later"));
      Append_Log ("post_clear_later");
   end Post_Clear_Then_Set_Later;

   --  Middleware: calls Next, clears the error state, then records a later error.
   procedure Clear_Middleware_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Clear_Error (Context);
      Ctx.Set_Error (Context, To_String_Type ("later"));
      Append_Log ("mw_clear_later");
   end Clear_Middleware_After_Next;

   --  Legacy post hook: records two later errors, the second repeating a part of the first.
   procedure Post_Sets_Ab_Then_B (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("a; b"));
      Ctx.Set_Error (Context, To_String_Type ("b"));
      Append_Log ("post_ab_b");
   end Post_Sets_Ab_Then_B;

   procedure Post_Error_Continue (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("post error"));
      Append_Log ("post_error");
   end Post_Error_Continue;

   --  Named pre hook: sets an error and continues (a legacy pre hook that sets an error short-circuits the point).
   procedure Pre_Error_Continue
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, To_String_Type ("pre error"));
      Append_Log ("pre_error");
      Result := Hks.Hook_Types.Hook_Continue;
   end Pre_Error_Continue;

   --  Named pre hook: sets its own error text and rejects.
   procedure Pre_Rejects_With_Text
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, To_String_Type ("pre rejection"));
      Append_Log ("pre_reject");
      Result := Hks.Hook_Types.Hook_Error;
   end Pre_Rejects_With_Text;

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

   --  Sets an error, then calls Next: the handler still runs, and its error is a second failure.
   procedure Error_Before_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Ctx.Set_Error (Context, To_String_Type ("outer error"));
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Error_Before_Next;

   --  Calls Next without an effect of its own: a middleware between the failing one and the handler.
   procedure Pass_Through (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_pass");
      Exec.Proceed (Next, Context);
   end Pass_Through;

   --  Calls Next; the inner middleware raised; then sets an error.
   procedure Error_After_Inner_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("outer error"));
      Append_Log ("mw_error_after_inner");
   end Error_After_Inner_Raise;

   --  Calls Next, then sets exit code 9: a failure recorded below it keeps its exit code.
   procedure Exit_Nine_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Exit_Code (Context, 9);
      Append_Log ("mw_exit_after_next");
   end Exit_Nine_After_Next;

   --  Calls Next, which succeeds with no failure below; then sets an error and exit code 4. The failure is the
   --  frame's own, so its writer keeps the exit code.
   procedure Error_And_Exit_Four_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("own error"));
      Ctx.Set_Exit_Code (Context, 4);
      Append_Log ("mw_error_exit_after_next");
   end Error_And_Exit_Four_After_Next;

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

   --  Executes a command on its own engine (a nested Execute_Command) before it continues the outer chain.
   procedure Outer_Runs_Raising_Nested_Run (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      Nested_Result : Exec.Execution_Result;
   begin
      Append_Log ("mw_before");
      Aclida_Execution_Mirror.Execute_Checked (Nested_Engine, Nested_Context, Nested_Result);
      Nested_Status := Nested_Result.Status;
      Nested_Exit_Code := Exec.Exit_Code_Of (Nested_Result);
      Nested_Raised := Exec.Callback_Raised_Of (Nested_Result);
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
      Aclida_Execution_Mirror.Execute_Checked (Empty_Engine, Empty_Context, Nested_Result);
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

   --  Changed by human decision 2026-11-07 (first failure wins): the middleware's error keeps its status
   --  and message; the rejection repeats the same text, so it is not added again.
   procedure Test_Outer_Error_After_Next_Then_Post_Hook_Rejects (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_After_Next'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Middleware_Error,
         "a middleware error keeps its status over a rejecting post hook (first failure wins)");
      Assert (not Exec.Callback_Raised_Of (Result), "no middleware raised");
      --  Changed by the review of c51982c (point 2): the rejecting hook sets no text, so its default text follows.
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result))
         = To_String_Type ("outer error; a hook stopped the run at On_Post_Handler"),
         "the middleware message is kept, the default rejection text after it; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Exit_Code_Of (Result) = 1, "the middleware's exit code 1 is kept");
      Assert (Seen_Has_Error, "the post hook observes the middleware error");
      Assert (Seen_Exit_Code = 1, "the post hook observes exit code 1 (the default error code)");
      Assert (Seen_Message = To_String_Type ("outer error"), "the post hook observes the middleware message");
      Assert (Get_Log = "mw_before,handler,mw_error_after_next,post_reject", "the handler ran, then the post hook");
   end Test_Outer_Error_After_Next_Then_Post_Hook_Rejects;

   --  Changed by human decision 2026-11-07 (first failure wins): the raise is the first failure, so an exit code
   --  the outer middleware sets after it does not replace the callback error.
   procedure Test_Outer_Exit_After_Inner_Raise_Does_Not_Replace_Raise (T : in out Outcome_Test) is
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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "the raise is the first failure: a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3, not 5");
      Assert (Exec.Callback_Raised_Of (Result), "the inner raise is reported");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "middleware boom"),
         "the raise message is reported");
      Assert (Get_Log = "mw_before,mw_raise_before,mw_exit_after_inner", "the handler does not run");
   end Test_Outer_Exit_After_Inner_Raise_Does_Not_Replace_Raise;

   --  Changed by human decision 2026-11-07 (first failure wins): the raise is the first failure, so the error
   --  the outer middleware sets after it is discarded.
   procedure Test_Outer_Error_After_Inner_Raise_Does_Not_Replace_Raise (T : in out Outcome_Test) is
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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "the raise is the first failure: a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3, not 1");
      Assert
        (Text_Contains (To_String_Type (Exec.Error_Message_Of (Result)), "middleware boom"),
         "the raise message is the run's message");
      Assert
        (not Text_Contains (To_String_Type (Exec.Error_Message_Of (Result)), "outer error"),
         "the later error does not replace it");
      Assert (Seen_Has_Error, "the post hook observes the callback error");
      Assert (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the post hook observes exit code 3");
      Assert (Text_Contains (Seen_Message, "middleware boom"), "the post hook observes the raise message");
      Assert
        (Get_Log = "mw_before,mw_raise_before,mw_error_after_inner,post_observe",
         "the post hook runs once; the handler does not");
   end Test_Outer_Error_After_Inner_Raise_Does_Not_Replace_Raise;

   --  Changed by human decision 2026-11-07: the rejection's text is not repeated when it is the message already
   --  recorded by the raise.
   procedure Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message (T : in out Outcome_Test) is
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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "the raise keeps its status over the rejection");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "middleware boom"),
         "the raise message is kept");
      --  Changed by the review of c51982c (point 2): the hook sets no text, so its default text is added once.
      Assert
        (Text_Contains
           (To_String_Type (Exec.Callback_Message_Of (Result)), "; a hook stopped the run at On_Post_Handler"),
         "the default rejection text follows the raise message; got: "
         & As_UTF_8 (To_String_Type (Exec.Callback_Message_Of (Result))));
      Assert (Seen_Has_Error, "the post hook observes the callback error");
      Assert (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the post hook observes exit code 3");
      Assert (Text_Contains (Seen_Message, "middleware boom"), "the post hook observes the raise message");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "the rejecting post hook runs once");
   end Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message;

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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The inner raise came first; the outer raise after its Next does not replace the message.
      Assert (Result.Status = Exec.Exec_Callback_Error, "the run is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "middleware boom"),
         "the first raise message is kept");
      Assert
        (not Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "outer boom"),
         "the second raise message is not reported");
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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The checkpoint after Next keeps the handler's exit code 4 and drops the frame's own error.
      Assert (Result.Status = Exec.Exec_Success, "the handler's exit code keeps the run a success status");
      Assert (Exec.Exit_Code_Of (Result) = 4, "the handler's exit code 4 is kept, not 3");
      Assert (Exec.Callback_Raised_Of (Result), "the raise is still reported");
      Assert (Get_Log = "mw_before,handler", "the handler ran before the raise");
   end Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit;

   ---------------------------------------------------------------------------
   --  Test Cases - First Failure Wins for Plain Errors and Rejections (human decision 2026-11-07)
   ---------------------------------------------------------------------------

   procedure Test_Handler_Error_Then_Post_Hook_Rejects_Keeps_Handler_Status (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's error keeps its status over the rejection");
      Assert (Exec.Exit_Code_Of (Result) = 1, "the handler's exit code 1 is kept");
      --  Changed by the review of c51982c (point 2): the rejecting hook sets no text, so its default text follows.
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result))
         = To_String_Type ("handler error; a hook stopped the run at On_Post_Handler"),
         "the handler's message is kept, the default rejection text after it; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Seen_Has_Error, "the post hook observes the handler error");
      Assert (Get_Log = "handler,post_reject", "the rejecting post hook runs once");
   end Test_Handler_Error_Then_Post_Hook_Rejects_Keeps_Handler_Status;

   procedure Test_Post_Hook_Error_Then_Rejection_Keeps_First_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Error_Continue'Access, Priority => 100);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Post_Hook_Error, "the first post hook's error keeps the run's status");
      Assert (Exec.Exit_Code_Of (Result) = 1, "its exit code 1 is kept");
      --  Changed by the review of c51982c (point 2): the rejecting hook sets no text, so its default text follows.
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result))
         = To_String_Type ("post error; a hook stopped the run at On_Post_Handler"),
         "its message is kept, the default rejection text after it; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Seen_Message = To_String_Type ("post error"), "the later hook observes the first error");
      Assert (Get_Log = "handler,post_error,post_reject", "the later hook still runs; the rejection does not replace");
   end Test_Post_Hook_Error_Then_Rejection_Keeps_First_Error;

   procedure Test_Pre_Hook_Error_Then_Rejection_Keeps_First_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Pre_Error_Continue'Access, 1, Priority => 100);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Pre_Rejects_With_Text'Access, 1, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The first error keeps the status; the rejection's own text is reported after "; ".
      Assert (Result.Status = Exec.Exec_Pre_Hook_Error, "the first pre hook's error keeps the run's status");
      Assert (Exec.Exit_Code_Of (Result) = 1, "its exit code 1 is kept");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("pre error; pre rejection"),
         "the rejection is reported after the first error; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Get_Log = "pre_error,pre_reject", "the handler does not run");
   end Test_Pre_Hook_Error_Then_Rejection_Keeps_First_Error;

   procedure Test_Middleware_Error_Then_Handler_Error_Keeps_First_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_Before_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The middleware's error is the first failure; the handler's error does not replace it.
      Assert (Result.Status = Exec.Exec_Middleware_Error, "the middleware's error keeps its status");
      --  Changed by the review of d175042 (point 2): the later handler error is reported after the first.
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("outer error; handler error"),
         "the middleware's message is kept, the later error after it; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Exit_Code_Of (Result) = 1, "its exit code 1 is kept");
      Assert (Get_Log = "mw_before,handler,mw_after", "the handler still runs after the middleware's Next");
   end Test_Middleware_Error_Then_Handler_Error_Keeps_First_Error;

   --  Added by human decision 2026-11-08 (first failure wins): a middleware's error recorded before its Next keeps
   --  its status, exit code and message when the handler raises after it. The raise is reported in the callback
   --  message, and the post hook observes the recorded failure.
   procedure Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_Before_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "the middleware's error keeps its status over the raise");
      Assert
        (Exec.Exit_Code_Of (Result) = 1,
         "the middleware's exit code 1 is kept; got" & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("outer error"),
         "the middleware's message is kept; got: " & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Callback_Raised_Of (Result), "the handler's raise is reported");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "handler boom"),
         "the raise message is reported");
      Assert (Seen_Has_Error, "the post hook observes the recorded failure");
      Assert (Seen_Exit_Code = 1, "the post hook observes exit code 1");
      Assert (Seen_Message = To_String_Type ("outer error"), "the post hook observes the middleware message");
      Assert
        (Get_Log = "mw_before,handler_raise,mw_after,post_observe",
         "the handler raised, the middleware continued, then the post hook; got: " & Get_Log);
   end Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure;

   --  Added by human decision 2026-11-08: the same, with a middleware between the failing one and the handler. The
   --  phase transitions of the chain below the failure (into the middleware and into the handler) keep the failure.
   procedure Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_Before_Next'Access);
      Exec.Register_Middleware (Engine, 1, Pass_Through'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "the middleware's error keeps its status over the raise");
      Assert (Exec.Exit_Code_Of (Result) = 1, "the middleware's exit code 1 is kept");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("outer error"),
         "the middleware's message is kept; got: " & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Callback_Raised_Of (Result), "the handler's raise is reported");
      Assert
        (Get_Log = "mw_before,mw_pass,handler_raise,mw_after",
         "the handler raised below a middleware that passed through; got: " & Get_Log);
   end Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure;

   --  Added by human decision 2026-11-08: a phase transition never erases a recorded failure (first failure wins,
   --  llr_1_cmd.22). Clear_Error ends the failure, and a later transition is then a plain one.
   procedure Test_Set_Phase_Keeps_Recorded_Failure (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      use type Ctx.Execution_Phase;
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));
      Ctx.Set_Phase (Context, Ctx.Phase_Handler);
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Error, "a phase transition keeps the error phase");
      Assert (Ctx.Has_Error (Context), "the failure is still an error after the transition");
      Ctx.Set_Phase (Context, Ctx.Phase_Post_Hooks);
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("first"), "the recorded message is kept");

      Ctx.Clear_Error (Context);
      Ctx.Set_Phase (Context, Ctx.Phase_Handler);
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Handler, "without a failure the phase is set");
   end Test_Set_Phase_Keeps_Recorded_Failure;

   --  Added by human decision 2026-11-08 (plan step 8): a later failure text is reported once, wherever it stands
   --  in the message. The texts "b", "c", "b" after "a" report "a; b; c" (the repeat is not appended again).
   procedure Test_Repeated_Failure_Text_Is_Reported_Once (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Error (Context, To_String_Type ("a"));
      Ctx.Set_Error (Context, To_String_Type ("b"));
      Ctx.Set_Error (Context, To_String_Type ("c"));
      Ctx.Set_Error (Context, To_String_Type ("b"));
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("a; b; c"),
         "a repeated later text is not reported again; got: "
         & As_UTF_8 (To_String_Type (Ctx.Get_Error_Message (Context))));
      --  A text is matched whole: "y" is not a repeat of the text "x; y" reported before it.
      Ctx.Clear_Error (Context);
      Ctx.Set_Error (Context, To_String_Type ("a"));
      Ctx.Set_Error (Context, To_String_Type ("x; y"));
      Ctx.Set_Error (Context, To_String_Type ("y"));
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("a; x; y; y"),
         "a text inside a reported text is still reported; got: "
         & As_UTF_8 (To_String_Type (Ctx.Get_Error_Message (Context))));
      --  A text with a NUL is not matched through the NUL-delimited key: "b" after "x<NUL>b" is a new text.
      Ctx.Clear_Error (Context);
      Ctx.Set_Error (Context, To_String_Type ("a"));
      Ctx.Set_Error (Context, To_String_Type ("x" & Character'Val (0) & "b"));
      Ctx.Set_Error (Context, To_String_Type ("b"));
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("a; x" & Character'Val (0) & "b; b"),
         "a text after one with a NUL is not dropped as a repeat");
      --  A text containing a NUL equal to the first failure message is reported once: exact equality, not the key.
      Ctx.Clear_Error (Context);
      Ctx.Set_Error (Context, To_String_Type ("a" & Character'Val (0) & "b"));
      Ctx.Set_Error (Context, To_String_Type ("a" & Character'Val (0) & "b"));
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("a" & Character'Val (0) & "b"),
         "a NUL text equal to the first message is reported once");
   end Test_Repeated_Failure_Text_Is_Reported_Once;

   --  Changed by human decision 2026-11-08 (plan step 8, strict first failure wins): an outer middleware's error is
   --  recorded before its Next, and the handler's set of exit code 4 is refused: the frozen exit code stays the
   --  recorded failure's code (1). The message stays the outer one.
   procedure Test_Outer_Error_Then_Handler_Exit_Is_Frozen (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_Before_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Exec.Exit_Code_Of (Result) = 1,
         "the recorded failure's exit code is frozen for the handler; got"
         & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("outer error"),
         "the outer middleware's message is kept; got: " & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Get_Log = "mw_before,handler,mw_after", "the handler ran after the outer error was recorded");
   end Test_Outer_Error_Then_Handler_Exit_Is_Frozen;

   procedure Test_Handler_Error_Then_Outer_Error_Keeps_First_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The handler's error is the first failure; the outer middleware's error after Next does not replace it.
      Assert (Result.Status = Exec.Exec_Middleware_Error, "the run's status is the middleware-level error");
      --  Changed by the review of d175042 (point 2): the later outer error is reported after the first.
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; outer error"),
         "the handler's message is kept, the later error after it; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Exit_Code_Of (Result) = 1, "its exit code 1 is kept");
      Assert (Get_Log = "mw_before,handler,mw_error_after_next", "the outer middleware runs to its end");
   end Test_Handler_Error_Then_Outer_Error_Keeps_First_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Driver Failures and Nested Execute_Command Inside a Chain (study 8.2)
   ---------------------------------------------------------------------------

   --  Human decision 2026-11-07 (review of d175042): a middleware cannot change the exit code of a failure recorded
   --  below it, after its Next returned.
   procedure Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Exit_Nine_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Exec.Exit_Code_Of (Result) = 1,
         "the handler's failure keeps exit code 1; got" & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert (Get_Log = "mw_before,handler,mw_exit_after_next", "the middleware ran to its end");
   end Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen;

   --  Review of acebdf9, point 1: a successful Next leaves no failure below the frame, so the frame's own failure
   --  and its exit code 4 are not frozen.
   procedure Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Error_And_Exit_Four_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Exec.Exit_Code_Of (Result) = 4,
         "the frame's own failure keeps its exit code 4; got" & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert
        (Get_Log = "mw_before,handler,mw_error_exit_after_next",
         "the handler ran, then the middleware set its error and exit code; log: " & Get_Log);
   end Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit;

   --  Human decision 2026-11-07 (review of d175042): once a failure is recorded its exit code is frozen.
   procedure Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Error_Then_Exit_Seven'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The handler's error records exit code 1; the post hook's later exit code 7 does not replace it.
      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's error keeps its status");
      Assert
        (Exec.Exit_Code_Of (Result) = 1,
         "the recorded failure's exit code is frozen at 1; got" & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert (Get_Log = "handler,post_error", "the post hook ran once");
   end Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen;

   --  Human decision 2026-11-07 (review of d175042): a later plain error is reported after the first, after "; ".
   procedure Test_Later_Plain_Error_Text_Is_Reported_After_First (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Error_Continue'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The post hook returns normally: its error text is not lost.
      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's error keeps its status");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; post error"),
         "the later error is reported after the first; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Exec.Exit_Code_Of (Result) = 1, "the exit code of the first failure is kept");
   end Test_Later_Plain_Error_Text_Is_Reported_After_First;

   --  Human decision 2026-11-07 (review of d175042): a rejection reports its text after the later plain errors too.
   procedure Test_Later_Rejection_Text_Joins_Later_Plain_Errors (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Error_Continue'Access, Priority => 100);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Post_Rejects_With_Text'Access, 1, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's error keeps its status");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; post error; post rejection"),
         "the rejection follows the later plain error; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
      Assert (Get_Log = "handler,post_error,post_reject", "both post hooks ran; the rejection did not replace");
   end Test_Later_Rejection_Text_Joins_Later_Plain_Errors;

   --  Human decision 2026-11-07: a later error that repeats a recorded text is not reported twice.
   procedure Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Repeats_Handler_Error'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error"),
         "the repeated text is not added again");
   end Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated;

   --  Terra review of d175042 (point 3), human decision: a non-zero exit code chosen before a raise is kept (layer 2),
   --  but the raise stays observable: the post hooks see the callback error and its message.
   procedure Test_Predicate_Raise_Keeps_Exit_And_Is_Observed (T : in out Outcome_Test) is
      --@covers llr_2_cmd_prerequisites.10 llr_1_cmd.22
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Test_Context;
      Result             : Exec.Execution_Result;
   begin
      Clear_Log;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Predicates.Require_Predicate (Gate_Raises'Access, Predicate_Name => "guard"));
      Context := Create_Context_For (Command_Definition);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Pre_Stage_Exit_Five'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Success, "the non-zero exit code chosen before the raise keeps the success status");
      Assert (Exec.Exit_Code_Of (Result) = 5, "exit code 5 is kept");
      Assert (Exec.Callback_Raised_Of (Result), "the raise is reported");
      Assert (Seen_Has_Error, "the post hook observes that a callback raised, although the exit code is kept");
      Assert (Seen_Exit_Code = 5, "the post hook observes exit code 5");
      Assert
        (Text_Contains (Seen_Message, "guard exploded"),
         "the post hook observes the raise message; got: " & As_UTF_8 (Seen_Message));
      Assert (Get_Log = "mw_pre,mw_pre_after,post_observe", "the handler does not run; the post hook does");
   end Test_Predicate_Raise_Keeps_Exit_And_Is_Observed;

   --  Terra review of c51982c (point 1): a post hook that clears the error state does not erase the first failure.
   procedure Test_Post_Hook_Clear_Error_Keeps_First_Failure (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Clear_Then_Set_Later'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's failure keeps its status");
      Assert (Exec.Exit_Code_Of (Result) = 1, "the handler's exit code 1 is kept");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; later"),
         "the later error is appended to the first failure; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
   end Test_Post_Hook_Clear_Error_Keeps_First_Failure;

   --  Terra review of c51982c (point 1): a middleware after its Next that clears the error state keeps the first
   --  failure.
   procedure Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Clear_Middleware_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "the handler's failure keeps its status");
      Assert (Exec.Exit_Code_Of (Result) = 1, "the handler's exit code 1 is kept");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; later"),
         "the later error is appended to the first failure; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
   end Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure;

   --  Terra review of c51982c (point 2): a rejecting hook that sets no text reports the default rejection text, once.
   procedure Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine_Plain  : Exec.Execution_Engine := Exec.Create_Engine;
      Engine        : Exec.Execution_Engine := Exec.Create_Engine;
      Context_Plain : Ctx.Execution_Context := Create_Test_Context;
      Context       : Ctx.Execution_Context := Create_Test_Context;
      Plain         : Exec.Execution_Result;
      Result        : Exec.Execution_Result;
   begin
      --  The default rejection text of this point, from a run without a recorded failure.
      Clear_Log;
      Exec.Attach_Handler (Engine_Plain, 1, Simple_Handler'Access);
      Exec.Register_Hook (Engine_Plain, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Plain := Aclida_Execution_Mirror.Execute_Checked (Engine_Plain, Context_Plain);
      Assert (Plain.Status = Exec.Exec_Post_Hook_Rejected, "the plain rejection is a post hook rejection");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Plain)) /= Empty_String, "the plain rejection has its default text");

      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Observe_And_Reject_Post_Hook'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's failure keeps its status");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result))
         = To_String_Type ("handler error; ") & To_String_Type (Exec.Error_Message_Of (Plain)),
         "the default rejection text follows the first failure, once; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
   end Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once;

   --  Terra review of c51982c (point 2): a rejecting hook that sets its own text reports it once, after the failure.
   procedure Test_Rejection_With_Own_Text_After_Failure_Appends_Once (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_3_hooks.14
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Post_Handler, Post_Rejects_With_Text'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "the handler's failure keeps its status");
      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; post rejection"),
         "the hook's own text follows the first failure, once; got: "
         & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
   end Test_Rejection_With_Own_Text_After_Failure_Appends_Once;

   --  Terra review of c51982c (point 3): a later text that is a part of an earlier one is still reported.
   procedure Test_Later_Text_Equal_To_A_Part_Is_Appended (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Sets_Ab_Then_B'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (To_String_Type (Exec.Error_Message_Of (Result)) = To_String_Type ("handler error; a; b; b"),
         "the text b is reported after 'a; b'; got: " & As_UTF_8 (To_String_Type (Exec.Error_Message_Of (Result))));
   end Test_Later_Text_Equal_To_A_Part_Is_Appended;

   --  Restored by the orchestrator decision of 2026-11-08, under the human's step-5 decision (E-pull plan step 5):
   --  user-side precondition = callback exception; only Driver_Fault propagates. The precondition Has_Command of the
   --  nested Execute_Command fails inside this middleware frame, and it is violated by the user's own call. The chain
   --  catches it as a raise: the run is a callback error with exit 3 and the assertion name in its message.
   procedure Test_Precondition_Failure_In_Middleware_Is_Callback_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Nested_Run_Without_Command'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Callback_Error, "a precondition failure in a middleware frame is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Exec.Callback_Raised_Of (Result), "the failure is reported as a raise");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "ASSERTION"),
         "the message names the assertion exception; got: "
         & As_UTF_8 (To_String_Type (Exec.Callback_Message_Of (Result))));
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
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The nested Execute_Command has its own chain and outcome; the outer run continues and succeeds.
      Assert (Nested_Status = Exec.Exec_Callback_Error, "the nested run is a callback error");
      Assert (Nested_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the nested run exits 3");
      Assert (Nested_Raised, "the nested raise is reported to the nested run only");
      Assert (Result.Status = Exec.Exec_Success, "the outer run is not changed by the nested raise");
      Assert (Exec.Exit_Code_Of (Result) = 0, "the outer exit code is 0");
      Assert (not Exec.Callback_Raised_Of (Result), "the outer run reports no raise");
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
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Test_Context;
      Result             : Exec.Execution_Result;
   begin
      Clear_Log;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Predicates.Require_Predicate (Gate_Closed'Access, Predicate_Name => "gate"));
      Context := Create_Context_For (Command_Definition);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Pre_Stage_Logger'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Middleware (Engine, 1, Handler_Stage_Logger'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The predicates sit between the two stages: the pre-stage middleware ran first.
      Assert (Result.Status = Exec.Exec_Prerequisite_Error, "a failing predicate is a prerequisite error");
      Assert (Exec.Exit_Code_Of (Result) = 1, "a failed prerequisite exits with the error code 1");
      Assert
        (Get_Log = "mw_pre,mw_pre_after",
         "only the pre-stage middleware ran; no handler-stage middleware, handler or post hook");
   end Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware;

   --  Changed by human decision 2026-11-07: a raising predicate is a raise. The handler-stage middleware and the
   --  handler do not run; the post-handler hooks run and observe the callback error (first failure wins).
   procedure Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler (T : in out Outcome_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Test_Context;
      Result             : Exec.Execution_Result;
   begin
      Clear_Log;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Predicates.Require_Predicate (Gate_Raises'Access, Predicate_Name => "guard"));
      Context := Create_Context_For (Command_Definition);
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Handler_Stage_Logger'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "a raising predicate is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Exec.Callback_Raised_Of (Result), "the raise is reported");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "guard exploded"),
         "the predicate message is reported");
      Assert (Seen_Has_Error, "the post hook observes the callback error");
      Assert (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal), "the post hook observes exit code 3");
      Assert
        (Get_Log = "post_observe",
         "no handler-stage middleware or handler runs after a raising predicate; the post hook does");
   end Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler;

   ---------------------------------------------------------------------------
   --  Driver pins (E-pull, steps 3 and 4): state the chain owns, which the proof does not cover
   ---------------------------------------------------------------------------

   Inner_Boom       : exception;
   Outer_Boom       : exception;
   Translation_Fail : exception;

   --  The translation seam fails for every request. A raise message is built through it, so the message
   --  construction of the first raise fails (Aclida.CLI.I18n.Activate, the host callback).
   Translation_Calls : Natural := 0;

   function Failing_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Translation_Calls := Translation_Calls + 1;
      if Translation_Calls > 0 then
         raise Translation_Fail with "translator";
      end if;
      return "";
   end Failing_Translation;

   procedure Raise_Boom_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_raise");
      raise Inner_Boom with "boom";
   end Raise_Boom_Middleware;

   --  Outer frame: exit 2, the rest of the chain, then exit 9 and a raise after its own Next.
   procedure Checkpoint_Outer (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("outer_before");
      Ctx.Set_Exit_Code (Context, 2);
      Exec.Proceed (Next, Context);
      Append_Log ("outer_after_next");
      Ctx.Set_Exit_Code (Context, 9);
      raise Outer_Boom with "outer failure";
   end Checkpoint_Outer;

   --  Inner frame: exit 4 before its Next, an error after its Next, then a raise.
   procedure Checkpoint_Inner (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("inner_before");
      Ctx.Set_Exit_Code (Context, 4);
      Exec.Proceed (Next, Context);
      Append_Log ("inner_after_next");
      Ctx.Set_Error (Context, To_String_Type ("inner after"));
      raise Inner_Boom with "inner failure";
   end Checkpoint_Inner;

   procedure Exit_Six_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Exit_Code (Context, 6);
   end Exit_Six_Handler;

   --  A warning reported before the Next (kept), then the Next.
   procedure Report_Keep_Then_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Ctx.Report (Context, Aclida.CLI.Diagnostics.Warning ("KEEP", "kept"));
      Exec.Proceed (Next, Context);
   end Report_Keep_Then_Next;

   --  A warning reported by the inner frame, then a raise (discarded: the frame's own effects are undone).
   procedure Report_Drop_Then_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Next);
   begin
      Ctx.Report (Context, Aclida.CLI.Diagnostics.Warning ("DROP", "dropped"));
      raise Inner_Boom with "drop failure";
   end Report_Drop_Then_Raise;

   package Mw_Callbacks renames Aclida.CLI.Middleware_Chain.Callbacks;
   package MC renames Aclida.CLI.Middleware_Chain;
   package Mach renames Aclida.CLI.Execution_Machine;
   package Obs renames Aclida.CLI.Context.Observation;

   --  An enclosing frame: it runs the rest of the chain, then logs its own exit.
   procedure Enclosing_Calls_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("outer_before");
      Exec.Proceed (Next, Context);
      Append_Log ("outer_after");
   end Enclosing_Calls_Next;

   --  A user assertion (pragma Assert) in a middleware: the user's own exception, so a callback error.
   procedure Assert_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Next);
   begin
      Append_Log ("mw_assert");
      pragma Assert (Ctx.Get_Exit_Code (Context) /= 0, "user assertion in a middleware");
   end Assert_Middleware;

   --  A user assertion (pragma Assert) in the handler: the user's own exception, so a callback error.
   procedure Assert_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      pragma Assert (Ctx.Get_Exit_Code (Context) /= 0, "user assertion in a handler");
   end Assert_Handler;

   --  A driver fault injected inside a frame: the translation seam is the host callback the driver calls while it
   --  builds a raise message, so a failure of the driver's own bookkeeping can be raised there.
   Injected_Calls : Natural := 0;

   function Injected_Driver_Fault (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Injected_Calls := Injected_Calls + 1;
      if Injected_Calls > 0 then
         raise Mw_Callbacks.Driver_Fault with "injected driver fault";
      end if;
      return "";
   end Injected_Driver_Fault;

   --  A raise whose message construction fails, through an enclosing frame: the translation failure propagates
   --  unchanged through the frame that called Proceed (the Recording rule, ADR-0042 layer 4), the enclosing frame
   --  does not continue, and the handler does not run.
   procedure Test_Raise_Message_Failure_Propagates_Unchanged (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Failed  : Boolean := False;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Enclosing_Calls_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Boom_Middleware'Access, Priority => 200);
      Aclida.CLI.I18n.Activate (Failing_Translation'Access, "en");
      begin
         Exec.Execute_Command (Engine, Context, Result);
      exception
         when Error : Translation_Fail =>
            Failed := Ada.Exceptions.Exception_Message (Error) = "translator";
      end;
      Aclida.CLI.I18n.Deactivate;

      Assert (Failed, "the failure of the message construction propagates unchanged, with its message");
      Assert (Get_Log = "outer_before,mw_raise", "the enclosing frame does not continue, and the handler does not run");
   exception
      when others =>
         Aclida.CLI.I18n.Deactivate;
         raise;
   end Test_Raise_Message_Failure_Propagates_Unchanged;

   --  A user assertion in a middleware is a callback exception (ADR-0042 section 3): a callback error, exit 3.
   procedure Test_User_Assertion_In_Middleware_Is_Callback_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Assert_Middleware'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "a user assertion in a middleware is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Exec.Callback_Raised_Of (Result), "the failure is reported as a raise");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "ASSERTION"),
         "the message names the assertion exception; got: "
         & As_UTF_8 (To_String_Type (Exec.Callback_Message_Of (Result))));
      Assert (Get_Log = "mw_assert", "the handler does not run");
   end Test_User_Assertion_In_Middleware_Is_Callback_Error;

   --  A user assertion in the handler is a callback exception too: a callback error, exit 3.
   procedure Test_User_Assertion_In_Handler_Is_Callback_Error (T : in out Outcome_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Assert_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "a user assertion in the handler is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "exit code 3");
      Assert (Exec.Callback_Raised_Of (Result), "the failure is reported as a raise");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "ASSERTION"),
         "the message names the assertion exception; got: "
         & As_UTF_8 (To_String_Type (Exec.Callback_Message_Of (Result))));
      Assert (Get_Log = "handler", "the handler ran once");
   end Test_User_Assertion_In_Handler_Is_Callback_Error;

   --  "échec ✓" in UTF-8: é is C3 A9, ✓ is E2 9C 93. Written as octets: the test pins the bytes, not the editor.
   Utf8_Failure_Text : constant String :=
     Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & "chec "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   --  A middleware that raises a message holding non-ASCII UTF-8 text.
   procedure Raise_Utf8_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_utf8");
      raise Inner_Boom with Utf8_Failure_Text;
   end Raise_Utf8_Middleware;

   --  A raised message travels through the Middleware_Chain UTF-8 reader into the run's callback message: the octets
   --  of the non-ASCII text come back exactly, not re-encoded.
   procedure Test_Raised_Message_Round_Trips_UTF_8 (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Utf8_Middleware'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "a raise is a callback error");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), Utf8_Failure_Text),
         "the UTF-8 octets of the raised text are reported unchanged; got: "
         & As_UTF_8 (To_String_Type (Exec.Callback_Message_Of (Result))));
      Assert (Get_Log = "mw_utf8", "the handler does not run");
   end Test_Raised_Message_Round_Trips_UTF_8;

   --  A driver fault raised inside a frame propagates unchanged through the enclosing middleware: no frame turns it
   --  into a callback error, and the enclosing frame does not continue.
   procedure Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame (T : in out Outcome_Test) is
      --@covers llr_1_cmd.26
      pragma Unreferenced (T);
      Engine     : Exec.Execution_Engine := Exec.Create_Engine;
      Context    : Ctx.Execution_Context := Create_Test_Context;
      Result     : Exec.Execution_Result;
      Propagated : Boolean := False;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Enclosing_Calls_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Boom_Middleware'Access, Priority => 200);
      Aclida.CLI.I18n.Activate (Injected_Driver_Fault'Access, "en");
      begin
         Exec.Execute_Command (Engine, Context, Result);
      exception
         when Error : Mw_Callbacks.Driver_Fault =>
            Propagated := Ada.Exceptions.Exception_Message (Error) = "injected driver fault";
      end;
      Aclida.CLI.I18n.Deactivate;

      Assert (Propagated, "the driver fault propagates unchanged out of the run");
      Assert (Get_Log = "outer_before,mw_raise", "the enclosing frame does not continue, and the handler does not run");
   exception
      when others =>
         Aclida.CLI.I18n.Deactivate;
         raise;
   end Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame;

   --  The translator fails only while the handler below has armed it, so the run's own translations are unaffected.
   Handler_Translation_Armed : Boolean := False;

   function Armed_Driver_Fault (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Handler_Translation_Armed then
         raise Mw_Callbacks.Driver_Fault with "injected driver fault";
      end if;
      return Aclida.CLI.I18n.Compose_Identity (Request);
   end Armed_Driver_Fault;

   --  A handler that asks the translator for a message while the translator is armed.
   procedure Translating_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler");
      Handler_Translation_Armed := True;
      declare
         Ignored : constant String_Type :=
           String_Types.To_String_Type
             (Aclida.CLI.I18n.Call_Sites.Tr_Template
                (Msgid   => "handler probe",
                 Ctxt    => "error",
                 Params  => [Aclida.CLI.I18n.Call_Sites.To_Param ("probe")],
                 Default => "probe"));
         pragma Unreferenced (Ignored);
      begin
         null;
      end;
   end Translating_Handler;

   --  A driver fault raised inside the handler propagates unchanged out of the run: the handler frame does not turn it
   --  into a callback error (ADR-0042 § 3.3).
   procedure Test_Driver_Fault_In_Handler_Propagates_Unchanged (T : in out Outcome_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine     : Exec.Execution_Engine := Exec.Create_Engine;
      Context    : Ctx.Execution_Context := Create_Test_Context;
      Result     : Exec.Execution_Result;
      Propagated : Boolean := False;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Translating_Handler'Access);
      Handler_Translation_Armed := False;
      Aclida.CLI.I18n.Activate (Armed_Driver_Fault'Access, "en");
      begin
         Exec.Execute_Command (Engine, Context, Result);
      exception
         when Error : Mw_Callbacks.Driver_Fault =>
            Propagated := Ada.Exceptions.Exception_Message (Error) = "injected driver fault";
      end;
      Aclida.CLI.I18n.Deactivate;
      Handler_Translation_Armed := False;

      Assert (Propagated, "the driver fault propagates unchanged out of the run");
      Assert (Get_Log = "handler", "the handler ran once, and nothing after it; log: " & Get_Log);
   exception
      when others =>
         Aclida.CLI.I18n.Deactivate;
         Handler_Translation_Armed := False;
         raise;
   end Test_Driver_Fault_In_Handler_Propagates_Unchanged;

   --  Driver checks (ADR-0042 § 3.3, § 3.4, KI-048 P7b-2). Each one-call wrapper, given a precondition that no driver
   --  code path can produce, raises Driver_Fault. The machine and the chain are plain records, so a test puts them in
   --  the state that breaks the precondition and calls the wrapper directly.

   procedure Test_Driver_Next_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Act    : Mach.Action;
      Raised : Boolean := False;
   begin
      Run.Wait := Mach.Await_Hooks;
      begin
         Mw_Callbacks.Drive_Next (Run, Act);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "Next while a hook point is awaited is a driver fault");
   end Test_Driver_Next_Wrong_Wait_Is_Driver_Fault;

   procedure Test_Driver_Chain_Next_Not_Running_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.25
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Act    : Mach.Chain_Action;
      Status : Mach.Observed;
      Raised : Boolean := False;
   begin
      Run.Wait := Mach.Ready;
      begin
         Mw_Callbacks.Drive_Chain_Next (Run, Mach.Token_Of (Run, 0), Status, Act);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a chain call while no chain runs is a driver fault");
   end Test_Driver_Chain_Next_Not_Running_Is_Driver_Fault;

   procedure Test_Driver_Chain_Next_Dead_Token_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.26
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Act    : Mach.Chain_Action;
      Status : Mach.Observed;
      Raised : Boolean := False;
   begin
      --  Frame 0 is the running frame, so the token of frame 1 is not live.
      Run.Wait := Mach.Chain_Running;
      begin
         Mw_Callbacks.Drive_Chain_Next (Run, (Frame => 1, Gen => 0), Status, Act);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a continuation whose frame is not running is a driver fault");
   end Test_Driver_Chain_Next_Dead_Token_Is_Driver_Fault;

   procedure Test_Driver_Frame_Returned_Frame_Zero_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.28
      pragma Unreferenced (T);
      Run     : Mach.Machine;
      Status  : Mach.Observed;
      Restore : Mach.Restore_Choice;
      Raised  : Boolean := False;
   begin
      --  Only a middleware or handler frame (Frame >= 1) can return; the stage entry (frame 0) cannot.
      Run.Wait := Mach.Chain_Running;
      begin
         Mw_Callbacks.Drive_Frame_Returned (Run, Mach.Token_Of (Run, 0), Mach.Returned, Status, False, Restore);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a return of the stage entry (frame 0) is a driver fault");
   end Test_Driver_Frame_Returned_Frame_Zero_Is_Driver_Fault;

   procedure Test_Driver_Stage_Done_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Status : Mach.Observed;
      Raised : Boolean := False;
   begin
      Run.Wait := Mach.Ready;
      begin
         Mw_Callbacks.Drive_Stage_Done (Run, Status, 0);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a stage that is not running cannot be done");
   end Test_Driver_Stage_Done_Wrong_Wait_Is_Driver_Fault;

   procedure Test_Driver_Report_Predicate_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.31
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Status : Mach.Observed;
      Raised : Boolean := False;
   begin
      Run.Wait := Mach.Ready;
      begin
         Mw_Callbacks.Drive_Report_Predicate (Run, Mach.Predicate_Holds, Status, False);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a predicate report while no predicate is awaited is a driver fault");
   end Test_Driver_Report_Predicate_Wrong_Wait_Is_Driver_Fault;

   procedure Test_Driver_Report_Hooks_Wrong_Wait_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Run    : Mach.Machine;
      Status : Mach.Observed;
      Raised : Boolean := False;
   begin
      Run.Wait := Mach.Ready;
      begin
         Mw_Callbacks.Drive_Report_Hooks (Run, Mach.Hook_Continue, Status, False);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a hook report while no hook point is awaited is a driver fault");
   end Test_Driver_Report_Hooks_Wrong_Wait_Is_Driver_Fault;

   procedure Test_Driver_Add_Null_Middleware_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.27
      pragma Unreferenced (T);
      Item   : MC.Chain;
      Raised : Boolean := False;
   begin
      begin
         Mw_Callbacks.Drive_Add (Item, MC.No_Handle);
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a null middleware is not a middleware: a driver fault");
   end Test_Driver_Add_Null_Middleware_Is_Driver_Fault;

   procedure Test_Driver_Add_Full_Chain_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.27
      pragma Unreferenced (T);
      Item   : MC.Chain;
      Raised : Boolean := False;
   begin
      Item.Count := MC.Max_Chain;
      begin
         Mw_Callbacks.Drive_Add (Item, Mw_Callbacks.To_Handle (Enclosing_Calls_Next'Access));
      exception
         when Mw_Callbacks.Driver_Fault =>
            Raised := True;
      end;
      Assert (Raised, "a middleware beyond the chain capacity is a driver fault");
   end Test_Driver_Add_Full_Chain_Is_Driver_Fault;

   --  The mirror check: the context must agree with the machine. A divergent status is a driver fault
   --  (ADR-0042 § 3.4); an agreeing status passes the check.
   procedure Test_Driver_Settle_Divergent_Status_Is_Driver_Fault (T : in out Outcome_Test) is
      --@covers llr_1_cmd.34
      pragma Unreferenced (T);
      Next    : MC.Chain;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Raised  : Boolean := False;
   begin
      Next.Run.Current.Status := Obs.Observe (Context);
      Mw_Callbacks.Settle (Next, Context);

      Next.Run.Current.Status.Exit_Code := 7;
      begin
         Mw_Callbacks.Settle (Next, Context);
      exception
         when Error : Mw_Callbacks.Driver_Fault =>
            Raised := Ada.Exceptions.Exception_Message (Error) = "driver context disagrees with the machine";
      end;
      Assert (Raised, "a context that disagrees with the machine is a driver fault, with its message");
   end Test_Driver_Settle_Divergent_Status_Is_Driver_Fault;

   Assertion_Translation_Calls : Natural := 0;

   --  A user translation callback that fails with an assertion, while a raise message is built: a user exception, which
   --  keeps its identity through the frames (the Recording rule).
   function Asserting_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Assertion_Translation_Calls := Assertion_Translation_Calls + 1;
      if Assertion_Translation_Calls > 0 then
         raise Ada.Assertions.Assertion_Error with "translator assertion";
      end if;
      return "";
   end Asserting_Translation;

   --  An assertion raised by a user translation callback during raise-message construction, through an enclosing frame:
   --  the original Assertion_Error (its name and message) propagates unchanged; no driver fault is substituted.
   procedure Test_Assertion_In_Message_Construction_Propagates_Unchanged (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine     : Exec.Execution_Engine := Exec.Create_Engine;
      Context    : Ctx.Execution_Context := Create_Test_Context;
      Result     : Exec.Execution_Result;
      Propagated : Boolean := False;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Enclosing_Calls_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Boom_Middleware'Access, Priority => 200);
      Aclida.CLI.I18n.Activate (Asserting_Translation'Access, "en");
      begin
         Exec.Execute_Command (Engine, Context, Result);
      exception
         when Error : Ada.Assertions.Assertion_Error =>
            Propagated :=
              Ada.Exceptions.Exception_Message (Error) = "translator assertion"
              and then Fixed.Index (Ada.Exceptions.Exception_Name (Error), "ASSERTION") > 0;
      end;
      Aclida.CLI.I18n.Deactivate;

      Assert (Propagated, "the user's assertion propagates unchanged, with its name and message");
      Assert (Get_Log = "outer_before,mw_raise", "the enclosing frame does not continue, and the handler does not run");
   exception
      when others =>
         Aclida.CLI.I18n.Deactivate;
         raise;
   end Test_Assertion_In_Message_Construction_Propagates_Unchanged;

   --  Two Next calls with a raise between them: the inner frame's raise restores the checkpoint of its own
   --  Next (after the handler), the outer frame's Next then completes with that state, and the outer raise
   --  restores its own checkpoint. The first raise decides the run, so the outcome is the state of exit 6.
   procedure Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22 llr_1_cmd.27
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Six_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Checkpoint_Outer'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Checkpoint_Inner'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Success, "the first raise is decided on the state after the handler (exit 6)");
      Assert (Exec.Exit_Code_Of (Result) = 6, "exit 6: neither the inner entry (4) nor the outer write (9)");
      Assert (Exec.Callback_Raised_Of (Result), "the raise is reported");
      Assert
        (Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "inner failure"),
         "the first raise message is kept");
      Assert
        (not Text_Contains (To_String_Type (Exec.Callback_Message_Of (Result)), "outer failure"),
         "the second raise message is not reported");
      Assert (Ctx.Get_Exit_Code (Context) = 6, "the context keeps exit 6");
      --  The raise is recorded as the run's error (a success that carries a raise, Record_Raised_Outcome); the
      --  error the inner frame wrote after its Next is discarded with its effects.
      Assert (Ctx.Has_Error (Context), "the raise is recorded as the run's error");
      Assert
        (Text_Contains (To_String_Type (Ctx.Get_Error_Message (Context)), "inner failure"),
         "the recorded error is the raise's message");
      Assert
        (not Text_Contains (To_String_Type (Ctx.Get_Error_Message (Context)), "inner after"),
         "the error the inner frame wrote after its Next is discarded");
      Assert
        (Get_Log = "outer_before,inner_before,handler,inner_after_next,outer_after_next",
         "the handler runs once, between the two Next calls");
   end Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between;

   --  A diagnostic reported before a Next is kept after a raise below it; the raising frame's own diagnostic is
   --  discarded with its effects (the snapshot of its entry).
   procedure Test_Diagnostic_Before_Next_Survives_Raise_Below (T : in out Outcome_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Kept    : Aclida.CLI.Diagnostics.Diagnostic_List;
   begin
      Clear_Log;
      Aclida.CLI.Diagnostics.Clear_Reported;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Report_Keep_Then_Next'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Report_Drop_Then_Raise'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
      Kept := Aclida.CLI.Diagnostics.Reported;

      Assert (Result.Status = Exec.Exec_Callback_Error, "the inner raise is the run's outcome");
      Assert (Aclida.CLI.Diagnostics.Length (Kept) = 1, "one diagnostic is kept");
      Assert
        (Aclida.CLI.Diagnostics.Code (Aclida.CLI.Diagnostics.Element (Kept, 1)) = "KEEP",
         "the diagnostic reported before the Next is the one kept");
      Assert (Get_Log = "", "the handler does not run");
      Aclida.CLI.Diagnostics.Clear_Reported;
   end Test_Diagnostic_Before_Next_Survives_Raise_Below;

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
        (Caller.Create
           ("Test_Outer_Exit_After_Inner_Raise_Does_Not_Replace_Raise",
            Test_Outer_Exit_After_Inner_Raise_Does_Not_Replace_Raise'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Outer_Error_After_Inner_Raise_Does_Not_Replace_Raise",
            Test_Outer_Error_After_Inner_Raise_Does_Not_Replace_Raise'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message",
            Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message'Access));
      S.Add_Test
        (Caller.Create ("Test_Second_Raise_Keeps_First_Message", Test_Second_Raise_Keeps_First_Message'Access));
      S.Add_Test (Caller.Create ("Test_Next_After_Inner_Raise_Is_No_Op", Test_Next_After_Inner_Raise_Is_No_Op'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit",
            Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Error_Then_Post_Hook_Rejects_Keeps_Handler_Status",
            Test_Handler_Error_Then_Post_Hook_Rejects_Keeps_Handler_Status'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Error_Then_Rejection_Keeps_First_Error",
            Test_Post_Hook_Error_Then_Rejection_Keeps_First_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Hook_Error_Then_Rejection_Keeps_First_Error",
            Test_Pre_Hook_Error_Then_Rejection_Keeps_First_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Error_Then_Handler_Error_Keeps_First_Error",
            Test_Middleware_Error_Then_Handler_Error_Keeps_First_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Outer_Error_Then_Handler_Exit_Is_Frozen", Test_Outer_Error_Then_Handler_Exit_Is_Frozen'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Error_Then_Outer_Error_Keeps_First_Error",
            Test_Handler_Error_Then_Outer_Error_Keeps_First_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen",
            Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit",
            Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen",
            Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Later_Plain_Error_Text_Is_Reported_After_First",
            Test_Later_Plain_Error_Text_Is_Reported_After_First'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Later_Rejection_Text_Joins_Later_Plain_Errors",
            Test_Later_Rejection_Text_Joins_Later_Plain_Errors'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated",
            Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Raise_Keeps_Exit_And_Is_Observed", Test_Predicate_Raise_Keeps_Exit_And_Is_Observed'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Post_Hook_Clear_Error_Keeps_First_Failure", Test_Post_Hook_Clear_Error_Keeps_First_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure",
            Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once",
            Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Rejection_With_Own_Text_After_Failure_Appends_Once",
            Test_Rejection_With_Own_Text_After_Failure_Appends_Once'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Later_Text_Equal_To_A_Part_Is_Appended", Test_Later_Text_Equal_To_A_Part_Is_Appended'Access));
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
           ("Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler",
            Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure",
            Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure",
            Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure'Access));
      S.Add_Test
        (Caller.Create ("Test_Set_Phase_Keeps_Recorded_Failure", Test_Set_Phase_Keeps_Recorded_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Repeated_Failure_Text_Is_Reported_Once", Test_Repeated_Failure_Text_Is_Reported_Once'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raise_Message_Failure_Propagates_Unchanged", Test_Raise_Message_Failure_Propagates_Unchanged'Access));
      S.Add_Test
        (Caller.Create
           ("Test_User_Assertion_In_Middleware_Is_Callback_Error",
            Test_User_Assertion_In_Middleware_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_User_Assertion_In_Handler_Is_Callback_Error",
            Test_User_Assertion_In_Handler_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create ("Test_Raised_Message_Round_Trips_UTF_8", Test_Raised_Message_Round_Trips_UTF_8'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame",
            Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Assertion_In_Message_Construction_Propagates_Unchanged",
            Test_Assertion_In_Message_Construction_Propagates_Unchanged'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between",
            Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Diagnostic_Before_Next_Survives_Raise_Below",
            Test_Diagnostic_Before_Next_Survives_Raise_Below'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Fault_In_Handler_Propagates_Unchanged",
            Test_Driver_Fault_In_Handler_Propagates_Unchanged'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Next_Wrong_Wait_Is_Driver_Fault", Test_Driver_Next_Wrong_Wait_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Chain_Next_Not_Running_Is_Driver_Fault",
            Test_Driver_Chain_Next_Not_Running_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Chain_Next_Dead_Token_Is_Driver_Fault",
            Test_Driver_Chain_Next_Dead_Token_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Frame_Returned_Frame_Zero_Is_Driver_Fault",
            Test_Driver_Frame_Returned_Frame_Zero_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Stage_Done_Wrong_Wait_Is_Driver_Fault",
            Test_Driver_Stage_Done_Wrong_Wait_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Report_Predicate_Wrong_Wait_Is_Driver_Fault",
            Test_Driver_Report_Predicate_Wrong_Wait_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Report_Hooks_Wrong_Wait_Is_Driver_Fault",
            Test_Driver_Report_Hooks_Wrong_Wait_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Add_Null_Middleware_Is_Driver_Fault", Test_Driver_Add_Null_Middleware_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Add_Full_Chain_Is_Driver_Fault", Test_Driver_Add_Full_Chain_Is_Driver_Fault'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Driver_Settle_Divergent_Status_Is_Driver_Fault",
            Test_Driver_Settle_Divergent_Status_Is_Driver_Fault'Access));

      return S;
   end Suite;

end Aclida_Middleware_Outcome_Tests;
