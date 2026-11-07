-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain - Middleware chain as an explicit value
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Middleware_Chain
--
--  Purpose: Hold the position of one middleware chain run as a value (the
--  Chain), and carry each middleware as an opaque Handle (ADR-0042, layer 3).
--  The chain replaces the former package variable Chain_State: a nested run
--  or a middleware that runs another command owns its own Chain.
--
--  Design Notes:
--    A Chain is limited. The continuation a middleware receives is the Chain
--    itself, passed as an in out parameter, so a middleware cannot copy it
--    and no access value to it is exposed. A stale continuation therefore
--    cannot be built, and a second call from one middleware is a no-op
--    (llr_1_cmd.20), tracked per frame by Consumed.
--
--    Handle must be declared before Chain, which holds an array of them, and
--    the full view of Handle names Chain. Both are therefore in this package:
--    the full view of Handle is in the SPARK_Mode Off private part.
--
--    The dispatch (Proceed, Middleware_Procedure's call) is in the Off child
--    Aclida.CLI.Middleware_Chain.Callbacks. This package holds the SPARK-On
--    value operations only.
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None in this package.
--  Thread Safety:    Pure values; each run owns its Chain.
--  SPARK Status:     Spec and value operations analysed; the full view of
--                    Handle is Off.

with String_Types; use String_Types;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Handler_Handle;
with Aclida_Cli_Config;

package Aclida.CLI.Middleware_Chain
  with SPARK_Mode
is

   package Ctx renames Aclida.CLI.Context;
   package Diag renames Aclida.CLI.Diagnostics;

   Max_Chain : constant := Aclida_Cli_Config.Max_Middleware;

   subtype Frame_Count is Natural range 0 .. Max_Chain;

   --  A middleware carried as a value. Null is not a middleware.
   type Handle is private;

   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   type Handle_Array is array (Positive range 1 .. Max_Chain) of Handle;

   type Frame_Flags is array (Natural range 0 .. Max_Chain) of Boolean;

   --  A copy of the reported diagnostics, opaque to SPARK: the list is package
   --  state of Diagnostics, and its full view is Off (see the private part).
   type Diagnostic_Snapshot is private;

   Empty_Snapshot : constant Diagnostic_Snapshot;

   --  The position of one chain run. Count is the number of middleware
   --  carried; Index is the number entered so far; Activation is the frame of
   --  the middleware running now (0 at the stage entry point, so a frame n
   --  is the n-th middleware entered).
   --
   --  Consumed (n) is set by the first Proceed call of frame n. Checkpoint_*
   --  is the outcome after the most recent completed Proceed call: a
   --  middleware that raises after its Next returned keeps the outcome of
   --  the chain below it (ADR-0042, nesting rule).
   type Chain is limited record
      Mws              : Handle_Array := [others => No_Handle];
      Count            : Frame_Count := 0;
      Index            : Frame_Count := 0;
      Activation       : Frame_Count := 0;
      Consumed         : Frame_Flags := [others => False];
      Finished         : Boolean := False;
      Raised           : Boolean := False;
      --  True while the outcome of a raise is being recorded (the message is
      --  built, then Raised is set). A failure in there is not a middleware
      --  failure: every enclosing frame re-raises it (ADR-0042, layer 4).
      Recording        : Boolean := False;
      Handler          : Handler_Handle.Handle := Handler_Handle.No_Handle;
      Raised_Message   : String_Type := Empty_String;
      --  The state of the first raise, as the raising frame restored it: the
      --  outcome of the raise is decided on it, so a later frame does not
      --  change it (first failure wins, llr_1_cmd.22).
      Raised_State     : Ctx.Execution_State :=
        (Phase           => Ctx.Execution_Phase'First,
         Error_Msg       => Empty_String,
         Exit_Code       => 0,
         Should_Exit     => False,
         Last_Error_Msg  => Empty_String,
         Later_Error_Msg => Empty_String,
         In_Hook         => False,
         Appended_Last   => Empty_String,
         Error_Writes    => 0,
         Frozen_Below    => False);
      Checkpoint_State : Ctx.Execution_State :=
        (Phase           => Ctx.Execution_Phase'First,
         Error_Msg       => Empty_String,
         Exit_Code       => 0,
         Should_Exit     => False,
         Last_Error_Msg  => Empty_String,
         Later_Error_Msg => Empty_String,
         In_Hook         => False,
         Appended_Last   => Empty_String,
         Error_Writes    => 0,
         Frozen_Below    => False);
      Checkpoint_Diag  : Diagnostic_Snapshot := Empty_Snapshot;
   end record;

   --  Start a chain that calls Handler (possibly No_Handle) once every
   --  middleware has been entered. The chain carries no middleware yet.
   procedure Init (Item : out Chain; Handler : Handler_Handle.Handle)
   with Post => Item.Count = 0 and then Item.Index = 0 and then Item.Activation = 0 and then not Item.Raised;

   --  Append one middleware, in dispatch order.
   procedure Add (Item : in out Chain; Middleware : Handle)
   with
     Pre  => not Is_Null (Middleware) and then Item.Count < Max_Chain,
     Post => Item.Count = Item.Count'Old + 1 and then Item.Index = Item.Index'Old;

   function Count_Of (Item : Chain) return Natural
   is (Item.Count);

   function Has_Raised (Item : Chain) return Boolean
   is (Item.Raised);

private

   pragma SPARK_Mode (Off);

   type Handle is access procedure (Context : in out Aclida.CLI.Context.Execution_Context; Next : in out Chain);

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

   type Diagnostic_Snapshot is new Diag.Diagnostic_List;

   Empty_Snapshot : constant Diagnostic_Snapshot := Diagnostic_Snapshot (Diag.Empty_List);

end Aclida.CLI.Middleware_Chain;
