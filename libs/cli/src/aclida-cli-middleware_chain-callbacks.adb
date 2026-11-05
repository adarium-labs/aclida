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

   --  The handler is the last step. An exception it propagates is recorded
   --  before it goes on, so no middleware frame below takes it as its own.
   procedure Run_Handler (Next : in out Chain; Context : in out Ctx.Execution_Context) is
   begin
      Handler_Handle.Callbacks.Invoke (Next.Handler, Context);
   exception
      when others =>
         Next.Handler_Raised := True;
         raise;
   end Run_Handler;

   --  Run the middleware at Next.Index as the frame Activation + 1. The
   --  middleware's own raise is caught here, and the outcome restored (see
   --  the package note); the run then stops (Raised).
   procedure Run_Middleware (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Frame        : constant Frame_Count := Next.Activation + 1;
      Middleware   : constant Handle := Next.Mws (Next.Index);
      Before_State : constant Ctx.Execution_State := Context.State;
      Before_Diag  : constant Diag.Diagnostic_List := Diag.Reported;
   begin
      Next.Activation := Frame;
      Middleware.all (Context, Next);
      Next.Activation := Frame - 1;
   exception
      when Error : others =>
         Next.Activation := Frame - 1;

         --  A handler exception from below passes through unchanged.
         if Next.Handler_Raised then
            raise;
         end if;

         if Next.Consumed (Frame) then
            Context.State := Next.Checkpoint_State;
            Diag.Restore_Reported (Diag.Diagnostic_List (Next.Checkpoint_Diag));
         else
            Context.State := Before_State;
            Diag.Restore_Reported (Before_Diag);
         end if;

         --  First failure wins: a raise below this frame keeps its message.
         if not Next.Raised then
            Next.Raised_Message :=
              Middleware_Raised_Text
                (Context,
                 To_String_Type (Ada.Exceptions.Exception_Name (Error)),
                 To_String_Type (Ada.Exceptions.Exception_Message (Error)));
         end if;
         Next.Raised := True;
   end Run_Middleware;

   procedure Proceed (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Frame : constant Frame_Count := Next.Activation;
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
   end Proceed;

end Aclida.CLI.Middleware_Chain.Callbacks;
