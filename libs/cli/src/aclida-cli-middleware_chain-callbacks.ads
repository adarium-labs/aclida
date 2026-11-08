-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain.Callbacks - Middleware dispatch and continuation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Middleware_Chain.Callbacks
--
--  Purpose: Turn a middleware procedure (Foo'Access) into a Handle, and run
--  the chain: Proceed is the continuation a middleware calls to reach the
--  next middleware, or the handler after the last one. A middleware that
--  raises is reported as the Raised status of the chain, never propagated to
--  the root command (ADR-0042, human decision 2026-11-05).
--
--  Design Notes:
--    The driver of the machine (Off driver, boundary B-CB-2). Proceed asks the
--    machine what the call does (Chain_Next), performs that action (runs the
--    next middleware, or the handler, or nothing), reports the frame's return
--    (Frame_Returned) and settles the context to the machine's status
--    (Settle). The machine decides the sequencing; the driver supplies the
--    messages and the state it restores.
--
--    Nesting rule (ADR-0042, layer 3). A middleware's own raise is caught at
--    the boundary of its own frame:
--      * if the middleware called Next, the outcome is restored to the
--        checkpoint written when that Next returned, so the outcome of the
--        chain below it is kept, and only the middleware's own effects after
--        that point are discarded;
--      * otherwise the outcome is restored to the snapshot taken before the
--        middleware ran.
--    An exception the handler raises is not the middleware's: it is caught
--    at the handler dispatch, recorded as the outcome of the handler's frame
--    (Raised, Raised_Message), and Next returns normally (ADR-0042, layer 4).
--    A failure while that outcome is being built is not a middleware failure:
--    it propagates through the frames (Recording).
--
--    Trusted, not proved (boundary B-CB-1): the middleware affects only its
--    parameters and World, and its effects are not checked.
--
--  External Effects: Whatever the registered middleware and handler do.
--  Thread Safety:    Pure dispatch; each run owns its Chain.
--  SPARK Status:     Spec analysed; the body is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.Handler_Handle;
with Aclida.CLI.User_Code;

package Aclida.CLI.Middleware_Chain.Callbacks
  with SPARK_Mode
is

   --  A driver fault: the driver reached a state it cannot act on (a continuation of a frame that is not running,
   --  a stage action where the run expects a decision). It is not a callback error. The frame boundaries re-raise
   --  it unchanged, so no middleware turns it into an outcome. A failed assertion of a user callback (a pragma Assert
   --  of the user) stays a callback error. The driver raises Driver_Fault for its own checks, and only those (human
   --  decision 2026-11-08 under the step-5 decision, E-pull plan step 5).
   Driver_Fault : exception;

   --  The middleware type users pass as Foo'Access. not null: a null
   --  middleware is not a middleware, so To_Handle never yields No_Handle.
   type Middleware_Procedure is
     not null access procedure (Context : in out Aclida.CLI.Context.Execution_Context; Next : in out Chain);

   --  Turn a middleware into the handle the chain stores.
   function To_Handle (Middleware : Middleware_Procedure) return Handle;

   --  Advance the chain by one step: the machine decides what the call does.
   --  The first call of a frame runs the rest of the chain; any later call from
   --  the same frame is a no-op (llr_1_cmd.20). Next.Run.Activation is the same
   --  before and after the call.
   procedure Proceed (Next : in out Chain; Context : in out Aclida.CLI.Context.Execution_Context)
   with
     Pre    => Next.Run.Activation < Max_Chain,
     Post   => Next.Run.Activation = Next.Run.Activation'Old and then Next.Count = Next.Count'Old,
     Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Make the context agree with the machine: the freeze flag of the context is
   --  the machine's, and the observed status of the context is the machine's
   --  current status (the mirror check). A mismatch raises Driver_Fault, in every build.
   procedure Settle (Next : in out Chain; Context : in out Aclida.CLI.Context.Execution_Context)
   with Global => null;

   --  The driver's own calls (see the body). Each is one machine, observation or chain call. A contract of one of them
   --  that the driver broke is re-raised as Driver_Fault. No user code runs inside one of them.
   function Drive_Observe (Context : Aclida.CLI.Context.Execution_Context) return Mach.Observed
   with Global => null;

   procedure Drive_Start
     (Run             : out Mach.Machine;
      Has_Handler     : Boolean;
      Pre_Count       : Mach.Middleware_Count;
      Handler_Count   : Mach.Middleware_Count;
      Predicate_Total : Mach.Predicate_Count;
      Initial         : Mach.Observed)
   with Global => null;

   procedure Drive_Next (Run : in out Mach.Machine; Act : out Mach.Action)
   with Global => null;

   procedure Drive_Chain_Next
     (Run : in out Mach.Machine; Continuation : Mach.Token; Observed_In : Mach.Observed; Act : out Mach.Action)
   with Global => null;

   procedure Drive_Frame_Returned
     (Run          : in out Mach.Machine;
      Child        : Mach.Token;
      Result       : Mach.Frame_Result;
      Observed_In  : Mach.Observed;
      Text_Present : Boolean;
      Restore      : out Mach.Restore_Choice)
   with Global => null;

   procedure Drive_Stage_Done (Run : in out Mach.Machine; Observed_In : Mach.Observed)
   with Global => null;

   procedure Drive_Report_Predicate
     (Run : in out Mach.Machine; Outcome : Mach.Predicate_Outcome; Observed_In : Mach.Observed; Text_Present : Boolean)
   with Global => null;

   procedure Drive_Report_Hooks
     (Run : in out Mach.Machine; Outcome : Mach.Hook_Outcome; Observed_In : Mach.Observed; Text_Present : Boolean)
   with Global => null;

   procedure Drive_Begin_Stage (Item : in out Chain; Handler : Aclida.CLI.Handler_Handle.Handle)
   with Global => null;

   procedure Drive_Add (Item : in out Chain; Middleware : Handle)
   with Global => null;

end Aclida.CLI.Middleware_Chain.Callbacks;
