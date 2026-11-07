-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.Defaults;

package body Aclida.CLI.Execution
  with SPARK_Mode
is

   package Pre renames Aclida.CLI.Prerequisites;

   package Handler_Handle renames Aclida.CLI.Handler_Handle;

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  I18N-LOCALIZATION (§4.6.N): the no-handler diagnostic routes through
   --  the translation seam (ADR-0027).  SPARK_Mode Off island per
   --  ADR-0003.  NOTE (single-layer consultation): Root_Command's Run path
   --  handles the Exec_No_Handler status with its own whole-line routed
   --  template and never renders this Error_Msg, so translating at the
   --  construction site cannot double-translate; standalone engine users
   --  get the seam here (identity when no callback is active).
   function No_Handler_Message return String_Type with SPARK_Mode => Off is
   begin
      return I18n_Calls.Tr (To_String_Type ("no handler is registered for the command"), "error");
   end No_Handler_Message;

   --  Failure-only / code-bearing accessors (Track 2 A7 N1 / opus:F19; A21 /
   --  W2-RI2).  The preconditions forbid reading a field the active variant
   --  does not carry.
   function Exit_Code_Of (Result : Execution_Result) return Integer is
   begin
      case Result.Status is
         when Exec_Success                                                       =>
            return Result.Success_Exit_Code;

         when Exec_Prerequisite_Error
            | Exec_Callback_Error
            | Exec_Pre_Hook_Error
            | Exec_Handler_Error
            | Exec_Middleware_Error
            | Exec_Post_Hook_Error                                               =>
            return Result.Error_Exit_Code;

         when Exec_No_Handler | Exec_Pre_Hook_Rejected | Exec_Post_Hook_Rejected =>
            raise Program_Error with "Exit_Code_Of: status carries no exit code";
      end case;
   end Exit_Code_Of;

   function Error_Message_Of (Result : Execution_Result) return String_Type
   is (Result.Error_Msg);

   function Create_Engine return Execution_Engine is
   begin
      return
        (Handlers   => Handler_Vectors.Empty_Vector (Max_Handlers),
         Middleware => Middleware_Vectors.Empty_Vector (Max_Middleware),
         Hooks      => Hks.Hook_Vectors.Empty_Vector (Hks.Max_Total_Hooks));
   end Create_Engine;

   procedure Attach_Handler (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Handler : Handler_Procedure)
   is
      Entry_Val : constant Handler_Entry :=
        (Handler => Handler_Handle.Callbacks.To_Handle (Handler), Command_Id => Command_Id);
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Existing : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Existing.Command_Id = Command_Id then
               Handler_Vectors.Replace_Element (Engine.Handlers, I, Entry_Val);
               return;
            end if;
         end;
      end loop;

      Handler_Vectors.Append (Engine.Handlers, Entry_Val);
   end Attach_Handler;

   function Has_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Boolean is
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Entry_Val : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Entry_Val.Command_Id = Command_Id then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Has_Handler;

   function Get_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Handler_Handle.Handle is
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Entry_Val : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Entry_Val.Command_Id = Command_Id then
               return Entry_Val.Handler;
            end if;
         end;
      end loop;

      return Handler_Handle.No_Handle;
   end Get_Handler;

   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Pre_Run_Hook; Priority : Natural := 100) is
   begin
      Hks.Register_Legacy_Pre_Hook_In_Vector
        (Hooks => Engine.Hooks, Hook => Hook, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority);
   end Register_Pre_Hook;

   procedure Register_Global_Pre_Hook (Engine : in out Execution_Engine; Hook : Pre_Run_Hook; Priority : Natural := 100)
   is
   begin
      Hks.Register_Legacy_Pre_Hook_In_Vector
        (Hooks => Engine.Hooks, Hook => Hook, Command_Id => Cmd.No_Command, Priority => Priority);
   end Register_Global_Pre_Hook;

   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Post_Run_Hook; Priority : Natural := 100) is
   begin
      Hks.Register_Legacy_Post_Hook_In_Vector
        (Hooks => Engine.Hooks, Hook => Hook, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority);
   end Register_Post_Hook;

   procedure Register_Global_Post_Hook
     (Engine : in out Execution_Engine; Hook : Post_Run_Hook; Priority : Natural := 100) is
   begin
      Hks.Register_Legacy_Post_Hook_In_Vector
        (Hooks => Engine.Hooks, Hook => Hook, Command_Id => Cmd.No_Command, Priority => Priority);
   end Register_Global_Post_Hook;

   procedure Register_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Command_Id, Priority);
   end Register_Hook;

   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Global_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Priority);
   end Register_Global_Hook;

   procedure Execute_Hooks_At_Point
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Outcome    : out Hks.Hook_Outcome;
      Error_Msg  : out String_Type;
      Scope      : Hks.Hook_Scope := Hks.All_Scopes) is
   begin
      Hks.Execute_Hooks_At_Point (Engine.Hooks, Hook_Point, Command_Id, Context, Outcome, Error_Msg, Scope);
   end Execute_Hooks_At_Point;

   procedure Insert_Middleware_Entry (Engine : in out Execution_Engine; Entry_Val : Middleware_Entry);

   procedure Register_Middleware
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Mw         : Middleware_Procedure;
      Priority   : Natural := 100;
      Stage      : Middleware_Stage := Stage_Handler)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw_Callbacks.To_Handle (Mw),
         Command_Id => Cmd.Command_Id_Extended (Command_Id),
         Priority   => Priority,
         Stage      => Stage);
   begin
      Insert_Middleware_Entry (Engine, Entry_Val);
   end Register_Middleware;

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw_Callbacks.To_Handle (Mw), Command_Id => Cmd.No_Command, Priority => Priority, Stage => Stage);
   begin
      Insert_Middleware_Entry (Engine, Entry_Val);
   end Register_Global_Middleware;

   --  Insert a middleware entry keeping the registry sorted by ascending
   --  priority; equal priorities stay in registration order.  Iterating the
   --  sorted registry replaces the old per-integer priority scan.
   procedure Insert_Middleware_Entry (Engine : in out Execution_Engine; Entry_Val : Middleware_Entry) is
      Insert_Pos : Positive := Natural (Middleware_Vectors.Length (Engine.Middleware)) + 1;
   begin
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         if Entry_Val.Priority < Middleware_Vectors.Element (Engine.Middleware, I).Priority then
            Insert_Pos := I;
            exit;
         end if;
      end loop;

      if Insert_Pos > Natural (Middleware_Vectors.Length (Engine.Middleware)) then
         Middleware_Vectors.Append (Engine.Middleware, Entry_Val);
      else
         Middleware_Vectors.Insert (Engine.Middleware, Insert_Pos, Entry_Val);
      end if;
   end Insert_Middleware_Entry;

   function Get_Applicable_Middleware_Count
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Stage : Middleware_Stage) return Natural
   is
      Count : Natural := 0;
   begin
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Stage = Stage
              and then (Entry_Val.Command_Id = Cmd.No_Command
                        or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
            then
               Count := Count + 1;
            end if;
         end;
      end loop;
      return Count;
   end Get_Applicable_Middleware_Count;

   --  The command result of a raising middleware, handler, hook or predicate
   --  (ADR-0042, first failure wins): a run that already failed keeps its code, a run that succeeded
   --  with a non-zero exit code keeps it too, and a clean run is the internal
   --  error. The message is reported on standard error by the root command.
   function Raised_Callback_Result (Context : Ctx.Execution_Context; Message : String_Type) return Execution_Result is
   begin
      if Ctx.Has_Error (Context) then
         return
           (Status           => Exec_Middleware_Error,
            Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
            Error_Msg        => Ctx.Get_Error_Message (Context),
            Callback_Raised  => True,
            Callback_Message => Message);

      elsif Ctx.Get_Exit_Code (Context) /= 0 then
         return
           (Status            => Exec_Success,
            Success_Exit_Code => Ctx.Get_Exit_Code (Context),
            Callback_Raised   => True,
            Callback_Message  => Message);

      else
         return
           (Status           => Exec_Callback_Error,
            Error_Exit_Code  => Integer (Aclida.Defaults.Exit_Internal),
            Error_Msg        => Message,
            Callback_Raised  => True,
            Callback_Message => Message);
      end if;
   end Raised_Callback_Result;

   --  The outcome of a raised middleware, handler, hook or predicate becomes
   --  the run's state before the later hooks and the finalizers run (human
   --  decisions 2026-11-05 and 2026-11-06, ADR-0042 layers 4 and 5): they
   --  observe the error, its message and exit code 3. A status that keeps an
   --  earlier failure or a non-zero exit code records nothing: the run's state
   --  already carries it (first failure wins).
   --  Human decision (review of d175042): a raise whose status keeps a non-zero
   --  exit code is still recorded as an error, so the post-handler hooks and the
   --  finalizers observe that a callback raised; the exit code is not changed.
   procedure Record_Raised_Outcome (Context : in out Ctx.Execution_Context; Outcome : Execution_Result) is
   begin
      if Outcome.Status = Exec_Callback_Error then
         Ctx.Record_Failure (Context, Outcome.Error_Msg, Outcome.Error_Exit_Code);
      elsif Outcome.Status = Exec_Success and then Outcome.Callback_Raised then
         Ctx.Set_Error (Context, Outcome.Callback_Message);
      end if;
   end Record_Raised_Outcome;

   --  The outcome of a raise, decided on the state the raising frame restored
   --  (human decision 2026-11-07, first failure wins): a later frame's error or
   --  exit code does not change it.
   function Raised_Outcome
     (Context : Ctx.Execution_Context; Raised_State : Ctx.Execution_State; Message : String_Type)
      return Execution_Result
   is
      At_Raise : Ctx.Execution_Context := Context;
   begin
      At_Raise.State := Raised_State;
      return Raised_Callback_Result (At_Raise, Message);
   end Raised_Outcome;

   --  The state of the run becomes the state at the raise, and the outcome is
   --  recorded in it, so the post-handler hooks and the finalizers observe the
   --  run as it failed (first failure wins, llr_1_cmd.22).
   procedure Adopt_Raised_State
     (Context : in out Ctx.Execution_Context; Raised_State : Ctx.Execution_State; Outcome : Execution_Result) is
   begin
      Context.State := Raised_State;
      Record_Raised_Outcome (Context, Outcome);
   end Adopt_Raised_State;

   --  The message of a later rejection or raise that follows a failure already
   --  recorded: the first failure's message, then the later text after "; "
   --  (first failure wins). A later text that is empty or repeats the first is
   --  not added again.
   function Join_Failure_Message (First : String_Type; Later : String_Type) return String_Type is
   begin
      if Length (First) = 0 then
         return Later;
      elsif Length (Later) = 0 or else Later = First then
         return First;
      else
         return First & To_String_Type ("; ") & Later;
      end if;
   end Join_Failure_Message;

   --  The result of a plain failure (an error that was set, not raised) that a
   --  later rejection or hook found recorded: its status and its exit code are
   --  the run's (first failure wins). A middleware wrapping the handler makes it
   --  a middleware error, as the post-handler hooks see it.
   function Recorded_Failure (Context : Ctx.Execution_Context; Had_Stage_Middleware : Boolean) return Execution_Result
   is
   begin
      if Had_Stage_Middleware then
         return
           (Status          => Exec_Middleware_Error,
            Error_Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg       => Ctx.Get_Error_Message (Context),
            others          => <>);
      end if;

      return
        (Status          => Exec_Handler_Error,
         Error_Exit_Code => Ctx.Get_Exit_Code (Context),
         Error_Msg       => Ctx.Get_Error_Message (Context),
         others          => <>);
   end Recorded_Failure;

   procedure Run_Middleware_Stage
     (Engine       : Execution_Engine;
      Command_Id   : Cmd.Command_Id;
      Stage        : Middleware_Stage;
      Handler      : Handler_Handle.Handle;
      Context      : in out Ctx.Execution_Context;
      Raised       : out Boolean;
      Message      : out String_Type;
      Raised_State : out Ctx.Execution_State)
   is
      --  The chain of this run: the applicable middleware in registry order,
      --  then the handler. It is a local value, so a run nested in a
      --  middleware owns its own chain (llr_1_cmd.17).
      Stage_Chain : Mw_Chain.Chain;
   begin
      Mw_Chain.Init (Stage_Chain, Handler);

      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Stage = Stage
              and then (Entry_Val.Command_Id = Cmd.No_Command
                        or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
            then
               Mw_Chain.Add (Stage_Chain, Entry_Val.Middleware);
            end if;
         end;
      end loop;

      --  The stage entry point is frame 0. With no middleware it runs the
      --  handler directly.
      Mw_Callbacks.Proceed (Stage_Chain, Context);

      Raised := Mw_Chain.Has_Raised (Stage_Chain);
      Message := Stage_Chain.Raised_Message;
      Raised_State := Stage_Chain.Raised_State;
   end Run_Middleware_Stage;

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   is
      Command_Id           : constant Cmd.Command_Id := Cmd.Command_Id (Ctx.Get_Command_Id (Context));
      Handler              : constant Handler_Handle.Handle := Get_Handler (Engine, Command_Id);
      Had_Stage_Middleware : constant Boolean :=
        Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Handler) > 0;
      Evaluation           : Pre.Evaluation_Result;
      Mw_Raised            : Boolean;
      Mw_Message           : String_Type;
      Mw_State             : Ctx.Execution_State;
      Mw_Result            : Execution_Result := (Status => Exec_Success, Success_Exit_Code => 0, others => <>);
      --  A raising predicate: the handler does not run, the post-handler hooks
      --  and the finalizers do (human decision 2026-11-07).
      Predicate_Raised     : Boolean := False;
   begin
      if Handler_Handle.Is_Null (Handler) then
         Result := (Status => Exec_No_Handler, Error_Msg => No_Handler_Message, others => <>);
         return;
      end if;

      Run_Middleware_Stage
        (Engine,
         Command_Id,
         Stage_Pre_Prerequisites,
         Handler_Handle.No_Handle,
         Context,
         Mw_Raised,
         Mw_Message,
         Mw_State);

      --  A middleware that raised ends the run at once: the predicates, the
      --  pre hooks and the handler do not run (ADR-0042). The outcome is the one
      --  at the raise (first failure wins).
      if Mw_Raised then
         Mw_Result := Raised_Outcome (Context, Mw_State, Mw_Message);
         Adopt_Raised_State (Context, Mw_State, Mw_Result);
         Result := Mw_Result;
         return;
      end if;

      if Ctx.Has_Failure (Context) then
         Result :=
           (Status          => Exec_Middleware_Error,
            Error_Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg       => Ctx.Get_Error_Message (Context),
            others          => <>);
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Success_Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
         return;
      end if;

      Ctx.Set_Phase (Context, Ctx.Phase_Prerequisites);
      Pre.Predicates.Evaluate_All (Context.Command_Definition, Context, Evaluation);

      if Pre.Is_Satisfied (Evaluation) then
         Context.Prerequisites.Last_Index := 0;
         Context.Prerequisites.Failed := False;
         Context.Prerequisites.Failure_Message := Empty_String;
      else
         declare
            Failure_Message : constant String_Type := Pre.Error_Message_Of (Evaluation);
         begin
            Context.Prerequisites.Last_Index := Pre.Failed_Index_Of (Evaluation);
            Context.Prerequisites.Failed := True;
            Context.Prerequisites.Failure_Message := Failure_Message;

            --  A raising predicate is an internal error, not a failed
            --  prerequisite: the raise is recorded for the later hooks and the
            --  finalizers, and it exits with Exit_Internal (ADR-0042).
            if Pre.Is_Callback_Raised (Evaluation) then
               --  A raising predicate is a raise: the handler does not run, the
               --  post-handler hooks and the finalizers do (llr_2_cmd_prerequisites.10).
               --  No frame has run, so the state is the current one.
               Mw_Raised := True;
               Mw_Message := Failure_Message;
               Mw_Result := Raised_Callback_Result (Context, Failure_Message);
               Record_Raised_Outcome (Context, Mw_Result);
               Predicate_Raised := True;
            else
               Ctx.Set_Error (Context, Failure_Message);
               Result :=
                 (Status          => Exec_Prerequisite_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Failure_Message,
                  others          => <>);
               return;
            end if;
         end;
      end if;

      if not Predicate_Raised then
         --  The named point now also carries the legacy pre hooks (mapped at
         --  registration), so one sorted pass runs both.  Only an Error is a
         --  rejection; a Short_Circuit at On_Pre_Handler proceeds to the next
         --  phase (llr_3_hooks.4), and a legacy hook that set context error
         --  state is classified by the Has_Error check below.
         Ctx.Set_Phase (Context, Ctx.Phase_Pre_Hooks);
         declare
            Outcome   : Hks.Hook_Outcome;
            Error_Msg : String_Type;
         begin
            Hks.Execute_Hooks_At_Point
              (Hooks      => Engine.Hooks,
               Hook_Point => Hks.On_Pre_Handler,
               Command_Id => Command_Id,
               Context    => Context,
               Outcome    => Outcome,
               Error_Msg  => Error_Msg);

            --  A rejection after a failure already recorded does not replace it: the
            --  recorded failure keeps its status and exit code (first failure wins).
            if Outcome = Hks.Outcome_Rejected_After_Failure then
               Result :=
                 (Status          => Exec_Pre_Hook_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Ctx.Get_Error_Message (Context),
                  others          => <>);
               return;
            end if;

            if Outcome = Hks.Outcome_Error then
               Result := (Status => Exec_Pre_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
               return;
            end if;

            --  A raising hook is an internal error, not a rejection (ADR-0042).  The
            --  raise is recorded for the later hooks and the finalizers (human
            --  decision 2026-11-06).
            if Outcome = Hks.Outcome_Callback_Raised then
               Result := Raised_Callback_Result (Context, Error_Msg);
               Record_Raised_Outcome (Context, Result);
               return;
            end if;
         end;

         if Ctx.Has_Failure (Context) then
            Result :=
              (Status          => Exec_Pre_Hook_Error,
               Error_Exit_Code => Ctx.Get_Exit_Code (Context),
               Error_Msg       => Ctx.Get_Error_Message (Context),
               others          => <>);
            return;
         end if;

         if Ctx.Should_Exit (Context) then
            Ctx.Set_Phase (Context, Ctx.Phase_Completed);
            Result := (Status => Exec_Success, Success_Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
            return;
         end if;

         Run_Middleware_Stage (Engine, Command_Id, Stage_Handler, Handler, Context, Mw_Raised, Mw_Message, Mw_State);

         --  A middleware or the handler that raised ends the chain. Its status is
         --  fixed now, from the state at the raise (ADR-0042, nesting rule; a
         --  raising handler has its effects discarded, layer 4; first failure
         --  wins). The post-handler hooks still run, as after a middleware error
         --  (human decision 2026-11-05), and the result is returned after them.
         if Mw_Raised then
            Mw_Result := Raised_Outcome (Context, Mw_State, Mw_Message);
            Adopt_Raised_State (Context, Mw_State, Mw_Result);
         end if;
      end if;

      --  A raising predicate has recorded its outcome; the post-handler hooks
      --  and the finalizers run after it, as after a raising middleware.
      declare
         Had_Error   : constant Boolean := Ctx.Has_Failure (Context);
         Hook_Raised : Boolean := False;
         Hook_Text   : String_Type := Empty_String;
      begin
         declare
            Outcome   : Hks.Hook_Outcome;
            Error_Msg : String_Type;
         begin
            Hks.Execute_Hooks_At_Point
              (Hooks      => Engine.Hooks,
               Hook_Point => Hks.On_Post_Handler,
               Command_Id => Command_Id,
               Context    => Context,
               Outcome    => Outcome,
               Error_Msg  => Error_Msg);

            --  A rejecting post hook does not replace a raising middleware's
            --  status: first failure wins (the raise, an earlier failure or a
            --  non-zero exit code of the handler).  The rejection is reported
            --  in the same message.
            if (Outcome = Hks.Outcome_Error or else Outcome = Hks.Outcome_Rejected_After_Failure) and then Mw_Raised
            then
               Result := Mw_Result;
               if Length (Error_Msg) = 0 then
                  Result.Callback_Message := Mw_Message;
               else
                  Result.Callback_Message := Join_Failure_Message (Mw_Message, Error_Msg);
               end if;
               return;
            end if;

            --  First failure wins: a rejection after a failure already recorded
            --  keeps that failure's status and exit code; the rejection is
            --  reported after "; ". The recorded failure is the run's, or the one
            --  an earlier hook of this point recorded.
            if Outcome = Hks.Outcome_Rejected_After_Failure then
               if Had_Error then
                  Result := Recorded_Failure (Context, Had_Stage_Middleware);
               else
                  Result :=
                    (Status          => Exec_Post_Hook_Error,
                     Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                     Error_Msg       => Ctx.Get_Error_Message (Context),
                     others          => <>);
               end if;
               Result.Error_Msg := Ctx.Get_Error_Message (Context);
               return;
            end if;

            if Outcome = Hks.Outcome_Error then
               Result := (Status => Exec_Post_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
               return;
            end if;

            --  A raising hook (ADR-0042, human decision 2026-11-05) is carried
            --  in the result whatever the status, so the root command reports
            --  it before any diagnostic-driven return.  When the handler
            --  already failed -- an error, or a non-zero exit code it chose --
            --  its status is kept (first failure wins); otherwise it is the
            --  internal error.  After a raising middleware the status is the
            --  one fixed above, so the hook only adds its message.
            if Outcome = Hks.Outcome_Callback_Raised then
               Hook_Raised := True;
               Hook_Text := Error_Msg;
               if not Mw_Raised and then not Had_Error then
                  Result := Raised_Callback_Result (Context, Error_Msg);
                  if Result.Status = Exec_Callback_Error then
                     Record_Raised_Outcome (Context, Result);
                     return;
                  end if;
               end if;
            end if;
         end;

         --  The status fixed for a raising middleware is the result; a raising
         --  post hook that followed it only adds its message to the report.
         if Mw_Raised then
            Result := Mw_Result;
            if Hook_Raised then
               Result.Callback_Message := Join_Failure_Message (Mw_Message, Hook_Text);
            end if;
            return;
         end if;

         if Ctx.Has_Failure (Context) and then not Had_Error then
            Result :=
              (Status           => Exec_Post_Hook_Error,
               Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
               Error_Msg        => Ctx.Get_Error_Message (Context),
               Callback_Raised  => Hook_Raised,
               Callback_Message => Hook_Text);
            return;
         end if;

         --  The post-handler hooks observed the phase of the work they follow
         --  (Phase_Handler, or Phase_Middleware when middleware stopped the
         --  chain).  Enter the post-hook phase only now, so a post hook that
         --  set an error is still reported as Exec_Post_Hook_Error above (a
         --  Set_Phase would otherwise clear the error state).
         Ctx.Set_Phase (Context, Ctx.Phase_Post_Hooks);

         if Had_Error then
            if Ctx.Get_Phase (Context) = Ctx.Phase_Middleware
              or else (Ctx.Get_Phase (Context) = Ctx.Phase_Post_Hooks and then Had_Stage_Middleware)
            then
               Result :=
                 (Status           => Exec_Middleware_Error,
                  Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
                  Error_Msg        => Ctx.Get_Error_Message (Context),
                  Callback_Raised  => Hook_Raised,
                  Callback_Message => Hook_Text);
            else
               Result :=
                 (Status           => Exec_Handler_Error,
                  Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
                  Error_Msg        => Ctx.Get_Error_Message (Context),
                  Callback_Raised  => Hook_Raised,
                  Callback_Message => Hook_Text);
            end if;

            --  Entering the post-hook phase cleared the error phase above. The
            --  earlier failure is restored, so the finalizers observe it: first
            --  failure wins (human decision 2026-11-06).
            Ctx.Set_Phase (Context, Ctx.Phase_Error);
            --  The exit code of the recorded failure is frozen: nothing to restore.
            return;
         end if;

         --  A hook that raised while the handler left a non-zero exit code
         --  keeps that code; the root command reports the exception.
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result :=
           (Status            => Exec_Success,
            Success_Exit_Code => Ctx.Get_Exit_Code (Context),
            Callback_Raised   => Hook_Raised,
            Callback_Message  => Hook_Text);
      end;
   end Execute_Command;

   function Execute_Command (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
   with SPARK_Mode => Off
   is
      Result : Execution_Result;
   begin
      Execute_Command (Engine, Context, Result);
      return Result;
   end Execute_Command;

   procedure Execute (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) is
      Result : Execution_Result;
   begin
      Execute_Command (Engine, Context, Result);
   end Execute;

end Aclida.CLI.Execution;
