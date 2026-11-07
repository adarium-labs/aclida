-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain.Callbacks - Middleware dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

with Aclida.CLI.Command;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Handler_Handle.Callbacks;
with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Middleware_Chain.Callbacks
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Diag renames Aclida.CLI.Diagnostics;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   use type Ctx.Execution_Phase;
   use type Ctx.Write_Count;

   function To_Handle (Middleware : Middleware_Procedure) return Handle is
   begin
      return Handle (Middleware);
   end To_Handle;

   --  The message of a middleware that raised: the command, and the exception
   --  name and message (the predicate and hook messages have the same shape).
   function Middleware_Raised_Text
     (Context : Ctx.Execution_Context; Exception_Name, Exception_Message : String_Type) return String_Type
   is
      Command_Name : constant String_Type := Cmd.Get_Name (Context.Command_Definition);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the middleware of the command '{0}' raised the exception '{1}': {2}",
           Ctxt    => "error",
           Params  => [Command_Name, Exception_Name, Exception_Message],
           Default =>
             To_String_Type ("the middleware of the command '")
             & Command_Name
             & To_String_Type ("' raised the exception '")
             & Exception_Name
             & To_String_Type ("': ")
             & Exception_Message);
   end Middleware_Raised_Text;

   --  The message of a handler that raised: the command, and the exception
   --  name and message (ADR-0042, layer 4).
   function Handler_Raised_Text
     (Context : Ctx.Execution_Context; Exception_Name, Exception_Message : String_Type) return String_Type
   is
      Command_Name : constant String_Type := Cmd.Get_Name (Context.Command_Definition);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the handler of the command '{0}' raised the exception '{1}': {2}",
           Ctxt    => "error",
           Params  => [Command_Name, Exception_Name, Exception_Message],
           Default =>
             To_String_Type ("the handler of the command '")
             & Command_Name
             & To_String_Type ("' raised the exception '")
             & Exception_Name
             & To_String_Type ("': ")
             & Exception_Message);
   end Handler_Raised_Text;

   --  The handler is the last step. A handler that raises is caught here: its
   --  effects are discarded and the failure is recorded as the outcome of this
   --  frame's inner chain, so no exception leaves the run (ADR-0042, § 3).
   procedure Run_Handler (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      --  The outcome of the run before the handler: a handler that raised
      --  has its own effects discarded (ADR-0042, § 3), as for hooks.
      Before_State : constant Ctx.Execution_State := Context.State;
      Before_Diag  : constant Diag.Diagnostic_List := Diag.Reported;
   begin
      Handler_Handle.Callbacks.Invoke (Next.Handler, Context);
   exception
      when Error : others =>
         Context.State := Before_State;
         Diag.Restore_Reported (Before_Diag);

         --  The message is built before Raised is set. A failure while building
         --  it is not a handler failure: Recording makes every frame re-raise it
         --  (ADR-0042, layer 4).
         Next.Recording := True;
         Next.Raised_Message :=
           Handler_Raised_Text
             (Context,
              To_String_Type (Ada.Exceptions.Exception_Name (Error)),
              To_String_Type (Ada.Exceptions.Exception_Message (Error)));
         Next.Raised_State := Context.State;

         --  The handler's failure is the outcome of this frame's inner chain:
         --  Next returns normally, and a middleware around it continues.
         Next.Raised := True;
         Next.Recording := False;
   end Run_Handler;

   --  Run the middleware at Next.Index as the frame Activation + 1. The
   --  middleware's own raise is caught here, and the outcome restored (see
   --  the package note); the run then stops (Raised).
   procedure Run_Middleware (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Frame         : constant Frame_Count := Next.Activation + 1;
      Middleware    : constant Handle := Next.Mws (Next.Index);
      Before_State  : constant Ctx.Execution_State := Context.State;
      Before_Diag   : constant Diag.Diagnostic_List := Diag.Reported;
      --  The freeze flag of the caller: a middleware's own freeze ends with its frame.
      Frozen_Before : constant Boolean := Context.State.Frozen_Below;
   begin
      Next.Activation := Frame;
      Middleware.all (Context, Next);
      Context.State.Frozen_Below := Frozen_Before;
      Next.Activation := Frame - 1;
   exception
      when Error : others =>
         Next.Activation := Frame - 1;

         --  A failure while the outcome of a raise below is recorded is not
         --  this frame's failure: it propagates unchanged (ADR-0042, layer 4).
         if Next.Recording then
            raise;
         end if;

         if Next.Consumed (Frame) then
            Context.State := Next.Checkpoint_State;
            Diag.Restore_Reported (Diag.Diagnostic_List (Next.Checkpoint_Diag));
         else
            Context.State := Before_State;
            Diag.Restore_Reported (Before_Diag);
         end if;

         Context.State.Frozen_Below := Frozen_Before;

         --  First failure wins: a failure below this frame (a raise or the
         --  handler's) keeps its message. The message is built before Raised
         --  is set, under Recording (see Run_Handler).
         Next.Recording := True;
         if not Next.Raised then
            Next.Raised_Message :=
              Middleware_Raised_Text
                (Context,
                 To_String_Type (Ada.Exceptions.Exception_Name (Error)),
                 To_String_Type (Ada.Exceptions.Exception_Message (Error)));
            Next.Raised_State := Context.State;
         end if;
         Next.Raised := True;
         Next.Recording := False;
   end Run_Middleware;

   procedure Proceed (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Frame         : constant Frame_Count := Next.Activation;
      Writes_Before : constant Ctx.Write_Count := Ctx.Error_Write_Count (Context);
   begin
      --  A second call from the same frame, a call once a middleware raised,
      --  or a call after the handler ran is a no-op.
      if Next.Finished or else Next.Raised or else Next.Consumed (Frame) then
         return;
      end if;
      Next.Consumed (Frame) := True;

      if Next.Index >= Next.Count then
         Next.Finished := True;
         if not Handler_Handle.Is_Null (Next.Handler) then
            Ctx.Set_Phase (Context, Ctx.Phase_Handler);
            Run_Handler (Next, Context);
         end if;
      else
         Next.Index := Next.Index + 1;
         Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
         Run_Middleware (Next, Context);
      end if;

      --  The outcome of the chain below this frame, for a middleware that
      --  raises after this Next returned.
      Next.Checkpoint_State := Context.State;
      Next.Checkpoint_Diag := Diagnostic_Snapshot (Diag.Reported);

      --  From here on, in the middleware frame that called Proceed (not at the stage entry, frame 0), a failure
      --  recorded below is frozen: its exit code and its state cannot be changed by Clear_Error or Set_Exit_Code
      --  (review of c51982c, point 1). Only a failure written while this Next ran is below the frame: when Next
      --  succeeds with no failure below, the frame's own writer keeps its choice of exit code (review of acebdf9,
      --  point 1). The frame's own flag is restored when the frame returns.
      if Frame > 0 and then Ctx.Error_Write_Count (Context) /= Writes_Before and then Ctx.Has_Failure (Context) then
         Context.State.Frozen_Below := True;
      end if;
   end Proceed;

end Aclida.CLI.Middleware_Chain.Callbacks;
