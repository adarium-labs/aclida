-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context.Observation;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.CLI.String_Type_Text;
with String_Types; use String_Types;
with Aclida.CLI.Execution_Machine;
with Aclida.Defaults;

package body Aclida.CLI.Execution
  with SPARK_Mode
is

   package Pre renames Aclida.CLI.Prerequisites;

   package Mach renames Aclida.CLI.Execution_Machine;
   package Obs renames Aclida.CLI.Context.Observation;

   use type Mach.Hook_Point;
   use type Mach.Stage_Kind;
   use type Mach.Stop_Status;
   use type Mach.Wait_Kind;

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
      return To_String_Type (I18n_Calls.Tr ("no handler is registered for the command", "error"));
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

   function Error_Message_Of (Result : Execution_Result) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Result.Error_Msg));

   function Create_Engine return Execution_Engine is
   begin
      return
        (Handlers   => Handler_Vectors.Empty_Vector (Max_Handlers),
         Middleware => Middleware_Vectors.Empty_Vector (Max_Middleware),
         Hooks      => Hks.Empty_Hook_Vector);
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
      Error_Msg  : out Hks.Callback_Text;
      Scope      : Hks.Hook_Scope := Hks.All_Scopes) is
   begin
      Hks.Execute_Hooks_At_Point (Engine.Hooks, Hook_Point, Command_Id, Context, Outcome, Error_Msg, Scope);
   end Execute_Hooks_At_Point;

   procedure Insert_Middleware_Entry (Engine : in out Execution_Engine; Entry_Val : Middleware_Entry)
   with
     Pre  => Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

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
         pragma Loop_Invariant (Insert_Pos <= Natural (Middleware_Vectors.Length (Engine.Middleware)) + 1);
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
            Error_Msg        => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
            Callback_Raised  => True,
            Callback_Message => Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Message)));

      elsif Ctx.Get_Exit_Code (Context) /= 0 then
         return
           (Status            => Exec_Success,
            Success_Exit_Code => Ctx.Get_Exit_Code (Context),
            Callback_Raised   => True,
            Callback_Message  =>
              Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Message)));

      else
         return
           (Status           => Exec_Callback_Error,
            Error_Exit_Code  => Integer (Aclida.Defaults.Exit_Internal),
            Error_Msg        => Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Message)),
            Callback_Raised  => True,
            Callback_Message => Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Message)));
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
         Ctx.Record_Failure
           (Context, To_String_Type (Aclida.UTF_8_Storage.Value (Outcome.Error_Msg)), Outcome.Error_Exit_Code);
      elsif Outcome.Status = Exec_Success and then Outcome.Callback_Raised then
         Ctx.Set_Error (Context, To_String_Type (Aclida.UTF_8_Storage.Value (Outcome.Callback_Message)));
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
   --  not added again. Total (human decision 2026-11-09, FIXED-9): both texts are bounded
   --  first, so the joined text is at most 2 * MAX_FAILURE_TEXT_LENGTH + 2 characters.
   --  The join of two bounded texts: a helper on the bounded values only, so that its proof does not carry the
   --  statement of Bounded_Failure_Text.
   function Join_Bounded (Head : Ctx.Failure_Text; Tail : Ctx.Failure_Text) return String_Type is
   begin
      if Head'Length = 0 then
         return To_String_Type (Tail);
      elsif Tail'Length = 0 or else Tail = Head then
         return To_String_Type (Head);
      else
         return To_String_Type (Head) & String'("; ") & To_String_Type (Tail);
      end if;
   end Join_Bounded;

   function Join_Failure_Message (First : String_Type; Later : String_Type) return String_Type is
      Head : constant Ctx.Failure_Text :=
        Ctx.Bounded_Failure_Text (Aclida.CLI.String_Type_Text.Message_Text_Of (First));
      Tail : constant Ctx.Failure_Text :=
        Ctx.Bounded_Failure_Text (Aclida.CLI.String_Type_Text.Message_Text_Of (Later));
   begin
      return Join_Bounded (Head, Tail);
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
            Error_Msg       => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
            others          => <>);
      end if;

      return
        (Status          => Exec_Handler_Error,
         Error_Exit_Code => Ctx.Get_Exit_Code (Context),
         Error_Msg       => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
         others          => <>);
   end Recorded_Failure;

   --  The machine's status of a driver outcome: the two enumerations carry the same statuses.
   function Machine_Status_Of (Status : Execution_Status) return Mach.Stop_Status
   is (case Status is
         when Exec_Success            => Mach.Success,
         when Exec_No_Handler         => Mach.No_Handler,
         when Exec_Prerequisite_Error => Mach.Prerequisite_Error,
         when Exec_Callback_Error     => Mach.Callback_Error,
         when Exec_Pre_Hook_Error     => Mach.Pre_Hook_Error,
         when Exec_Pre_Hook_Rejected  => Mach.Pre_Hook_Rejected,
         when Exec_Handler_Error      => Mach.Handler_Error,
         when Exec_Middleware_Error   => Mach.Middleware_Error,
         when Exec_Post_Hook_Error    => Mach.Post_Hook_Error,
         when Exec_Post_Hook_Rejected => Mach.Post_Hook_Rejected);

   --  The outcome of a hook point, as the machine reads it.
   function Machine_Outcome (Outcome : Hks.Hook_Outcome) return Mach.Hook_Outcome is
   begin
      case Outcome is
         when Hks.Outcome_Continue | Hks.Outcome_Short_Circuit =>
            return Mach.Hook_Continue;

         when Hks.Outcome_Error                                =>
            return Mach.Hook_Error;

         when Hks.Outcome_Callback_Raised                      =>
            return Mach.Hook_Callback_Raised;

         when Hks.Outcome_Rejected_After_Failure               =>
            return Mach.Hook_Rejected_After_Failure;
      end case;
   end Machine_Outcome;

   --  One command run (ADR-0042 § 4, E-pull). The machine (Aclida.CLI.Execution_Machine) decides the sequence and
   --  the status of the run; this procedure is the Off driver (boundary B-CB-2). It asks the machine for the next
   --  action, performs it (the middleware and the handler through Proceed, the predicates, the hooks), reports
   --  what it observed, and settles the context to the machine's status, until the machine stops. The machine
   --  holds no text: the messages are the driver's, taken from the raise, the predicate and the hook.
   --
   --  The machine lives in the continuation (Chain), so a middleware reaches it only through Proceed.
   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   with SPARK_Mode => Off
   is
      Command_Id           : constant Cmd.Command_Id := Cmd.Command_Id (Ctx.Get_Command_Id (Context));
      Handler              : constant Handler_Handle.Handle := Get_Handler (Engine, Command_Id);
      Had_Stage_Middleware : constant Boolean :=
        Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Handler) > 0;

      --  The continuation of this run. It holds the machine of the run.
      Chain       : Mw_Chain.Chain;
      Act         : Mach.Action;
      Mw_Raised   : Boolean := False;
      Mw_Message  : String_Type := Empty_String;
      Mw_Result   : Execution_Result := (Status => Exec_Success, Success_Exit_Code => 0, others => <>);
      Hook_Raised : Boolean := False;
      Hook_Text   : String_Type := Empty_String;
      --  The outcome the machine decided at its Stop action (the status and the exit code the driver must report).
      Decided     : Mach.Stop_Result;
      Final       : Execution_Result := (Status => Exec_Success, Success_Exit_Code => 0, others => <>);

      --  Run one stage: its middleware, then the handler (the handler stage only). The stage entry is frame 0, so
      --  its Proceed runs the chain and returns when the chain has ended.
      procedure Run_Stage (Stage : Middleware_Stage) is
      begin
         Mw_Chain.Begin_Stage (Chain, (if Stage = Stage_Handler then Handler else Handler_Handle.No_Handle));
         for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
            declare
               Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
            begin
               if Entry_Val.Stage = Stage
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  Mw_Callbacks.Drive_Add (Chain, Entry_Val.Middleware);
               end if;
            end;
         end loop;

         Mw_Callbacks.Proceed (Chain, Context);

         if Mw_Chain.Has_Raised (Chain) then
            Mw_Raised := True;
            Mw_Message := To_String_Type (Mw_Chain.Value (Chain.Raised_Message));
            Mw_Result := Raised_Outcome (Context, Chain.Raised_State, Mw_Message);
            Adopt_Raised_State (Context, Chain.Raised_State, Mw_Result);
         end if;

         --  The predicates count the prerequisites the command has now: a pre-stage middleware may have replaced
         --  the command (the public Context.Command_Definition), so the count is taken when the stage returns.
         Mw_Callbacks.Drive_Stage_Done
           (Chain.Run,
            Obs.Observe (Context),
            (if Stage = Stage_Pre_Prerequisites then Cmd.Prerequisite_Count (Context.Command_Definition) else 0));

         if Stage = Stage_Pre_Prerequisites then
            if Chain.Run.Wait = Mach.Stopped then
               if Mw_Raised then
                  Final := Mw_Result;

               elsif Chain.Run.Result.Status = Mach.Middleware_Error then
                  Final :=
                    (Status          => Exec_Middleware_Error,
                     Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                     Error_Msg       => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
                     others          => <>);

               else
                  Ctx.Set_Phase (Context, Ctx.Phase_Completed);
                  Final := (Status => Exec_Success, Success_Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
               end if;

            else
               --  The prerequisites start. The machine asks for each predicate in turn (Predicate_Reported); no
               --  predicate is called here.
               Ctx.Set_Phase (Context, Ctx.Phase_Prerequisites);
               Context.Prerequisites.Last_Index := 0;
               Context.Prerequisites.Failed := False;
               Ctx.Set_Prerequisite_Failure_Message (Context.Prerequisites, "");
            end if;
         end if;

         Mw_Callbacks.Settle (Chain, Context);
      end Run_Stage;

      --  Evaluate the predicate at Index and report its outcome: the predicate holds, does not hold (a rejection,
      --  the failure is its text), or raises (the handler does not run; the post hooks and the finalizers do).
      --  The predicate is called here, through the dispatch of Evaluate_Predicate (B-CB-1); no wrapper encloses it.
      procedure Predicate_Reported (Index : Positive) is
         Evaluation : Pre.Evaluation_Result;
         Failure    : String_Type;
      begin
         --  The machine counts the predicates from the command the run has when the pre stage returns, and no user
         --  code runs between that count and this call, so the index is in range: a failure is a driver fault.
         if Index > Cmd.Prerequisite_Count (Context.Command_Definition) then
            raise Mw_Callbacks.Driver_Fault
              with "driver fault: the predicate index is past the command's prerequisites";
         end if;

         Pre.Predicates.Evaluate_Predicate (Context.Command_Definition, Context, Index, Evaluation);

         if Pre.Is_Satisfied (Evaluation) then
            Mw_Callbacks.Drive_Report_Predicate (Chain.Run, Mach.Predicate_Holds, Obs.Observe (Context), False);

         else
            Ctx.Set_Prerequisite_Failure_Message (Context.Prerequisites, Pre.Error_Message_Of (Evaluation));
            Failure := To_String_Type (Ctx.Get_Prerequisite_Failure_Message (Context.Prerequisites));
            Context.Prerequisites.Last_Index := Pre.Failed_Index_Of (Evaluation);
            Context.Prerequisites.Failed := True;

            if Pre.Is_Callback_Raised (Evaluation) then
               --  A raising predicate: the handler does not run; the post hooks and the finalizers do.
               Mw_Raised := True;
               Mw_Message := Failure;
               Mw_Result := Raised_Callback_Result (Context, Failure);
               Mw_Callbacks.Drive_Report_Predicate
                 (Chain.Run, Mach.Predicate_Raised, Obs.Observe (Context), Length (Failure) > 0);
               Record_Raised_Outcome (Context, Mw_Result);

            else
               Mw_Callbacks.Drive_Report_Predicate
                 (Chain.Run, Mach.Predicate_Not_Holds, Obs.Observe (Context), Length (Failure) > 0);
               Ctx.Set_Error (Context, Failure);
               Final :=
                 (Status          => Exec_Prerequisite_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       =>
                    Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Failure)),
                  others          => <>);
            end if;
         end if;

         Mw_Callbacks.Settle (Chain, Context);
      end Predicate_Reported;

      --  The pre-handler hooks. A rejection after a failure keeps the failure; a raising hook is the run's raise.
      procedure Pre_Hooks is
         Outcome      : Hks.Hook_Outcome;
         Msg          : String_Type;
         Hook_Message : Hks.Callback_Text;
      begin
         Ctx.Set_Phase (Context, Ctx.Phase_Pre_Hooks);
         --  The hook flag of the context is the machine's indication (llr_1_cmd.46): set before the hooks run.
         Context.State.In_Hook := Chain.Run.In_Hook;
         Hks.Execute_Hooks_At_Point
           (Hooks      => Engine.Hooks,
            Hook_Point => Hks.On_Pre_Handler,
            Command_Id => Command_Id,
            Context    => Context,
            Outcome    => Outcome,
            Error_Msg  => Hook_Message);
         Msg := To_String_Type (Hks.Value (Hook_Message));
         Mw_Callbacks.Drive_Report_Hooks
           (Chain.Run, Machine_Outcome (Outcome), Obs.Observe (Context), Length (Msg) > 0);

         if Outcome = Hks.Outcome_Callback_Raised then
            Final := Raised_Callback_Result (Context, Msg);
            Record_Raised_Outcome (Context, Final);
         end if;

         if Chain.Run.Wait = Mach.Stopped then
            case Chain.Run.Result.Status is
               when Mach.Pre_Hook_Error    =>
                  Final :=
                    (Status          => Exec_Pre_Hook_Error,
                     Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                     Error_Msg       => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
                     others          => <>);

               when Mach.Pre_Hook_Rejected =>
                  Final :=
                    (Status    => Exec_Pre_Hook_Rejected,
                     Error_Msg => Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Msg)),
                     others    => <>);

               when Mach.Success           =>
                  if Outcome /= Hks.Outcome_Callback_Raised then
                     Ctx.Set_Phase (Context, Ctx.Phase_Completed);
                     Final := (Status => Exec_Success, Success_Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
                  end if;

               when others                 =>
                  --  A raise: Final is the outcome Raised_Callback_Result gave it above.
                  null;
            end case;
         end if;

         Mw_Callbacks.Settle (Chain, Context);
      end Pre_Hooks;

      --  The post-handler hooks, then the end of the run. The status is the machine's; the messages are the
      --  driver's (the raise, the hook, the failure recorded below).
      procedure Post_Hooks is
         Outcome      : Hks.Hook_Outcome;
         Msg          : String_Type;
         Hook_Message : Hks.Callback_Text;
      begin
         --  The hook flag of the context is the machine's indication (llr_1_cmd.46): set before the hooks run.
         Context.State.In_Hook := Chain.Run.In_Hook;
         Hks.Execute_Hooks_At_Point
           (Hooks      => Engine.Hooks,
            Hook_Point => Hks.On_Post_Handler,
            Command_Id => Command_Id,
            Context    => Context,
            Outcome    => Outcome,
            Error_Msg  => Hook_Message);
         Msg := To_String_Type (Hks.Value (Hook_Message));
         Mw_Callbacks.Drive_Report_Hooks
           (Chain.Run, Machine_Outcome (Outcome), Obs.Observe (Context), Length (Msg) > 0);

         if Outcome = Hks.Outcome_Callback_Raised then
            Hook_Raised := True;
            Hook_Text := Msg;
            if not Mw_Raised and then not Chain.Run.Had_Error and then Chain.Run.Result.Status = Mach.Callback_Error
            then
               Final := Raised_Callback_Result (Context, Msg);
               Record_Raised_Outcome (Context, Final);
            end if;
         end if;

         if Mw_Raised then
            Final := Mw_Result;
            if Outcome = Hks.Outcome_Error or else Outcome = Hks.Outcome_Rejected_After_Failure then
               Final.Callback_Message :=
                 Aclida.UTF_8_Storage.To_Stored
                   (Aclida.CLI.String_Type_Text.Message_Text_Of
                      (if Length (Msg) = 0 then Mw_Message else Join_Failure_Message (Mw_Message, Msg)));
            elsif Hook_Raised then
               Final.Callback_Message :=
                 Aclida.UTF_8_Storage.To_Stored
                   (Aclida.CLI.String_Type_Text.Message_Text_Of (Join_Failure_Message (Mw_Message, Hook_Text)));
            end if;

         elsif Outcome = Hks.Outcome_Rejected_After_Failure then
            if Chain.Run.Had_Error then
               Final := Recorded_Failure (Context, Had_Stage_Middleware);
            else
               Final :=
                 (Status          => Exec_Post_Hook_Error,
                  Error_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg       => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
                  others          => <>);
            end if;
            Final.Error_Msg := Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context));

         elsif Outcome = Hks.Outcome_Error then
            Final :=
              (Status    => Exec_Post_Hook_Rejected,
               Error_Msg => Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Msg)),
               others    => <>);

         elsif Chain.Run.Result.Status = Mach.Callback_Error then
            null;

         elsif Chain.Run.Result.Status = Mach.Post_Hook_Error then
            Final :=
              (Status           => Exec_Post_Hook_Error,
               Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
               Error_Msg        => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
               Callback_Raised  => Hook_Raised,
               Callback_Message =>
                 Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Hook_Text)));

         else
            Ctx.Set_Phase (Context, Ctx.Phase_Post_Hooks);
            if Chain.Run.Had_Error then
               if Had_Stage_Middleware then
                  Final :=
                    (Status           => Exec_Middleware_Error,
                     Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
                     Error_Msg        => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
                     Callback_Raised  => Hook_Raised,
                     Callback_Message =>
                       Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Hook_Text)));
               else
                  Final :=
                    (Status           => Exec_Handler_Error,
                     Error_Exit_Code  => Ctx.Get_Exit_Code (Context),
                     Error_Msg        => Aclida.UTF_8_Storage.To_Stored (Ctx.Get_Error_Message (Context)),
                     Callback_Raised  => Hook_Raised,
                     Callback_Message =>
                       Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Hook_Text)));
               end if;
            else
               Ctx.Set_Phase (Context, Ctx.Phase_Completed);
               Final :=
                 (Status            => Exec_Success,
                  Success_Exit_Code => Ctx.Get_Exit_Code (Context),
                  Callback_Raised   => Hook_Raised,
                  Callback_Message  =>
                    Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (Hook_Text)));
            end if;
         end if;

         Mw_Callbacks.Settle (Chain, Context);
      end Post_Hooks;

   begin
      if Handler_Handle.Is_Null (Handler) then
         Result :=
           (Status    => Exec_No_Handler,
            Error_Msg =>
              Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.String_Type_Text.Message_Text_Of (No_Handler_Message)),
            others    => <>);
         return;
      end if;

      Mach.Start
        (Chain.Run,
         Has_Handler   => True,
         Pre_Count     => Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Pre_Prerequisites),
         Handler_Count => Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Handler),
         Initial       => Obs.Observe (Context));

      loop
         Mw_Callbacks.Drive_Next (Chain.Run, Act);

         case Act.Kind is
            when Mach.Stop                                                             =>
               Decided := Act.Result;
               exit;

            when Mach.Run_Stage                                                        =>
               Run_Stage (if Act.Stage = Mach.Stage_Pre_Chain then Stage_Pre_Prerequisites else Stage_Handler);

            when Mach.Evaluate_Predicate                                               =>
               Predicate_Reported (Act.Predicate);

            when Mach.Run_Hooks                                                        =>
               if Act.Point = Mach.Point_Pre_Handler then
                  Pre_Hooks;
               else
                  Post_Hooks;
               end if;

            when Mach.Noop | Mach.Chain_End | Mach.Enter_Middleware | Mach.Run_Handler =>
               raise Mw_Callbacks.Driver_Fault with "driver fault: a chain action at the top of the run";
         end case;
      end loop;

      --  The machine decided the status at its Stop: the outcome the driver reports (with the messages it keeps) must
      --  agree with it, or the driver has diverged from the machine. An outcome without an exit code is compared on
      --  its status alone.
      if Machine_Status_Of (Final.Status) /= Decided.Status
        or else (Final.Status /= Exec_No_Handler
                 and then Final.Status /= Exec_Pre_Hook_Rejected
                 and then Final.Status /= Exec_Post_Hook_Rejected
                 and then Exit_Code_Of (Final) /= Decided.Exit_Code)
      then
         raise Mw_Callbacks.Driver_Fault with "driver fault: the outcome disagrees with the machine's stop";
      end if;

      Result := Final;
   end Execute_Command;

   procedure Execute (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) is
      Result : Execution_Result;
   begin
      Execute_Command (Engine, Context, Result);
   end Execute;

   package body Command_Execution is

      function Execute_Command
        (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
      with SPARK_Mode => Off
      is
         Result : Execution_Result;
      begin
         Aclida.CLI.Execution.Execute_Command (Engine, Context, Result);
         return Result;
      end Execute_Command;

   end Command_Execution;

   function Callback_Raised_Of (Result : Execution_Result) return Boolean
   is (Result.Callback_Raised);

   function Callback_Message_Of (Result : Execution_Result) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Result.Callback_Message));

end Aclida.CLI.Execution;
