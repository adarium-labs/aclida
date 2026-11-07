-------------------------------------------------------------------------------
--  S1_Driver - Off driver of one middleware run (ADR-0042 S1, B-CB-2)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Driver
--
--  Purpose: Run one middleware stage on the proved core S1_Machine. The
--  driver is the only caller of middleware, handler and hook code. For each
--  action the core returns it calls the user code, then reports the real
--  outcome back (Frame_Returned, Hook_Done). A middleware continues the
--  chain by calling Proceed on the continuation it receives: Proceed asks the
--  core for the next action and runs it, which is the re-entry of the rest of
--  the chain (shape (a)).
--
--  Design Notes:
--    The context is Run.Ctx, reached through the continuation (Next.Run). The
--    driver saves it before each frame (Snap) and after each Next (Chk), and
--    restores it as the core decides (Restore_Choice).
--
--    Run_Record is the state of ONE run. Two runs share no state: a nested
--    Execute_Stage builds its own Run_Record (llr_1_cmd.21).
--
--    Trusted (B-CB-2): that the driver runs the action the core asked for, and
--    reports the real outcome. Scripted_Raise and Handler_Raise are the
--    scenario's raises; any exception of user code counts as a raise.
--
--  External Effects: Whatever the scripted middleware, handler and hook do.
--  Thread Safety:    Each run owns its Run_Record.
--  SPARK Status:     Off. The core is SPARK_Mode On (S1_Machine).

with Ada.Strings.Unbounded;
with S1_Machine;

package S1_Driver
  with SPARK_Mode => Off
is

   package M renames S1_Machine;

   Scripted_Raise : exception;
   Handler_Raise  : exception;

   --  The run context the middleware and handler change. Observed is the
   --  outcome the core sees after a normal return.
   type Run_State is record
      Error   : Boolean := False;
      Nonzero : Boolean := False;
   end record;

   function Observed (State : Run_State) return M.Observed_Outcome
   is (if State.Error then M.Error elsif State.Nonzero then M.Nonzero_Exit else M.Clean);

   type Effect_Kind is (No_Effect, Set_Nonzero, Set_Error, Set_Both);

   type Raise_Point is (No_Raise, Raise_Before_Next, Raise_After_Next);

   --  Scripted behaviour of one middleware. Order: effect before, Next calls,
   --  effect after, then the raise (if any) at its point.
   type Behaviour is record
      Effect_Before : Effect_Kind := No_Effect;
      Next_Calls    : Natural range 0 .. 2 := 1;
      Effect_After  : Effect_Kind := No_Effect;
      Raise_At      : Raise_Point := No_Raise;
   end record;

   type Handler_Behaviour is record
      Effect : Effect_Kind := No_Effect;
      Raises : Boolean := False;
   end record;

   type Behaviour_Array is array (1 .. M.Max_Middleware) of Behaviour;

   type Run_Record;

   --  The continuation a middleware receives. Limited: it cannot be copied.
   --  Its access points at the run, and it is valid only while its frame runs.
   type Continuation is limited record
      Run : access Run_Record;
      Tok : M.Token;
   end record;

   type Middleware_Procedure is access procedure (Next : in out Continuation);

   type Middleware_Array is array (1 .. M.Max_Middleware) of Middleware_Procedure;

   type Snapshot_Array is array (M.Frame_Index) of Run_State;

   type Run_Record is record
      Core       : M.Machine;
      Ctx        : Run_State;
      Mws        : Middleware_Array;
      Script     : Behaviour_Array;
      Handler    : Handler_Behaviour;
      Snap       : Snapshot_Array;
      Chk        : Snapshot_Array;
      Save_Token : Boolean := False;
      Saved      : M.Token;
      Trace      : Ada.Strings.Unbounded.Unbounded_String;
      Stale      : Natural := 0;
      Hook_Runs  : Natural := 0;
   end record;

   --  A middleware of the scripted kind: applies its Behaviour, with Proceed
   --  on each Next call. Frame 1 saves its token when the stage asks for it.
   procedure Scripted (Next : in out Continuation);

   type Stage_Input is record
      Count       : Natural range 0 .. M.Max_Middleware := 0;
      Has_Handler : Boolean := False;
      Mws         : Middleware_Array;
      Script      : Behaviour_Array;
      Handler     : Handler_Behaviour;
      Hook        : M.Hook_Result := M.Hook_Ok;
      --  Execute_Command's rule (outside the chain): a pre-prerequisite stage
      --  that ended in an error or a raise runs no post-handler hook.
      Pre_Stage   : Boolean := False;
      Save_Token  : Boolean := False;
      Escape      : Boolean := False;
   end record;

   type Stage_Result is record
      Status    : M.Outcome := M.Clean;
      Trace     : Ada.Strings.Unbounded.Unbounded_String;
      Hook_Runs : Natural := 0;
      Hook_Saw  : M.Outcome := M.Clean;
      Stale     : Natural := 0;
   end record;

   --  Advance the chain from the frame of Next: ask the core, run the action,
   --  report the outcome. This is the continuation's Proceed (Next, Context).
   procedure Proceed (Next : in out Continuation);

   --  Run one stage: the stage entry (frame 0) proceeds, then the post-handler
   --  hook runs. Escape makes the hook try a stale continuation (must be
   --  rejected). Every call builds its own Run_Record.
   procedure Execute_Stage (Input : Stage_Input; Result : out Stage_Result);

end S1_Driver;
