-------------------------------------------------------------------------------
--  S1_Machine - Middleware chain run as a sans-IO state machine (ADR-0042 S1)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Machine
--
--  Purpose: The proved core of one middleware chain run (spike S1, shape (a)).
--  The core never calls user code. Next_Action says what the driver must do
--  next (enter a middleware, run the handler, or nothing); Frame_Returned and
--  Hook_Done record what the driver reports back; Status gives the outcome.
--  The Off driver S1_Driver is the only caller of middleware, handler and
--  hooks (boundary B-CB-2).
--
--  Design Notes:
--    Frames. Frame 0 is the stage entry. Frames 1 .. Count are the middleware
--    in registration order. Frame Count + 1 is the handler, when there is one.
--    Each frame has a token (frame, generation). The running frame calls
--    Next_Action with its token. Frame_Returned bumps the generation of the
--    frame that returned, so that frame's token is dead from then on.
--
--    One-shot. A frame's first Next_Action consumes it. Any later call from
--    that frame, and any call after a raise, is a Noop (llr_1_cmd.20).
--
--    First failure wins. Status is set by the first failure. A raise on a
--    clean outcome becomes Callback_Error; a raise on a failed outcome keeps
--    that failure. After the first raise, Status is frozen: later normal
--    returns of enclosing frames do not change it (an open point, see the
--    study document).
--
--    Re-entry. The Off driver implements Proceed by calling Next_Action,
--    executing the action, and calling Frame_Returned. The re-entry of the
--    rest of the chain is the driver's recursion, not core state.
--
--  External Effects: None.
--  Thread Safety:    Pure values; each run owns its Machine (no package state).
--  SPARK Status:     Analysed at --level=2; Global => null throughout.

package S1_Machine
  with SPARK_Mode => On
is

   Max_Middleware : constant := 6;

   subtype Middleware_Count is Natural range 0 .. Max_Middleware;
   subtype Frame_Index is Natural range 0 .. Max_Middleware + 1;

   --  Wraps after 65 536 returns. A run has at most Max_Middleware + 1
   --  returns, so a wrap cannot make a dead token live again.
   type Generation is mod 2 ** 16;

   --  Clean < Nonzero_Exit < Error: the observed outcome of the run context.
   --  Callback_Error is set only by the core, when a raise meets a clean outcome.
   type Outcome is (Clean, Nonzero_Exit, Error, Callback_Error);
   subtype Observed_Outcome is Outcome range Clean .. Error;

   type Action_Kind is (Noop, Enter_Middleware, Run_Handler);
   type Frame_Result is (Returned, Raised);
   type Restore_Choice is (Keep, From_Snapshot, From_Checkpoint);
   type Hook_Result is (Hook_Ok, Hook_Rejected, Hook_Raised);

   type Token is record
      Frame : Frame_Index := 0;
      Gen   : Generation := 0;
   end record;

   type Action is record
      Kind : Action_Kind := Noop;
      Tok  : Token;
   end record;

   type Generation_Array is array (Frame_Index) of Generation;
   type Outcome_Array is array (Frame_Index) of Outcome;
   type Flag_Array is array (Frame_Index) of Boolean;

   type Machine is record
      Count       : Middleware_Count := 0;
      Has_Handler : Boolean := False;
      --  Highest frame entered so far (a middleware, or the handler).
      Entered     : Frame_Index := 0;
      --  The frame that is running now.
      Activation  : Frame_Index := 0;
      Gens        : Generation_Array := [others => 0];
      --  Consumed (F): frame F has called Next (its first call).
      Consumed    : Flag_Array := [others => False];
      --  Outcome before frame F ran, and outcome after F's latest Next returned.
      Snapshot    : Outcome_Array := [others => Clean];
      Checkpoint  : Outcome_Array := [others => Clean];
      Raised      : Boolean := False;
      Raised_By   : Frame_Index := 0;
      Status      : Outcome := Clean;
   end record;

   --  Invariant of a run. Frames below Entered have all consumed their Next,
   --  because each was entered by its predecessor. The running frame is
   --  either consumed or the last one entered.
   function Well_Formed (M : Machine) return Boolean
   is (M.Entered <= M.Count + (if M.Has_Handler then 1 else 0)
       and then M.Activation <= M.Entered
       and then (for all F in Frame_Index => (if F < M.Entered then M.Consumed (F)))
       and then (if not M.Consumed (M.Activation) then M.Entered = M.Activation)
       and then (if M.Raised then M.Raised_By in 1 .. M.Entered else M.Raised_By = 0));

   --  A token is live when its frame is the running frame and its generation
   --  is current. A stale (escaped) continuation fails this test.
   function Is_Live (M : Machine; Tok : Token) return Boolean
   is (Tok.Frame = M.Activation and then Tok.Gen = M.Gens (Tok.Frame));

   --  Restore decision of a raised frame, as the core computes it.
   function Restore_For (M : Machine; Frame : Frame_Index) return Restore_Choice
   is (if M.Consumed (Frame) then From_Checkpoint else From_Snapshot);

   function Restored_Status (M : Machine; Frame : Frame_Index) return Outcome
   is (if M.Consumed (Frame) then M.Checkpoint (Frame) else M.Snapshot (Frame));

   procedure Start (M : out Machine; Count : Middleware_Count; Has_Handler : Boolean; First : out Token)
   with
     Global => null,
     Post   =>
       Well_Formed (M)
       and then M.Count = Count
       and then M.Has_Handler = Has_Handler
       and then First.Frame = 0
       and then Is_Live (M, First);

   --  The running frame asks for its Next. Returns the action the driver must
   --  run; Noop when the call is a second call, follows a raise, or finds no
   --  frame left. Whatever the answer, the frame is consumed (unless raised).
   procedure Next_Action (M : in out Machine; Tok : Token; Act : out Action)
   with
     Global => null,
     Pre    => Well_Formed (M) and then Is_Live (M, Tok),
     Post   =>
       Well_Formed (M)
       --  one-shot: a second call, or a call after a raise, changes nothing
       and then (if M'Old.Raised or else M'Old.Consumed (Tok.Frame)
                 then Act.Kind = Noop and then M = M'Old)
       and then (if not M'Old.Raised then M.Consumed (Tok.Frame))
       --  registration order: the next frame, and only the next frame
       and then (if Act.Kind = Enter_Middleware
                 then Act.Tok.Frame = M'Old.Entered + 1
                      and then Act.Tok.Frame <= M'Old.Count
                      and then M.Entered = Act.Tok.Frame
                      and then M.Activation = Act.Tok.Frame
                      and then M.Snapshot (Act.Tok.Frame) = M'Old.Status
                      and then Is_Live (M, Act.Tok))
       and then (if Act.Kind = Run_Handler
                 then M'Old.Has_Handler
                      and then M'Old.Entered = M'Old.Count
                      and then Act.Tok.Frame = M'Old.Count + 1
                      and then M.Entered = Act.Tok.Frame
                      and then M.Activation = Act.Tok.Frame
                      and then M.Snapshot (Act.Tok.Frame) = M'Old.Status
                      and then Is_Live (M, Act.Tok));

   --  The driver reports that the frame it ran returned, normally or raised.
   --  Observed is the outcome of the run context after a normal return. Restore
   --  says which saved context the driver must put back.
   --
   --  Post: the token is dead (stale continuations are rejected); the caller
   --  is the running frame again (LIFO: only the innermost frame returns);
   --  the caller's checkpoint is the status now.
   procedure Frame_Returned
     (M        : in out Machine;
      Tok      : Token;
      Result   : Frame_Result;
      Observed : Observed_Outcome;
      Restore  : out Restore_Choice)
   with
     Global => null,
     Pre    => Well_Formed (M) and then Is_Live (M, Tok) and then Tok.Frame >= 1,
     Post   =>
       Well_Formed (M)
       and then not Is_Live (M, Tok)
       and then M.Activation = Tok.Frame - 1
       and then M.Checkpoint (Tok.Frame - 1) = M.Status
       and then Restore = (if Result = Returned then Keep else Restore_For (M'Old, Tok.Frame))
       and then M.Raised = (M'Old.Raised or else Result = Raised)
       and then M.Raised_By = (if M'Old.Raised then M'Old.Raised_By
                               elsif Result = Raised then Tok.Frame
                               else 0)
       --  first failure wins: a frozen status stays; otherwise the new one
       and then (if M'Old.Raised then M.Status = M'Old.Status
                 elsif Result = Returned then M.Status = Observed
                 elsif Restored_Status (M'Old, Tok.Frame) = Clean then M.Status = Callback_Error
                 else M.Status = Restored_Status (M'Old, Tok.Frame));

   --  The driver reports the post-handler hook. A rejection or a raise sets
   --  the status only when the run is still clean (first failure wins).
   procedure Hook_Done (M : in out Machine; Result : Hook_Result)
   with
     Global => null,
     Pre    => Well_Formed (M),
     Post   =>
       Well_Formed (M)
       and then M.Raised = M'Old.Raised
       and then M.Raised_By = M'Old.Raised_By
       and then (if M'Old.Status /= Clean or else Result = Hook_Ok then M.Status = M'Old.Status)
       and then (if M'Old.Status = Clean and then Result = Hook_Rejected then M.Status = Error)
       and then (if M'Old.Status = Clean and then Result = Hook_Raised then M.Status = Callback_Error);

end S1_Machine;
