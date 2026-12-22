-------------------------------------------------------------------------------
--  Aclida.CLI.Execution_Machine - The proved core of one command execution (E-pull)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Execution_Machine
--
--  Purpose: The sequencing and the status of one Execute_Command run, as a
--  state machine that never calls user code (ADR-0042 § 4, E-pull; study
--  docs/plans/studies/s1-middleware-next-2026-11.md). The sequence is:
--  prerequisites (the stage entry, the middleware of the pre stage), the
--  predicates, the pre hooks, the handler stage (middleware frames, then the
--  handler), the post hooks. Next says what the driver must run; the Report
--  and Frame_Returned procedures record what the driver observed.
--
--  Design Notes:
--    No text. The machine carries the status (phase, exit code, should-exit,
--    whether a message was recorded, the write count) but no message. The
--    driver keeps the messages and the state it restores; the machine says
--    which restore applies.
--
--    Observed state. After user code (a predicate, a hook, a frame) and after
--    the driver's own writes, the driver reports the context as observed.
--    The machine takes the observed phase, exit code, should-exit, write count
--    and message flag as they are. It owns the two flags of the freeze
--    (Frozen_Below, In_Hook) and the per-frame snapshots and checkpoints.
--
--    First failure wins (llr_1_cmd.22). A raised chain is decided on the state
--    at its first raise (the restored snapshot), not on the state at the end
--    of the chain. Once a middleware frame has a failure recorded and calls its
--    Next, the exit code is frozen for the frame entered by that Next and for
--    everything after it (Frozen_Below), whether the failure was written before
--    or during the Next (human decision 2026-11-08, workflow/epull/plan.md, step 8).
--
--    One-shot. A frame's first Next is the only one that acts. A later call
--    from that frame, or any call after a raise, is Noop (llr_1_cmd.20).
--
--    Continuation. A middleware receives its continuation as a Token (a frame
--    and a generation). A token is live only while its frame is the running
--    frame. A token of a returned frame is not live.
--
--    Lifetime. The machine has no access value and no package variable. A run
--    owns its Machine as a local value. Every subprogram has Global => null.
--
--  External Effects: None.
--  Thread Safety:    Pure values; each run owns its Machine.
--  SPARK Status:     SPARK_Mode On throughout. Global => null throughout.

with Aclida.Defaults;
with Aclida_Cli_Config;

package Aclida.CLI.Execution_Machine
  with SPARK_Mode => On
is

   Max_Middleware : constant := Aclida_Cli_Config.Max_Middleware;
   Max_Predicates : constant := Aclida_Cli_Config.Max_Prerequisites_Per_Command;

   --  The exit code of a callback error (Aclida.Defaults.Exit_Internal).
   Callback_Exit_Code : constant Integer := Integer (Aclida.Defaults.Exit_Internal);

   subtype Middleware_Count is Natural range 0 .. Max_Middleware;
   subtype Frame_Index is Natural range 0 .. Max_Middleware + 1;
   subtype Predicate_Count is Natural range 0 .. Max_Predicates;

   --  Wraps after 2**16 returns. A run has at most Max_Middleware + 1 returns, so a
   --  wrap cannot make a dead token live again.
   type Generation is mod 2**16;

   --  Count of error writes in a run (Set_Error and Record_Failure), monotonic. The
   --  machine tests only whether it changed during a Next, so a wrap cannot matter.
   type Write_Count is mod 2**32;

   --  The phase of the observed context, as far as the sequencing reads it. Every
   --  other context phase is Phase_Other.
   type Run_Phase is
     (Phase_Other,
      Phase_Prerequisites,
      Phase_Pre_Hooks,
      Phase_Middleware,
      Phase_Handler,
      Phase_Post_Hooks,
      Phase_Completed,
      Phase_Error);

   --  What the driver reads from the context: the status the machine decides on.
   type Observed is record
      Phase            : Run_Phase := Phase_Other;
      Exit_Code        : Integer := 0;
      Should_Exit      : Boolean := False;
      Writes           : Write_Count := 0;
      --  The recorded failure text is not empty (Has_Failure is the phase Error,
      --  or this flag).
      Message_Recorded : Boolean := False;
   end record;

   --  The state the machine restores and checkpoints: the observed status, and the
   --  freeze flag of the context.
   type Snapshot is record
      Status : Observed := (others => <>);
      Frozen : Boolean := False;
   end record;

   --  The three predicates on the observed status (Aclida.CLI.Context). A failure is
   --  recorded when the phase is Error or a message was recorded.
   function Has_Error (Status : Observed) return Boolean
   is (Status.Phase = Phase_Error);

   function Has_Failure (Status : Observed) return Boolean
   is (Status.Phase = Phase_Error or else Status.Message_Recorded);

   --  The freeze of a recorded failure (Aclida.CLI.Context.Failure_Frozen).
   function Failure_Frozen (Status : Observed; Frozen : Boolean; In_Hook : Boolean) return Boolean
   is (Has_Failure (Status) and then (In_Hook or else Frozen));

   type Stop_Status is
     (Success,
      No_Handler,
      Prerequisite_Error,
      Pre_Hook_Error,
      Pre_Hook_Rejected,
      Middleware_Error,
      Handler_Error,
      Post_Hook_Error,
      Post_Hook_Rejected,
      Callback_Error);

   --  The outcome of a run. Exit_Code is 0 where the status has none (no handler,
   --  rejections, whose process code the root command decides).
   type Stop_Result is record
      Status          : Stop_Status := Success;
      Exit_Code       : Integer := 0;
      Callback_Raised : Boolean := False;
   end record;

   type Action_Kind is
     (Noop,              --  a call with nothing to do (a repeated Next, or a call after a raise)
      Chain_End,         --  the Next of a frame finds no frame left (nothing to run)
      Enter_Middleware,  --  run the middleware of frame Frame
      Run_Handler,       --  run the handler, as frame Frame
      Run_Stage,         --  start the stage chain (its entry is frame 0)
      Evaluate_Predicate,  --  evaluate the predicate at Predicate
      Run_Hooks,         --  run the hooks of point Point
      Stop);             --  the run is decided; Result is the outcome

   type Stage_Kind is
     (Stage_Pre_Chain,         --  the middleware of the pre-prerequisites stage (no handler)
      Stage_Predicates,        --  the prerequisites (predicates, in order)
      Stage_Pre_Hooks,         --  the pre-handler hooks
      Stage_Handler_Chain,     --  the middleware of the handler stage, then the handler
      Stage_Post_Hooks);       --  the post-handler hooks

   type Hook_Point is (Point_Pre_Handler, Point_Post_Handler);

   --  The outcome of a hook point, as the hook engine reports it.
   type Hook_Outcome is (Hook_Continue, Hook_Error, Hook_Callback_Raised, Hook_Rejected_After_Failure);

   type Predicate_Outcome is (Predicate_Holds, Predicate_Not_Holds, Predicate_Raised);

   type Frame_Result is (Returned, Raised);

   --  What the driver restores after a frame returns. Keep: nothing is restored.
   type Restore_Choice is (Keep, From_Snapshot, From_Checkpoint);

   type Token is record
      Frame : Frame_Index := 0;
      Gen   : Generation := 0;
   end record;

   type Action is record
      Kind      : Action_Kind := Noop;
      Frame     : Frame_Index := 0;
      Predicate : Predicate_Count := 0;
      Stage     : Stage_Kind := Stage_Pre_Chain;
      Point     : Hook_Point := Point_Pre_Handler;
      Result    : Stop_Result := (others => <>);
   end record;

   --  The actions Chain_Next can return: the one-shot Noop, Chain_End, and the two frame entries. The subtype is
   --  exact, so a case on Chain_Action_Kind is exhaustive without a catch-all (KI-048 P7b-2).
   subtype Chain_Action_Kind is Action_Kind range Noop .. Run_Handler;

   type Chain_Action is record
      Kind  : Chain_Action_Kind := Noop;
      Frame : Frame_Index := 0;
   end record;

   type Frame_Array is array (Frame_Index) of Generation;
   type Snapshot_Array is array (Frame_Index) of Snapshot;
   type Flag_Array is array (Frame_Index) of Boolean;

   type Wait_Kind is (Ready, Chain_Running, Await_Predicate, Await_Hooks, Stopped);

   type Machine is record
      --  Sequencing.
      Stage                : Stage_Kind := Stage_Pre_Chain;
      Wait                 : Wait_Kind := Stopped;
      Has_Stage_Middleware : Boolean := False;
      Pre_Count            : Middleware_Count := 0;
      Handler_Count        : Middleware_Count := 0;
      Predicate_Total      : Predicate_Count := 0;
      Predicate_Done       : Predicate_Count := 0;
      Mw_Raised            : Boolean := False;
      Mw_Status            : Stop_Status := Success;
      Mw_Exit              : Integer := 0;
      Hook_Raised          : Boolean := False;
      Had_Error            : Boolean := False;
      Result               : Stop_Result := (others => <>);

      --  The observed status of the run now, and the freeze flag of the context.
      Current : Snapshot;
      In_Hook : Boolean := False;

      --  The chain of the running stage.
      Chain_Count     : Middleware_Count := 0;
      Chain_Handler   : Boolean := False;
      Activation      : Frame_Index := 0;
      Entered         : Frame_Index := 0;
      Gens            : Frame_Array := [others => 0];
      Consumed        : Flag_Array := [others => False];
      --  Status at the entry of frame F (the state before F runs).
      Snapshots       : Snapshot_Array := [others => (others => <>)];
      --  Status after the latest Next of frame F returned (the state F restores to).
      Checkpoints     : Snapshot_Array := [others => (others => <>)];
      --  The freeze flag of the caller of frame F, restored when F returns.
      Saved_Frozen    : Flag_Array := [others => False];
      Raised          : Boolean := False;
      Raised_By       : Frame_Index := 0;
      Raised_Snapshot : Snapshot;
      Raised_Text     : Boolean := False;
   end record;

   --  Invariant of the chain of the running stage. Every frame below Entered has
   --  consumed its Next, because each was entered by its predecessor. The running
   --  frame has consumed its Next, or it is the last one entered.
   --  Ghost: contract-only (Pre/Post). The proof uses it; the executable code does not (KI-048 P7e-7, Q2).
   function Well_Formed (Run : Machine) return Boolean
   is (Run.Entered <= Run.Chain_Count + (if Run.Chain_Handler then 1 else 0)
       and then Run.Activation <= Run.Entered
       and then (for all F in Frame_Index => (if F < Run.Entered then Run.Consumed (F)))
       and then (if not Run.Consumed (Run.Activation) then Run.Entered = Run.Activation)
       and then (if Run.Raised then Run.Raised_By in 1 .. Run.Entered else Run.Raised_By = 0))
   with Ghost;

   --  Wait and stage agree: the pre-hooks stage is either awaiting its hooks or stopped, never ready. Every writer of
   --  Stage or Wait establishes it in its Post; Next and the Report procedures take it as a precondition.
   --  Ghost: contract-only (Pre/Post), as Well_Formed (KI-048 P7e-7, Q2).
   function Wait_Consistent (Run : Machine) return Boolean
   is (Run.Stage /= Stage_Pre_Hooks or else Run.Wait = Await_Hooks or else Run.Wait = Stopped)
   with Ghost;

   --  A token is live when its frame is the running frame and its generation is
   --  current. A continuation of a returned frame is not live.
   function Is_Live (Run : Machine; Continuation : Token) return Boolean
   is (Continuation.Frame = Run.Activation and then Continuation.Gen = Run.Gens (Continuation.Frame));

   --  The token of a frame that the driver is about to run (or is running).
   function Token_Of (Run : Machine; Frame : Frame_Index) return Token
   is ((Frame => Frame, Gen => Run.Gens (Frame)));

   ---------------------------------------------------------------------------
   --  Run

   --  A run starts with the observed status of the context and the counts of its
   --  stage chains. Has_Handler is False when no handler is attached: the run
   --  stops at once with No_Handler. The predicates are not counted yet: their
   --  number is given when the pre stage returns (Stage_Done).
   procedure Start
     (Run           : out Machine;
      Has_Handler   : Boolean;
      Pre_Count     : Middleware_Count;
      Handler_Count : Middleware_Count;
      Initial       : Observed)
   with
     Global => null,
     Post   =>
       Run.Pre_Count = Pre_Count
       and then Run.Handler_Count = Handler_Count
       and then Run.Predicate_Total = 0
       and then Run.Has_Stage_Middleware = (Handler_Count > 0)
       and then Run.Current.Status = Initial
       and then not Run.Current.Frozen
       and then not Run.In_Hook
       and then not Run.Raised
       and then Wait_Consistent (Run)
       and then (if Has_Handler
                 then Run.Wait = Ready and then Run.Stage = Stage_Pre_Chain
                 else Run.Wait = Stopped and then Run.Result.Status = No_Handler);

   --  Top-level sequencing. Acts only when the run is Ready. The action is the
   --  next thing the driver does. A Stop action repeats until the run is ended.
   procedure Next (Run : in out Machine; Act : out Action)
   with
     Global => null,
     Pre    =>
       (Run.Wait = Ready or else Run.Wait = Stopped)
       and then Run.Predicate_Done <= Run.Predicate_Total
       and then Wait_Consistent (Run),
     --@covers llr_1_cmd.30
     --@covers llr_1_cmd.48
     Post   =>
       Wait_Consistent (Run)
       and then (if Run'Old.Wait = Stopped then Act.Kind = Stop and then Act.Result = Run'Old.Result)
       and then (if Act.Kind = Evaluate_Predicate
                 then
                   Act.Predicate = Run'Old.Predicate_Done + 1
                   and then Run.Predicate_Done = Run'Old.Predicate_Done
                   and then Act.Predicate <= Run.Predicate_Total
                   and then Run.Wait = Await_Predicate)
       --  the action is decided by the stage and the counts of the old value alone (llr_1_cmd.48)
       and then (if Run'Old.Wait = Ready and then Run'Old.Stage = Stage_Pre_Chain
                 then Act.Kind = Run_Stage and then Act.Stage = Stage_Pre_Chain)
       and then (if Run'Old.Wait = Ready and then Run'Old.Stage = Stage_Handler_Chain
                 then Act.Kind = Run_Stage and then Act.Stage = Stage_Handler_Chain)
       and then (if Run'Old.Wait = Ready and then Run'Old.Stage = Stage_Post_Hooks
                 then Act.Kind = Run_Hooks and then Act.Point = Point_Post_Handler)
       and then (if Run'Old.Wait = Ready
                   and then Run'Old.Stage = Stage_Predicates
                   and then Run'Old.Predicate_Done < Run'Old.Predicate_Total
                 then Act.Kind = Evaluate_Predicate)
       and then (if Run'Old.Wait = Ready
                   and then Run'Old.Stage = Stage_Predicates
                   and then Run'Old.Predicate_Done = Run'Old.Predicate_Total
                 then Act.Kind = Run_Hooks and then Act.Point = Point_Pre_Handler)
       and then (if Run'Old.Wait = Ready and then Run'Old.Stage = Stage_Pre_Hooks
                 then Act.Kind = Run_Hooks and then Act.Point = Point_Pre_Handler);

   ---------------------------------------------------------------------------
   --  Predicates and hooks (reported by the driver after the user callback)

   --  Report a predicate's outcome; Observed_In is the context after it ran.
   --  Text_Present: the failure text of a rejection or raise is not empty.
   procedure Report_Predicate
     (Run : in out Machine; Outcome : Predicate_Outcome; Observed_In : Observed; Text_Present : Boolean)
   with
     Global => null,
     Pre    =>
       Run.Wait = Await_Predicate
       and then Run.Stage = Stage_Predicates
       and then Run.Predicate_Done < Run.Predicate_Total
       and then Wait_Consistent (Run),
     --@covers llr_1_cmd.30
     --@covers llr_1_cmd.31
     Post   =>
       Wait_Consistent (Run)
       and then (case Outcome is
                   when Predicate_Holds     =>
                     Run.Predicate_Done = Run.Predicate_Done'Old + 1 and then Run.Wait = Ready,
                   when Predicate_Not_Holds => Run.Wait = Stopped and then Run.Result.Status = Prerequisite_Error,
                   when Predicate_Raised    =>
                     Run.Mw_Raised and then Run.Stage = Stage_Post_Hooks and then Run.Wait = Ready);

   --  Report a hook point's outcome; Observed_In is the context after the point.
   --  The handler is requested only after every predicate reported success
   --  (ADR-0042 § 4; the sequencing property of prototype p1): the pre hooks run
   --  only when every predicate holds, and the handler stage only after the pre
   --  hooks continue.
   procedure Report_Hooks (Run : in out Machine; Outcome : Hook_Outcome; Observed_In : Observed; Text_Present : Boolean)
   with
     Global => null,
     Pre    =>
       Run.Wait = Await_Hooks
       and then (Run.Stage = Stage_Pre_Hooks or else Run.Stage = Stage_Post_Hooks)
       and then (if Run.Stage = Stage_Pre_Hooks then Run.Predicate_Done = Run.Predicate_Total)
       and then Wait_Consistent (Run),
     Post   =>
       Wait_Consistent (Run)
       and then (if Run.Stage = Stage_Handler_Chain then Run.Predicate_Done = Run.Predicate_Total);

   ---------------------------------------------------------------------------
   --  Chains (called from inside the middleware: the continuation of a frame)

   --  Stage chain start: the driver calls Chain_Next with the token of frame 0.
   --  Action is the next frame to run, or Chain_End, or Noop.
   procedure Chain_Next (Run : in out Machine; Continuation : Token; Observed_In : Observed; Act : out Chain_Action)
   with
     Global => null,
     Pre    => Run.Wait = Chain_Running and then Well_Formed (Run) and then Is_Live (Run, Continuation),
     --@covers llr_1_cmd.25
     --@covers llr_1_cmd.27
     Post   =>
       --  one-shot: a second Next, or a Next after a raise, changes nothing
       (if Run'Old.Raised or else Run'Old.Consumed (Continuation.Frame) then Act.Kind = Noop and then Run = Run'Old)
       --  progress: a middleware still to run is entered first
       and then (if not Run'Old.Raised
                   and then not Run'Old.Consumed (Continuation.Frame)
                   and then Run'Old.Entered < Run'Old.Chain_Count
                 then Act.Kind = Enter_Middleware and then Act.Frame = Run'Old.Entered + 1)
       --  then the handler, then Chain_End
       and then (if not Run'Old.Raised
                   and then not Run'Old.Consumed (Continuation.Frame)
                   and then Run'Old.Entered = Run'Old.Chain_Count
                   and then Run'Old.Chain_Handler
                 then Act.Kind = Run_Handler and then Act.Frame = Run'Old.Chain_Count + 1);

   --  The driver reports that frame Continuation.Frame returned, normally or raised.
   --  Observed_In: the context after it returned (after a normal return it is the
   --  status that is kept). Text_Present: the raise message is not empty (a raise).
   procedure Frame_Returned
     (Run          : in out Machine;
      Child        : Token;
      Result       : Frame_Result;
      Observed_In  : Observed;
      Text_Present : Boolean;
      Restore      : out Restore_Choice)
   with
     Global => null,
     Pre    =>
       Run.Wait = Chain_Running and then Well_Formed (Run) and then Child.Frame >= 1 and then Is_Live (Run, Child),
     --@covers llr_1_cmd.28
     Post   =>
       Run.Activation = Child.Frame - 1
       and then Run.Gens (Child.Frame) = Run'Old.Gens (Child.Frame) + 1
       and then (Result = Returned) = (Restore = Keep)
       and then Run.Raised = (Run'Old.Raised or else Result = Raised)
       and then (if Run'Old.Raised then Run.Raised_By = Run'Old.Raised_By)
       and then (if Result = Raised and then not Run'Old.Raised then Run.Raised_By = Child.Frame);

   --  The driver reports the end of the chain (after the stage entry, frame 0,
   --  returned). The run moves on: to the predicates, the post hooks, or it stops.
   --  Predicate_Total is the number of prerequisites of the command the run has
   --  when the pre stage returns (after any middleware that replaced the command).
   --  The predicates count from it; the other stages do not use it.
   procedure Stage_Done (Run : in out Machine; Observed_In : Observed; Predicate_Total : Predicate_Count)
   with
     Global => null,
     Pre    => Run.Wait = Chain_Running and then Well_Formed (Run) and then Run.Activation = 0,
     Post   =>
       Wait_Consistent (Run)
       and then (Run.Wait = Ready or else Run.Wait = Stopped)
       and then (if Run'Old.Stage = Stage_Pre_Chain and then Run.Wait = Ready
                 then Run.Stage = Stage_Predicates and then Run.Predicate_Total = Predicate_Total)
       and then (if Run'Old.Stage /= Stage_Pre_Chain or else Run.Wait = Stopped
                 then Run.Predicate_Total = Run'Old.Predicate_Total);

   ---------------------------------------------------------------------------
   --  Queries for the driver

   --  The freeze flag the context must hold before user code runs.
   function Context_Frozen (Run : Machine) return Boolean
   is (Run.Current.Frozen);

   function Context_In_Hook (Run : Machine) return Boolean
   is (Run.In_Hook);

end Aclida.CLI.Execution_Machine;
