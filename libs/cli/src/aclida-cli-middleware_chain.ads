-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain - Middleware chain as an explicit value
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Middleware_Chain
--
--  Purpose: Hold one run's continuation (the Chain) and carry each middleware
--  as an opaque Handle (ADR-0042, layer 3). The Chain holds the run's
--  execution machine (Aclida.CLI.Execution_Machine.Machine): the sequencing and
--  the status of the run are the machine's, and the driver performs what it
--  returns. A middleware receives the Chain as its continuation, so the
--  machine is reachable only through the continuation.
--
--  Design Notes:
--    A Chain is limited. The continuation a middleware receives is the Chain
--    itself, passed as an in out parameter, so a middleware cannot copy it
--    and no access value to it is exposed. A stale continuation therefore
--    cannot be built (ADR-0042, layer 2). The machine rejects a continuation
--    of a frame that is not running (llr_1_cmd.26), and the driver checks it
--    before it uses the continuation (Proceed).
--
--    The Chain holds the messages and the snapshots of the driver (the
--    raised message and state, the checkpoint and its diagnostics). The
--    machine holds no text. The middleware of one stage are set with
--    Begin_Stage and Add; the run's machine spans the stages.
--
--    The dispatch (Proceed) is in the Off child Aclida.CLI.Middleware_Chain.Callbacks.
--    This package holds the SPARK-On value operations only.
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None in this package.
--  Thread Safety:    Pure values; each run owns its Chain.
--  SPARK Status:     Spec and value operations analysed; the full view of
--                    Handle is Off.

with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Execution_Machine;
with Aclida.CLI.Handler_Handle;
with Aclida.UTF_8;
with Aclida_Cli_Config;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Middleware_Chain
  with SPARK_Mode
is

   package Ctx renames Aclida.CLI.Context;
   package Diag renames Aclida.CLI.Diagnostics;
   package Mach renames Aclida.CLI.Execution_Machine;

   Max_Chain : constant := Aclida_Cli_Config.Max_Middleware;

   subtype Frame_Count is Natural range 0 .. Max_Chain;

   --  A middleware carried as a value. Null is not a middleware.
   type Handle is private;

   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   type Handle_Array is array (Positive range 1 .. Max_Chain) of Handle;

   --  A copy of the reported diagnostics, opaque to SPARK: the list is package
   --  state of Diagnostics, and its full view is Off (see the private part).
   type Diagnostic_Snapshot is private;

   Empty_Snapshot : constant Diagnostic_Snapshot;

   --  Raised_Text - The message of the first raise of a run (ADR-0045 A9). Its
   --  full view is one Stored_String. There is no public constructor: the
   --  driver fills it, and Value reads it.
   type Raised_Text is private;

   No_Raised_Text : constant Raised_Text;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Raised_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  The continuation of one run. Run is the machine of the run; Mws, Count and
   --  Handler are the middleware and the handler of the stage running now; the
   --  rest are the driver's: the message and the state of the first raise, and
   --  the checkpoint of the latest completed Next.
   type Chain is limited record
      Run              : Mach.Machine;
      Mws              : Handle_Array := [others => No_Handle];
      Count            : Frame_Count := 0;
      Handler          : Handler_Handle.Handle := Handler_Handle.No_Handle;
      --  True while the outcome of a raise is being recorded (the message is
      --  built, then the machine records the raise). A failure in there is not a
      --  middleware failure: every enclosing frame re-raises it (ADR-0042, layer 4).
      Recording        : Boolean := False;
      Raised_Message   : Raised_Text := No_Raised_Text;
      --  The state of the first raise, as the raising frame restored it: the
      --  outcome of the raise is decided on it (first failure wins, llr_1_cmd.22).
      Raised_State     : Ctx.Execution_State :=
        (Phase          => Ctx.Execution_Phase'First,
         Exit_Code      => 0,
         Should_Exit    => False,
         Last_Error_Msg => Ctx.Empty_Failure_Text,
         Failure        => Ctx.Empty_Failure_Record,
         In_Hook        => False,
         Error_Writes   => 0,
         Frozen_Below   => False);
      --  The state after the latest completed Next: a middleware that raises after
      --  its Next returned keeps the outcome of the chain below it (ADR-0042).
      Checkpoint_State : Ctx.Execution_State :=
        (Phase          => Ctx.Execution_Phase'First,
         Exit_Code      => 0,
         Should_Exit    => False,
         Last_Error_Msg => Ctx.Empty_Failure_Text,
         Failure        => Ctx.Empty_Failure_Record,
         In_Hook        => False,
         Error_Writes   => 0,
         Frozen_Below   => False);
      Checkpoint_Diag  : Diagnostic_Snapshot := Empty_Snapshot;
      Checkpoint_Guard : Boolean := False;  --  translator guard at the checkpoint (T3-11, ADR-0042 3.4)
   end record;

   --  Set the handler and the middleware of the stage about to run: No_Handle for
   --  the pre-prerequisites stage. The middleware are then appended with Add.
   procedure Begin_Stage (Item : in out Chain; Handler : Handler_Handle.Handle)
   with Post => Item.Count = 0;

   --  Append one middleware, in dispatch order.
   procedure Add (Item : in out Chain; Middleware : Handle)
   with Pre => not Is_Null (Middleware) and then Item.Count < Max_Chain, Post => Item.Count = Item.Count'Old + 1;

   --  A middleware or the handler raised in this run (the machine's Raised).
   function Has_Raised (Item : Chain) return Boolean
   is (Item.Run.Raised);

private

   pragma SPARK_Mode (Off);

   type Handle is access procedure (Context : in out Aclida.CLI.Context.Execution_Context; Next : in out Chain);

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

   type Raised_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

   No_Raised_Text : constant Raised_Text := (Stored => Aclida.UTF_8_Storage.To_Stored (""));

   function Value (Item : Raised_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Stored));

   type Diagnostic_Snapshot is new Diag.Diagnostic_List;

   Empty_Snapshot : constant Diagnostic_Snapshot := Diagnostic_Snapshot (Diag.Empty_List);

end Aclida.CLI.Middleware_Chain;
