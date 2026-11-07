-------------------------------------------------------------------------------
--  S1_Machine - Middleware chain run as a sans-IO state machine (ADR-0042 S1)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Machine
--
--  Purpose: The proved core of one middleware chain run (spike S1, shape (a)).
--  The core never calls user code. Next_Action says what the driver must run
--  next, Frame_Returned and Stage_Done record what the driver observed, and
--  Chain_Kind_Of classifies the outcome of a raised chain from the state the
--  chain left. The Off driver S1_Engine is the only caller of middleware,
--  handler and hook code (boundary B-CB-2).
--
--  Design Notes:
--    Frames. Frame 0 is the stage entry. Frames 1 .. Count are the middleware
--    in registration order. Frame Count + 1 is the handler, when there is one.
--    Each frame has a token (frame, generation). The running frame calls
--    Next_Action with its token; Frame_Returned kills the token of the frame
--    that returned.
--
--    Observed outcome. The core tracks the outcome of the run context as a
--    summary (Clean, Nonzero_Exit, Error). There is no status freeze: the
--    summary follows the context, outer effects after an inner raise
--    included (main: Execute_Command reads the state after the chain returns,
--    execution.adb). The summary is what the driver must match.
--
--    One-shot. A frame's first Next_Action consumes it. Later calls from that
--    frame, and any call after a raise, are Noop (llr_1_cmd.20).
--
--    Lifetime. The core holds no access value and no package state. The
--    driver resolves continuations against its own run table and checks the
--    token before using it (see S1_Engine).
--
--  External Effects: None.
--  Thread Safety:    Pure values; each run owns its Machine.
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

   --  The observed summary of the run context: Error when the error phase is
   --  set (Has_Error), Nonzero_Exit when only the exit code is non-zero.
   type Observed_Outcome is (Clean, Nonzero_Exit, Error);

   --  What a raised chain becomes (main: Raised_Callback_Result, execution.adb):
   --  an error the run already carries, a non-zero exit code it already carries,
   --  or the internal callback error (exit 3) on a clean run.
   type Chain_Kind is (Not_Raised, Keep_Error, Keep_Exit_Code, Callback_Error);

   type Action_Kind is (Noop, Chain_End, Enter_Middleware, Run_Handler);
   type Frame_Result is (Returned, Raised);
   type Restore_Choice is (Keep, From_Snapshot, From_Checkpoint);

   type Token is record
      Frame : Frame_Index := 0;
      Gen   : Generation := 0;
   end record;

   type Action is record
      Kind : Action_Kind := Noop;
      Tok  : Token;
   end record;

   type Generation_Array is array (Frame_Index) of Generation;
   type Observed_Array is array (Frame_Index) of Observed_Outcome;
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
      --  Observed summary before frame F ran, and after F's latest Proceed.
      Snapshot    : Observed_Array := [others => Clean];
      Checkpoint  : Observed_Array := [others => Clean];
      --  The observed summary of the run context now.
      Observed    : Observed_Outcome := Clean;
      Raised      : Boolean := False;
      Raised_By   : Frame_Index := 0;
   end record;

   --  Invariant of a run. Every frame below Entered has consumed its Next,
   --  because each was entered by its predecessor. The running frame is either
   --  consumed or the last one entered.
   function Well_Formed (M : Machine) return Boolean
   is (M.Entered <= M.Count + (if M.Has_Handler then 1 else 0)
       and then M.Activation <= M.Entered
       and then (for all F in Frame_Index => (if F < M.Entered then M.Consumed (F)))
       and then (if not M.Consumed (M.Activation) then M.Entered = M.Activation)
       and then (if M.Raised then M.Raised_By in 1 .. M.Entered else M.Raised_By = 0));

   --  A token is live when its frame is the running frame and its generation is
   --  current. A stale continuation fails this test.
   function Is_Live (M : Machine; Tok : Token) return Boolean
   is (Tok.Frame = M.Activation and then Tok.Gen = M.Gens (Tok.Frame));

   function Restore_For (M : Machine; Frame : Frame_Index) return Restore_Choice
   is (if M.Consumed (Frame) then From_Checkpoint else From_Snapshot);

   function Restored_Observed (M : Machine; Frame : Frame_Index) return Observed_Outcome
   is (if M.Consumed (Frame) then M.Checkpoint (Frame) else M.Snapshot (Frame));

   --  The outcome of a chain, from the raised flag and the state it left.
   function Chain_Kind_Of (Raised : Boolean; Observed : Observed_Outcome) return Chain_Kind
   is (if not Raised then Not_Raised
       elsif Observed = Error then Keep_Error
       elsif Observed = Nonzero_Exit then Keep_Exit_Code
       else Callback_Error);

   procedure Start
     (M : out Machine; Count : Middleware_Count; Has_Handler : Boolean; Initial : Observed_Outcome; First : out Token)
   with
     Global => null,
     Post   =>
       Well_Formed (M)
       and then M.Count = Count
       and then M.Has_Handler = Has_Handler
       and then M.Observed = Initial
       and then not M.Raised
       and then First.Frame = 0
       and then Is_Live (M, First);

   --  The running frame asks for its Next. Progress: when a middleware or the
   --  handler is still available and the call is live, that action is emitted
   --  (Enter_Middleware or Run_Handler), never Chain_End or Noop. Chain_End is
   --  the first call of a frame that finds nothing left to run. Noop is any
   --  later call, or any call after a raise.
   procedure Next_Action (M : in out Machine; Tok : Token; Act : out Action)
   with
     Global => null,
     Pre    => Well_Formed (M) and then Is_Live (M, Tok),
     Post   =>
       Well_Formed (M)
       --  preservation: the chain's shape does not change under the call
       and then M.Count = M'Old.Count
       and then M.Has_Handler = M'Old.Has_Handler
       and then M.Observed = M'Old.Observed
       and then M.Raised = M'Old.Raised
       --  one-shot: a second call, or a call after a raise, changes nothing
       and then (if M'Old.Raised or else M'Old.Consumed (Tok.Frame)
                 then Act.Kind = Noop and then M = M'Old)
       and then (if not M'Old.Raised and then not M'Old.Consumed (Tok.Frame)
                 then M.Consumed (Tok.Frame))
       --  progress: an available middleware or handler is emitted first
       and then (if not M'Old.Raised and then not M'Old.Consumed (Tok.Frame)
                    and then M'Old.Entered < M'Old.Count
                 then Act.Kind = Enter_Middleware)
       and then (if not M'Old.Raised and then not M'Old.Consumed (Tok.Frame)
                    and then M'Old.Entered = M'Old.Count and then M'Old.Has_Handler
                 then Act.Kind = Run_Handler)
       and then (if not M'Old.Raised and then not M'Old.Consumed (Tok.Frame)
                    and then (M'Old.Entered = M'Old.Count and then not M'Old.Has_Handler)
                 then Act.Kind = Chain_End
                      and then M.Checkpoint (Tok.Frame) = M.Observed)
       --  registration order: the next frame, and only the next frame
       and then (if Act.Kind = Enter_Middleware
                 then Act.Tok.Frame = M'Old.Entered + 1
                      and then Act.Tok.Frame <= M'Old.Count
                      and then M.Entered = Act.Tok.Frame
                      and then M.Activation = Act.Tok.Frame
                      and then M.Snapshot (Act.Tok.Frame) = M'Old.Observed
                      and then Is_Live (M, Act.Tok))
       and then (if Act.Kind = Run_Handler
                 then Act.Tok.Frame = M'Old.Count + 1
                      and then M.Entered = Act.Tok.Frame
                      and then M.Activation = Act.Tok.Frame
                      and then M.Snapshot (Act.Tok.Frame) = M'Old.Observed
                      and then Is_Live (M, Act.Tok));

   --  The driver reports that the frame it ran returned, normally or raised.
   --  Observed_In is the summary of the context after a normal return. The
   --  summary is then the observed one, outer effects included. After a raise
   --  the summary is restored, and Restore says which saved context to put
   --  back.
   --
   --  Post: the token is dead; the caller is the running frame again (only the
   --  innermost frame returns, so after-parts run in reverse entry order); the
   --  caller's checkpoint is the summary now.
   procedure Frame_Returned
     (M        : in out Machine;
      Tok      : Token;
      Result   : Frame_Result;
      Observed_In : Observed_Outcome;
      Restore  : out Restore_Choice)
   with
     Global => null,
     Pre    => Well_Formed (M) and then Is_Live (M, Tok) and then Tok.Frame >= 1,
     Post   =>
       Well_Formed (M)
       and then not Is_Live (M, Tok)
       and then M.Activation = Tok.Frame - 1
       and then M.Count = M'Old.Count
       and then M.Has_Handler = M'Old.Has_Handler
       and then M.Entered = M'Old.Entered
       and then M.Checkpoint (Tok.Frame - 1) = M.Observed
       and then Restore = (if Result = Returned then Keep else Restore_For (M'Old, Tok.Frame))
       and then M.Raised = (M'Old.Raised or else Result = Raised)
       and then M.Raised_By = (if M'Old.Raised then M'Old.Raised_By
                               elsif Result = Raised then Tok.Frame
                               else 0)
       --  no freeze: after a normal return the summary is the observed one,
       --  even after an earlier raise (main: outer effects are kept)
       and then M.Observed = (if Result = Returned then Observed_In
                              else Restored_Observed (M'Old, Tok.Frame));

   --  The driver reports the end of the stage entry (frame 0) and the summary
   --  of the context at that point. Kind is the outcome of the chain.
   procedure Stage_Done (M : in out Machine; Observed_In : Observed_Outcome; Kind : out Chain_Kind)
   with
     Global => null,
     Pre    => Well_Formed (M) and then M.Activation = 0,
     Post   =>
       Well_Formed (M)
       and then M.Raised = M'Old.Raised
       and then M.Observed = Observed_In
       and then Kind = Chain_Kind_Of (M.Raised, Observed_In);

end S1_Machine;
