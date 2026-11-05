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
      Entry_Val : constant Handler_Entry := (Handler => Handler, Command_Id => Command_Id);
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

   function Get_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Handler_Procedure is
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

      return null;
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
        (Middleware => Mw, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority, Stage => Stage);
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
        (Middleware => Mw, Command_Id => Cmd.No_Command, Priority => Priority, Stage => Stage);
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

   --  One continuation flag per active middleware invocation (index 0 is the
   --  stage entry point): the continuation a middleware received is consumed
   --  by its first Next call, so a second call from the same invocation is a
   --  no-op even when a downstream middleware short-circuits and the handler
   --  is never reached (RRD3-F3, A15).
   type Continuation_Flags is array (Natural range 0 .. Max_Middleware) of Boolean;

   type Middleware_Chain_State is record
      Engine      : Execution_Engine;
      Command_Id  : Cmd.Command_Id;
      Stage       : Middleware_Stage;
      Handler     : Handler_Procedure;
      Chain_Index : Natural;
      Chain_Count : Natural;
      Finished    : Boolean := False;
      Consumed    : Continuation_Flags := [others => False];
      Activation  : Natural := 0;
   end record;

   --  A15: the storage of the innermost active middleware chain.  It is NOT a
   --  shared chain: Run_Middleware_Stage snapshots it on entry and restores it
   --  on every exit (normal and exceptional), so a chain nested in a
   --  middleware or handler is independent of its caller.  `Finished` makes a
   --  second Next a no-op once the handler was reached; `Consumed` makes it a
   --  no-op per middleware invocation, including when a downstream middleware
   --  short-circuits before the handler.  (Ada has no closures and the public
   --  Middleware/Next profiles are frozen, so the state has to live here; the
   --  save/restore makes it behave per invocation.)
   Chain_State : Middleware_Chain_State :=
     (Engine      => Create_Engine,
      Command_Id  => Cmd.Command_Id'First,
      Stage       => Stage_Handler,
      Handler     => null,
      Chain_Index => 0,
      Chain_Count => 0,
      Finished    => False,
      Consumed    => [others => False],
      Activation  => 0);

   procedure Execute_Next_In_Chain (Context : in out Ctx.Execution_Context);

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

   function Get_Middleware_At_Position
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Stage : Middleware_Stage; Position : Positive)
      return Middleware_Procedure
   is
      Current_Position : Natural := 0;
   begin
      --  The registry is kept sorted by ascending priority at registration,
      --  so one pass in index order yields the priority order (stable ties).
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Stage = Stage
              and then (Entry_Val.Command_Id = Cmd.No_Command
                        or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
            then
               Current_Position := Current_Position + 1;
               if Current_Position = Position then
                  return Entry_Val.Middleware;
               end if;
            end if;
         end;
      end loop;

      return null;
   end Get_Middleware_At_Position;

   procedure Execute_Next_In_Chain (Context : in out Ctx.Execution_Context) is
   begin
      --  A second Next call from the same middleware invocation is a no-op
      --  (RRD3-F3, A15): the continuation is consumed by its first call,
      --  whether or not the downstream chain reached the handler.
      if Chain_State.Finished then
         return;
      end if;
      if Chain_State.Consumed (Chain_State.Activation) then
         return;
      end if;
      Chain_State.Consumed (Chain_State.Activation) := True;

      Chain_State.Chain_Index := Chain_State.Chain_Index + 1;

      if Chain_State.Chain_Index > Chain_State.Chain_Count then
         Chain_State.Finished := True;
         if Chain_State.Handler /= null then
            Ctx.Set_Phase (Context, Ctx.Phase_Handler);
            Chain_State.Handler (Context);
         end if;
      else
         Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
         declare
            Mw : constant Middleware_Procedure :=
              Get_Middleware_At_Position
                (Chain_State.Engine, Chain_State.Command_Id, Chain_State.Stage, Chain_State.Chain_Index);
         begin
            if Mw /= null then
               Chain_State.Activation := Chain_State.Activation + 1;
               Mw (Context, Execute_Next_In_Chain'Access);
               Chain_State.Activation := Chain_State.Activation - 1;
            else
               Execute_Next_In_Chain (Context);
            end if;
         end;
      end if;
   end Execute_Next_In_Chain;

   procedure Run_Middleware_Stage
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Stage      : Middleware_Stage;
      Handler    : Handler_Procedure;
      Context    : in out Ctx.Execution_Context)
   is
      Mw_Count : constant Natural := Get_Applicable_Middleware_Count (Engine, Command_Id, Stage);
   begin
      if Mw_Count > 0 then
         --  Save the caller's chain state and restore it on every exit (N5):
         --  a chain run from inside a middleware (a nested Run) must not
         --  disturb the outer chain's cursor, handler or engine.
         declare
            Saved : constant Middleware_Chain_State := Chain_State;
         begin
            Chain_State :=
              (Engine      => Engine,
               Command_Id  => Command_Id,
               Stage       => Stage,
               Handler     => Handler,
               Chain_Index => 0,
               Chain_Count => Mw_Count,
               Finished    => False,
               Consumed    => [others => False],
               Activation  => 0);
            begin
               Execute_Next_In_Chain (Context);
            exception
               when others =>
                  Chain_State := Saved;
                  raise;
            end;
            Chain_State := Saved;
         end;
      elsif Handler /= null then
         Ctx.Set_Phase (Context, Ctx.Phase_Handler);
         Handler (Context);
      end if;
   end Run_Middleware_Stage;

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   is
      Command_Id           : constant Cmd.Command_Id := Cmd.Command_Id (Ctx.Get_Command_Id (Context));
      Handler              : constant Handler_Procedure := Get_Handler (Engine, Command_Id);
      Had_Stage_Middleware : constant Boolean :=
        Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Handler) > 0;
      Evaluation           : Pre.Evaluation_Result;
   begin
      if Handler = null then
         Result := (Status => Exec_No_Handler, Error_Msg => No_Handler_Message, others => <>);
         return;
      end if;

      Run_Middleware_Stage (Engine, Command_Id, Stage_Pre_Prerequisites, null, Context);

      if Ctx.Has_Error (Context) then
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
            Ctx.Set_Error (Context, Failure_Message);

            --  A raising predicate is an internal error, not a failed
            --  prerequisite: it exits with Exit_Internal (ADR-0042).
            if Pre.Is_Callback_Raised (Evaluation) then
               Result :=
                 (Status          => Exec_Callback_Error,
                  Error_Exit_Code => Integer (Aclida.Defaults.Exit_Internal),
                  Error_Msg       => Failure_Message,
                  others          => <>);
            else
               Result :=
                 (Status          => Exec_Prerequisite_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Failure_Message,
                  others          => <>);
            end if;
            return;
         end;
      end if;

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

         if Outcome = Hks.Outcome_Error then
            Result := (Status => Exec_Pre_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
            return;
         end if;

         --  A raising hook is an internal error, not a rejection (ADR-0042).
         if Outcome = Hks.Outcome_Callback_Raised then
            Result :=
              (Status          => Exec_Callback_Error,
               Error_Exit_Code => Integer (Aclida.Defaults.Exit_Internal),
               Error_Msg       => Error_Msg,
               others          => <>);
            return;
         end if;
      end;

      if Ctx.Has_Error (Context) then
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

      Run_Middleware_Stage (Engine, Command_Id, Stage_Handler, Handler, Context);

      declare
         Had_Error   : constant Boolean := Ctx.Has_Error (Context);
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

            if Outcome = Hks.Outcome_Error then
               Result := (Status => Exec_Post_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
               return;
            end if;

            --  A raising hook (ADR-0042, human decision 2026-11-05) is carried
            --  in the result whatever the status, so the root command reports
            --  it before any diagnostic-driven return.  When the handler
            --  already failed -- an error, or a non-zero exit code it chose --
            --  its status is kept (first failure wins); otherwise it is the
            --  internal error.
            if Outcome = Hks.Outcome_Callback_Raised then
               Hook_Raised := True;
               Hook_Text := Error_Msg;
               if not Had_Error and then Ctx.Get_Exit_Code (Context) = 0 then
                  Result :=
                    (Status          => Exec_Callback_Error,
                     Error_Exit_Code => Integer (Aclida.Defaults.Exit_Internal),
                     Error_Msg       => Error_Msg,
                     Hook_Raised     => True,
                     Hook_Message    => Error_Msg);
                  return;
               end if;
            end if;
         end;

         if Ctx.Has_Error (Context) and then not Had_Error then
            Result :=
              (Status          => Exec_Post_Hook_Error,
               Error_Exit_Code => Ctx.Get_Exit_Code (Context),
               Error_Msg       => Ctx.Get_Error_Message (Context),
               Hook_Raised     => Hook_Raised,
               Hook_Message    => Hook_Text);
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
                 (Status          => Exec_Middleware_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Ctx.Get_Error_Message (Context),
                  Hook_Raised     => Hook_Raised,
                  Hook_Message    => Hook_Text);
               return;
            else
               Result :=
                 (Status          => Exec_Handler_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Ctx.Get_Error_Message (Context),
                  Hook_Raised     => Hook_Raised,
                  Hook_Message    => Hook_Text);
               return;
            end if;
         end if;

         --  A hook that raised while the handler left a non-zero exit code
         --  keeps that code; the root command reports the exception.
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result :=
           (Status            => Exec_Success,
            Success_Exit_Code => Ctx.Get_Exit_Code (Context),
            Hook_Raised       => Hook_Raised,
            Hook_Message      => Hook_Text);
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
