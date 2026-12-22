-------------------------------------------------------------------------------
--  Aclida.CLI.Execution_Machine - The proved core of one command execution (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Execution_Machine
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Status rules (Aclida.CLI.Context and Aclida.CLI.Execution, first failure wins)

   --  The status and exit code of a raised outcome, decided on the state at the
   --  raise (Raised_Callback_Result): an error the run already carries, a non-zero
   --  exit code it already carries, or the internal callback error.
   function Raised_Outcome (Status : Observed) return Stop_Status
   is (if Has_Error (Status) then Middleware_Error elsif Status.Exit_Code /= 0 then Success else Callback_Error);

   function Raised_Exit (Status : Observed) return Integer
   is (if Has_Error (Status) or else Status.Exit_Code /= 0 then Status.Exit_Code else Callback_Exit_Code);

   --  Set_Error (Aclida.CLI.Context): a failure already recorded keeps its exit code
   --  and gets the text appended; otherwise the exit code becomes 1 unless set.
   procedure Apply_Set_Error (Status : in out Observed; Text_Present : Boolean)
   with
     Global => null,
     Post   =>
       Status.Phase = Phase_Error
       and then Status.Should_Exit
       and then Status.Writes = Status.Writes'Old + 1
       and then (if Has_Failure (Status'Old) then Status.Exit_Code = Status'Old.Exit_Code)
   is
   begin
      Status.Writes := Status.Writes + 1;
      if Has_Failure (Status) then
         Status.Message_Recorded := Status.Message_Recorded or else Text_Present;
      else
         Status.Message_Recorded := Text_Present;
         if Status.Exit_Code = 0 then
            Status.Exit_Code := 1;
         end if;
      end if;
      Status.Phase := Phase_Error;
      Status.Should_Exit := True;
   end Apply_Set_Error;

   --  Record_Failure (Aclida.CLI.Context): a failure already recorded keeps its exit
   --  code; otherwise the given exit code is recorded.
   procedure Apply_Record_Failure (Status : in out Observed; Text_Present : Boolean; Exit_Code : Integer)
   with
     Global => null,
     Pre    => not Has_Error (Status) and then Status.Exit_Code = 0,
     Post   =>
       Status.Phase = Phase_Error
       and then Status.Should_Exit
       and then Status.Writes = Status.Writes'Old + 1
       and then (if Has_Failure (Status'Old)
                 then Status.Exit_Code = Status'Old.Exit_Code
                 else Status.Exit_Code = Exit_Code)
   is
   begin
      Status.Writes := Status.Writes + 1;
      if Has_Failure (Status) then
         --  Without Has_Error (Pre), Has_Failure is the recorded text flag: it is set.
         Status.Message_Recorded := True;
      else
         Status.Message_Recorded := Text_Present;
         Status.Exit_Code := Exit_Code;
      end if;
      Status.Phase := Phase_Error;
      Status.Should_Exit := True;
   end Apply_Record_Failure;

   --  Record_Raised_Outcome (Aclida.CLI.Execution): a callback error is recorded
   --  as a failure with exit code 3; a success that carries a raise is recorded as
   --  an error; a middleware error is already recorded.
   procedure Record_Raised (Status : in out Observed; Outcome : Stop_Status; Text_Present : Boolean)
   with
     Global => null,
     Pre    => (if Outcome = Callback_Error then not Has_Error (Status) and then Status.Exit_Code = 0),
     Post   =>
       (if Outcome = Callback_Error or else Outcome = Success
        then Status.Phase = Phase_Error and then Status.Should_Exit
        else Status = Status'Old)
   is
   begin
      if Outcome = Callback_Error then
         Apply_Record_Failure (Status, Text_Present, Callback_Exit_Code);
      elsif Outcome = Success then
         Apply_Set_Error (Status, Text_Present);
      end if;
   end Record_Raised;

   ---------------------------------------------------------------------------
   --  Helpers on the run

   --  A phase transition never erases a recorded failure (Aclida.CLI.Context.Set_Phase, fix on main b6861651,
   --  first failure wins): while a failure is recorded the phase stays Phase_Error.
   procedure Set_Phase (Status : in out Observed; Phase : Run_Phase)
   with Global => null, Post => Status.Phase = (if Has_Failure (Status'Old) then Phase_Error else Phase)
   is
   begin
      if Has_Failure (Status) then
         Status.Phase := Phase_Error;
      else
         Status.Phase := Phase;
      end if;
   end Set_Phase;

   procedure Stop (Run : in out Machine; Status : Stop_Status; Exit_Code : Integer; Callback_Raised : Boolean)
   with
     Global => null,
     Post   =>
       Run.Wait = Stopped
       and then Wait_Consistent (Run)
       and then Run.Result = (Status => Status, Exit_Code => Exit_Code, Callback_Raised => Callback_Raised)
       and then Run.Stage = Run'Old.Stage
       and then Run.Predicate_Done = Run'Old.Predicate_Done
       and then Run.Predicate_Total = Run'Old.Predicate_Total
   is
   begin
      Run.Wait := Stopped;
      Run.Result := (Status => Status, Exit_Code => Exit_Code, Callback_Raised => Callback_Raised);
   end Stop;

   --  The chain of a stage: its middleware count and whether it ends in the handler.
   procedure Setup_Chain (Run : in out Machine; Stage : Stage_Kind)
   with
     Global => null,
     Pre    => Stage = Stage_Pre_Chain or else Stage = Stage_Handler_Chain,
     Post   =>
       Run.Wait = Chain_Running
       and then Wait_Consistent (Run)
       and then Well_Formed (Run)
       and then Run.Chain_Handler = (Stage = Stage_Handler_Chain)
       and then Run.Activation = 0
       and then Run.Entered = 0
       and then not Run.Raised
       and then Run.Stage = Stage
   is
   begin
      Run.Stage := Stage;
      Run.Chain_Handler := Stage = Stage_Handler_Chain;
      Run.Chain_Count := (if Stage = Stage_Handler_Chain then Run.Handler_Count else Run.Pre_Count);
      Run.Activation := 0;
      Run.Entered := 0;
      Run.Consumed := [others => False];
      Run.Raised := False;
      Run.Raised_By := 0;
      Run.Raised_Text := False;
      Run.Wait := Chain_Running;
   end Setup_Chain;

   --  The hooks of a point are run: the freeze of the context holds while they run.
   procedure Emit_Hooks (Run : in out Machine; Point : Hook_Point; Act : out Action)
   with
     Global => null,
     Post   =>
       Run.Wait = Await_Hooks
       and then Wait_Consistent (Run)
       and then Run.In_Hook
       and then Act.Kind = Run_Hooks
       and then Act.Point = Point
   is
   begin
      Run.Wait := Await_Hooks;
      Run.In_Hook := True;
      if Point = Point_Post_Handler then
         Run.Had_Error := Has_Failure (Run.Current.Status);
         Run.Hook_Raised := False;
      end if;
      Act := (Kind => Run_Hooks, Point => Point, others => <>);
   end Emit_Hooks;

   ---------------------------------------------------------------------------
   --  Run

   procedure Start
     (Run           : out Machine;
      Has_Handler   : Boolean;
      Pre_Count     : Middleware_Count;
      Handler_Count : Middleware_Count;
      Initial       : Observed) is
   begin
      Run :=
        (Stage                => Stage_Pre_Chain,
         Wait                 => (if Has_Handler then Ready else Stopped),
         Has_Stage_Middleware => Handler_Count > 0,
         Pre_Count            => Pre_Count,
         Handler_Count        => Handler_Count,
         Predicate_Total      => 0,
         Predicate_Done       => 0,
         Mw_Raised            => False,
         Mw_Status            => Success,
         Mw_Exit              => 0,
         Hook_Raised          => False,
         Had_Error            => False,
         Result               =>
           (Status => (if Has_Handler then Success else No_Handler), Exit_Code => 0, Callback_Raised => False),
         Current              => (Status => Initial, Frozen => False),
         In_Hook              => False,
         Chain_Count          => 0,
         Chain_Handler        => False,
         Activation           => 0,
         Entered              => 0,
         Gens                 => [others => 0],
         Consumed             => [others => False],
         Snapshots            => [others => (others => <>)],
         Checkpoints          => [others => (others => <>)],
         Saved_Frozen         => [others => False],
         Raised               => False,
         Raised_By            => 0,
         Raised_Snapshot      => (others => <>),
         Raised_Text          => False);
   end Start;

   --  The hook point of each hook stage, as a constant table: the merged arm of Next has no decision of its own. Only
   --  the two hook stages are ever looked up; the entries of the other stages are never read.
   Hook_Point_Of : constant array (Stage_Kind) of Hook_Point :=
     [Stage_Pre_Hooks => Point_Pre_Handler, Stage_Post_Hooks => Point_Post_Handler, others => Point_Pre_Handler];

   procedure Next (Run : in out Machine; Act : out Action) is
   begin
      if Run.Wait = Stopped then
         Act := (Kind => Stop, Result => Run.Result, others => <>);
         return;
      end if;

      case Run.Stage is
         when Stage_Pre_Chain                    =>
            Setup_Chain (Run, Stage_Pre_Chain);
            Act := (Kind => Run_Stage, Stage => Stage_Pre_Chain, others => <>);

         when Stage_Predicates                   =>
            if Run.Predicate_Done < Run.Predicate_Total then
               Run.Wait := Await_Predicate;
               Act := (Kind => Evaluate_Predicate, Predicate => Run.Predicate_Done + 1, others => <>);
            else
               --  Every predicate holds (prerequisites satisfied): the pre hooks run.
               Run.Stage := Stage_Pre_Hooks;
               Set_Phase (Run.Current.Status, Phase_Pre_Hooks);
               Emit_Hooks (Run, Point_Pre_Handler, Act);
            end if;

         when Stage_Pre_Hooks | Stage_Post_Hooks =>
            Emit_Hooks (Run, Hook_Point_Of (Run.Stage), Act);

         when Stage_Handler_Chain                =>
            Setup_Chain (Run, Stage_Handler_Chain);
            Act := (Kind => Run_Stage, Stage => Stage_Handler_Chain, others => <>);
      end case;
   end Next;

   procedure Report_Predicate
     (Run : in out Machine; Outcome : Predicate_Outcome; Observed_In : Observed; Text_Present : Boolean)
   is
      Mw_Status_Of : Stop_Status;
      Mw_Exit_Of   : Integer;
   begin
      Run.Current.Status := Observed_In;

      case Outcome is
         when Predicate_Holds     =>
            Run.Predicate_Done := Run.Predicate_Done + 1;
            Run.Wait := Ready;

         when Predicate_Not_Holds =>
            --  A rejected prerequisite is a failure (Set_Error), and the run stops
            --  before the pre hooks.
            Apply_Set_Error (Run.Current.Status, Text_Present);
            Stop (Run, Prerequisite_Error, Run.Current.Status.Exit_Code, False);

         when Predicate_Raised    =>
            --  A raising predicate: the handler does not run; the post hooks do.
            Mw_Status_Of := Raised_Outcome (Run.Current.Status);
            Mw_Exit_Of := Raised_Exit (Run.Current.Status);
            Run.Mw_Raised := True;
            Run.Mw_Status := Mw_Status_Of;
            Run.Mw_Exit := Mw_Exit_Of;
            Record_Raised (Run.Current.Status, Mw_Status_Of, Text_Present);
            Run.Stage := Stage_Post_Hooks;
            Run.Wait := Ready;
      end case;
   end Report_Predicate;

   procedure Report_Hooks (Run : in out Machine; Outcome : Hook_Outcome; Observed_In : Observed; Text_Present : Boolean)
   is
      Raised_Status_Of : Stop_Status;
      Raised_Exit_Of   : Integer;
   begin
      Run.Current.Status := Observed_In;
      Run.In_Hook := False;

      if Run.Stage = Stage_Pre_Hooks then
         case Outcome is
            when Hook_Rejected_After_Failure =>
               Stop (Run, Pre_Hook_Error, Run.Current.Status.Exit_Code, False);

            when Hook_Error                  =>
               Stop (Run, Pre_Hook_Rejected, 0, False);

            when Hook_Callback_Raised        =>
               Raised_Status_Of := Raised_Outcome (Run.Current.Status);
               Raised_Exit_Of := Raised_Exit (Run.Current.Status);
               Record_Raised (Run.Current.Status, Raised_Status_Of, Text_Present);
               Stop (Run, Raised_Status_Of, Raised_Exit_Of, True);

            when Hook_Continue               =>
               if Has_Failure (Run.Current.Status) then
                  Stop (Run, Pre_Hook_Error, Run.Current.Status.Exit_Code, False);
               elsif Run.Current.Status.Should_Exit then
                  Set_Phase (Run.Current.Status, Phase_Completed);
                  Stop (Run, Success, Run.Current.Status.Exit_Code, False);
               else
                  Run.Stage := Stage_Handler_Chain;
                  Run.Wait := Ready;
               end if;
         end case;

      else
         --  Post hooks. Had_Error was read when the point started.
         if (Outcome = Hook_Error or else Outcome = Hook_Rejected_After_Failure) and then Run.Mw_Raised then
            Stop (Run, Run.Mw_Status, Run.Mw_Exit, True);

         elsif Outcome = Hook_Rejected_After_Failure then
            if Run.Had_Error then
               Stop
                 (Run,
                  (if Run.Has_Stage_Middleware then Middleware_Error else Handler_Error),
                  Run.Current.Status.Exit_Code,
                  False);
            else
               Stop (Run, Post_Hook_Error, Run.Current.Status.Exit_Code, False);
            end if;

         elsif Outcome = Hook_Error then
            Stop (Run, Post_Hook_Rejected, 0, False);

         else
            if Outcome = Hook_Callback_Raised then
               Run.Hook_Raised := True;
               if not Run.Mw_Raised and then not Run.Had_Error then
                  --  A raising post hook on a clean run is the internal error.
                  Raised_Status_Of := Raised_Outcome (Run.Current.Status);
                  if Raised_Status_Of = Callback_Error then
                     Record_Raised (Run.Current.Status, Raised_Status_Of, Text_Present);
                     Stop (Run, Callback_Error, Callback_Exit_Code, True);
                     return;
                  end if;
               end if;
            end if;

            if Run.Mw_Raised then
               Stop (Run, Run.Mw_Status, Run.Mw_Exit, True);

            elsif Has_Failure (Run.Current.Status) and then not Run.Had_Error then
               Stop (Run, Post_Hook_Error, Run.Current.Status.Exit_Code, Run.Hook_Raised);

            else
               Set_Phase (Run.Current.Status, Phase_Post_Hooks);
               if Run.Had_Error then
                  Stop
                    (Run,
                     (if Run.Has_Stage_Middleware then Middleware_Error else Handler_Error),
                     Run.Current.Status.Exit_Code,
                     Run.Hook_Raised);
                  --  Entering the post-hook phase cleared the error phase; the
                  --  recorded failure is restored, so the finalizers observe it.
                  Run.Current.Status.Phase := Phase_Error;
               else
                  Set_Phase (Run.Current.Status, Phase_Completed);
                  Stop (Run, Success, Run.Current.Status.Exit_Code, Run.Hook_Raised);
               end if;
            end if;
         end if;
      end if;
   end Report_Hooks;

   ---------------------------------------------------------------------------
   --  Chains

   --  The freeze of the exit code (strict first failure wins, human decision 2026-11-08, plan step 8): the caller is a
   --  middleware frame and a failure is recorded when its Next is called or returns. The frame entered by that Next,
   --  and everything after it, keep the recorded failure's exit code.
   function Freeze_Due (Run : Machine; Caller : Frame_Index) return Boolean
   is (Caller > 0 and then Has_Failure (Run.Current.Status));

   procedure Chain_Next (Run : in out Machine; Continuation : Token; Observed_In : Observed; Act : out Chain_Action) is
      Caller : constant Frame_Index := Continuation.Frame;
   begin
      Act := (Kind => Noop, Frame => 0);

      --  One-shot: a second Next from the frame, or a Next after a raise, changes nothing.
      if Run.Raised or else Run.Consumed (Caller) then
         return;
      end if;

      Run.Current.Status := Observed_In;
      Run.Consumed (Caller) := True;
      if Freeze_Due (Run, Caller) then
         Run.Current.Frozen := True;
      end if;

      if Run.Entered < Run.Chain_Count then
         Run.Entered := Run.Entered + 1;
         Run.Activation := Run.Entered;
         --  Set_Phase (Middleware) runs before the frame; its snapshot is taken then.
         Set_Phase (Run.Current.Status, Phase_Middleware);
         Run.Snapshots (Run.Entered) := Run.Current;
         Run.Saved_Frozen (Run.Entered) := Run.Current.Frozen;
         Act := (Kind => Enter_Middleware, Frame => Run.Entered);

      elsif Run.Chain_Handler and then Run.Entered = Run.Chain_Count then
         Run.Entered := Run.Chain_Count + 1;
         Run.Activation := Run.Entered;
         Set_Phase (Run.Current.Status, Phase_Handler);
         Run.Snapshots (Run.Entered) := Run.Current;
         Act := (Kind => Run_Handler, Frame => Run.Entered);

      else
         --  Nothing left: this Next ends here, and its checkpoint is the status now.
         Run.Checkpoints (Caller) := Run.Current;
         if Freeze_Due (Run, Caller) then
            Run.Current.Frozen := True;
         end if;
         Act := (Kind => Chain_End, Frame => 0);
      end if;
   end Chain_Next;

   procedure Frame_Returned
     (Run          : in out Machine;
      Child        : Token;
      Result       : Frame_Result;
      Observed_In  : Observed;
      Text_Present : Boolean;
      Restore      : out Restore_Choice)
   is
      Caller : constant Frame_Index := Child.Frame - 1;
   begin
      Run.Gens (Child.Frame) := Run.Gens (Child.Frame) + 1;
      Run.Activation := Caller;

      if Result = Returned then
         Restore := Keep;
         Run.Current.Status := Observed_In;
      else
         --  A frame that called Next restores its checkpoint; a frame that did not
         --  restores its entry snapshot (Run_Middleware, Run_Handler).
         if Run.Consumed (Child.Frame) then
            Restore := From_Checkpoint;
            Run.Current := Run.Checkpoints (Child.Frame);
         else
            Restore := From_Snapshot;
            Run.Current := Run.Snapshots (Child.Frame);
         end if;
      end if;

      --  A middleware frame gets back the freeze flag it entered with. The handler
      --  has none to restore.
      if Child.Frame <= Run.Chain_Count then
         Run.Current.Frozen := Run.Saved_Frozen (Child.Frame);
      end if;

      if Result = Raised then
         if not Run.Raised then
            Run.Raised_By := Child.Frame;
            Run.Raised_Snapshot := Run.Current;
            Run.Raised_Text := Text_Present;
         end if;
         Run.Raised := True;
      end if;

      --  The Next of the caller returns now: its checkpoint, then its freeze.
      Run.Checkpoints (Caller) := Run.Current;
      if Freeze_Due (Run, Caller) then
         Run.Current.Frozen := True;
      end if;
   end Frame_Returned;

   procedure Stage_Done (Run : in out Machine; Observed_In : Observed; Predicate_Total : Predicate_Count) is
      Status_Of : Stop_Status;
      Exit_Of   : Integer;
   begin
      Run.Current.Status := Observed_In;

      if Run.Stage = Stage_Pre_Chain then
         if Run.Raised then
            --  A raised pre stage ends the run: the outcome is decided on the state at the raise.
            Status_Of := Raised_Outcome (Run.Raised_Snapshot.Status);
            Exit_Of := Raised_Exit (Run.Raised_Snapshot.Status);
            Run.Current := Run.Raised_Snapshot;
            Record_Raised (Run.Current.Status, Status_Of, Run.Raised_Text);
            Stop (Run, Status_Of, Exit_Of, True);

         elsif Has_Failure (Run.Current.Status) then
            Stop (Run, Middleware_Error, Run.Current.Status.Exit_Code, False);

         elsif Run.Current.Status.Should_Exit then
            Set_Phase (Run.Current.Status, Phase_Completed);
            Stop (Run, Success, Run.Current.Status.Exit_Code, False);

         else
            --  The prerequisites start (Set_Phase Prerequisites), with the count the pre stage returned.
            Run.Stage := Stage_Predicates;
            Run.Predicate_Total := Predicate_Total;
            Set_Phase (Run.Current.Status, Phase_Prerequisites);
            Run.Wait := Ready;
         end if;

      else
         --  Handler stage: a raise makes the run a middleware (or handler) error;
         --  the post hooks run after it.
         if Run.Raised then
            Status_Of := Raised_Outcome (Run.Raised_Snapshot.Status);
            Exit_Of := Raised_Exit (Run.Raised_Snapshot.Status);
            Run.Mw_Raised := True;
            Run.Mw_Status := Status_Of;
            Run.Mw_Exit := Exit_Of;
            Run.Current := Run.Raised_Snapshot;
            Record_Raised (Run.Current.Status, Status_Of, Run.Raised_Text);
         end if;
         Run.Stage := Stage_Post_Hooks;
         Run.Wait := Ready;
      end if;
   end Stage_Done;

end Aclida.CLI.Execution_Machine;
