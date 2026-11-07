-------------------------------------------------------------------------------
--  S1_Engine - Execute_Command with a middleware chain on the proved core (Off)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Engine
--
--  Purpose: The Off driver of spike S1. It registers middleware, handlers and
--  hooks, runs Execute_Command, and runs each middleware stage on the proved
--  core S1_Machine. The driver is the only caller of user code (boundary
--  B-CB-2). The statements mirror libs/cli aclida-cli-execution.adb, so the
--  ported middleware tests can assert the same results and the same log.
--
--  Design Notes:
--    Continuations. A middleware receives a Continuation: a slot index, a run
--    id and a token. It holds no access value. Proceed resolves the slot in
--    the driver's run table, and it checks that the slot is active and that the
--    run id matches before anything else. A continuation kept after its stage
--    returned names a slot that is inactive or reused under another run id, so
--    it is rejected (Stale_Rejections) without touching any run state. The
--    token check on the core then rejects a frame that already returned.
--
--    Run table. Each stage (one Run_Middleware_Stage call) takes one slot
--    for its life, so a stage nested in a middleware owns its own slot. The
--    table is fixed (Max_Slots), so it is always valid memory.
--
--    Trusted (B-CB-2): that Execute_Command and Proceed run the actions the
--    core returned, and report the observed outcome. The driver checks this on
--    each action (Action_Checks), and the core's contracts are checked at run
--    time (-gnata).
--
--  External Effects: Whatever the registered middleware, handlers and hooks do.
--  Thread Safety:    Not thread-safe (run table is package state).
--  SPARK Status:     Off.

with Ada.Strings.Unbounded;
with S1_Context;
with S1_Machine;

package S1_Engine
  with SPARK_Mode => Off
is

   package Ctx renames S1_Context;
   package M renames S1_Machine;

   subtype Command_Id is S1_Context.Command_Id;
   subtype Execution_Context is S1_Context.Execution_Context;

   type Execution_Status is
     (Exec_Success,
      Exec_No_Handler,
      Exec_Prerequisite_Error,
      Exec_Callback_Error,
      Exec_Pre_Hook_Error,
      Exec_Pre_Hook_Rejected,
      Exec_Handler_Error,
      Exec_Middleware_Error,
      Exec_Post_Hook_Error,
      Exec_Post_Hook_Rejected);

   type Execution_Result is record
      Status           : Execution_Status := Exec_Success;
      Exit_Code        : Integer := 0;
      Error_Msg        : Ada.Strings.Unbounded.Unbounded_String;
      Callback_Raised  : Boolean := False;
      Callback_Message : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   type Middleware_Stage is (Stage_Pre_Prerequisites, Stage_Handler);

   type Hook_Point_Name is (On_Pre_Handler, On_Post_Handler);

   type Hook_Result_Kind is (Hook_Continue, Hook_Error, Hook_Short_Circuit);

   type Hook_Outcome is (Outcome_Continue, Outcome_Error, Outcome_Short_Circuit, Outcome_Callback_Raised);

   --  A middleware continues the chain only through Proceed on its continuation.
   type Continuation is record
      Slot   : Natural := 0;
      Run_Id : Natural := 0;
      Tok    : M.Token;
   end record;

   type Middleware_Procedure is access procedure
     (Context : in out Execution_Context; Next : in out Continuation);

   type Handler_Procedure is access procedure (Context : in out Execution_Context);

   type Legacy_Hook is access procedure (Context : in out Execution_Context);

   type Result_Hook is access procedure (Context : in out Execution_Context; Result : out Hook_Result_Kind);

   Max_Entries : constant := 16;

   type Middleware_Entry is record
      Command    : Command_Id := 0;
      Stage      : Middleware_Stage := Stage_Handler;
      Priority   : Natural := 100;
      Middleware : Middleware_Procedure := null;
   end record;

   type Middleware_Array is array (1 .. Max_Entries) of Middleware_Entry;

   type Hook_Entry is record
      Point      : Hook_Point_Name := On_Post_Handler;
      Command    : Command_Id := 0;
      Priority   : Natural := 100;
      Legacy     : Legacy_Hook := null;
      Result_Hk  : Result_Hook := null;
   end record;

   type Hook_Array is array (1 .. Max_Entries) of Hook_Entry;

   type Handler_Array is array (1 .. S1_Context.Max_Commands) of Handler_Procedure;

   type Execution_Engine is record
      Middleware  : Middleware_Array;
      Mw_Count    : Natural := 0;
      Hooks       : Hook_Array;
      Hook_Count  : Natural := 0;
      Handlers    : Handler_Array := [others => null];
   end record;

   function Create_Engine return Execution_Engine;

   procedure Attach_Handler (Engine : in out Execution_Engine; Command : Command_Id; Handler : Handler_Procedure);

   procedure Register_Middleware
     (Engine   : in out Execution_Engine;
      Command  : Command_Id;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler);

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler);

   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command : Command_Id; Hook : Legacy_Hook; Priority : Natural := 100);

   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command : Command_Id; Hook : Legacy_Hook; Priority : Natural := 100);

   procedure Register_Hook
     (Engine   : in out Execution_Engine;
      Point    : Hook_Point_Name;
      Hook     : Result_Hook;
      Command  : Command_Id;
      Priority : Natural := 100);

   function Is_Success (Result : Execution_Result) return Boolean;
   function Exit_Code_Of (Result : Execution_Result) return Integer;
   function Error_Message_Of (Result : Execution_Result) return String;

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Execution_Context; Result : out Execution_Result);

   --  The continuation's Proceed: resolves the stage and runs the next action.
   procedure Proceed (Next : in out Continuation; Context : in out Execution_Context);

   --  Stale continuations rejected by Proceed, across the whole test session.
   function Stale_Rejections return Natural;

   --  Per-action checks: the number of Enter and Run_Handler actions compared
   --  against the callbacks really invoked, and the number of stages checked.
   function Action_Pairs_Checked return Natural;
   function Stages_Checked return Natural;

   --  Actions of the other kinds the core emitted, across the session.
   function Noop_Actions return Natural;
   function Chain_End_Actions return Natural;

   --  Length of the per-stage action and callback traces.
   Max_Trace : constant := 32;

end S1_Engine;
