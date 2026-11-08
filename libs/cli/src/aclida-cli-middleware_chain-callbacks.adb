-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain.Callbacks - Middleware dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Exceptions;

with Aclida.CLI.Command;
with Aclida.CLI.Context.Observation;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Handler_Handle.Callbacks;
with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Middleware_Chain.Callbacks
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Diag renames Aclida.CLI.Diagnostics;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Obs renames Aclida.CLI.Context.Observation;

   use type Mach.Observed;
   use type Mach.Restore_Choice;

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

   procedure Settle (Next : in out Chain; Context : in out Ctx.Execution_Context) is
   begin
      Context.State.Frozen_Below := Next.Run.Current.Frozen;
      --  An explicit check, in every build: a mismatch is a defect of the driver, not of a callback.
      if Obs.Observe (Context) /= Next.Run.Current.Status then
         raise Driver_Fault with "driver context disagrees with the machine";
      end if;
   end Settle;

   --  A frame returned normally: the machine takes the context as it is now.
   procedure Frame_Done (Next : in out Chain; Context : in out Ctx.Execution_Context; Child : Mach.Token) is
      Restore : Mach.Restore_Choice;
   begin
      Mach.Frame_Returned (Next.Run, Child, Mach.Returned, Obs.Observe (Context), False, Restore);
      Settle (Next, Context);
   end Frame_Done;

   --  A frame raised. The machine says which state it restores: the checkpoint
   --  of its own Next, or its entry snapshot. The driver restores that state and
   --  keeps the message of the first raise (the frame's message is built under
   --  Recording, so a failure while building it propagates).
   procedure Frame_Raised
     (Next           : in out Chain;
      Context        : in out Ctx.Execution_Context;
      Child          : Mach.Token;
      Before_State   : Ctx.Execution_State;
      Before_Diag    : Diag.Diagnostic_List;
      Is_Handler     : Boolean;
      Exception_Name : String_Type;
      Exception_Text : String_Type)
   is
      Restore : Mach.Restore_Choice;
      First   : constant Boolean := not Next.Run.Raised;
   begin
      Mach.Frame_Returned (Next.Run, Child, Mach.Raised, Obs.Observe (Context), True, Restore);

      if Restore = Mach.From_Checkpoint then
         Context.State := Next.Checkpoint_State;
         Diag.Restore_Reported (Diag.Diagnostic_List (Next.Checkpoint_Diag));
      else
         Context.State := Before_State;
         Diag.Restore_Reported (Before_Diag);
      end if;
      Settle (Next, Context);

      if First then
         Next.Recording := True;
         if Is_Handler then
            Next.Raised_Message := Handler_Raised_Text (Context, Exception_Name, Exception_Text);
         else
            Next.Raised_Message := Middleware_Raised_Text (Context, Exception_Name, Exception_Text);
         end if;
         Next.Raised_State := Context.State;
         Next.Recording := False;
      end if;
   end Frame_Raised;

   --  Run the middleware of frame Frame, the machine's Enter_Middleware. Its own
   --  raise is caught here (see the package note); a failure while the outcome of
   --  a raise below is recorded is not this frame's, and propagates unchanged.
   procedure Run_Middleware (Next : in out Chain; Context : in out Ctx.Execution_Context; Frame : Mach.Frame_Index) is
      Middleware   : constant Handle := Next.Mws (Positive (Frame));
      Child        : constant Mach.Token := Mach.Token_Of (Next.Run, Frame);
      Before_State : constant Ctx.Execution_State := Context.State;
      Before_Diag  : constant Diag.Diagnostic_List := Diag.Reported;
      Failed       : Boolean := False;
      Name         : String_Type := Empty_String;
      Text         : String_Type := Empty_String;
   begin
      begin
         Middleware.all (Context, Next);
      exception
         when Driver_Fault =>
            raise;
         when Error : others =>
            if Next.Recording then
               raise;
            end if;
            Failed := True;
            Name := To_String_Type (Ada.Exceptions.Exception_Name (Error));
            Text := To_String_Type (Ada.Exceptions.Exception_Message (Error));
      end;

      if Failed then
         Frame_Raised (Next, Context, Child, Before_State, Before_Diag, False, Name, Text);
      else
         Frame_Done (Next, Context, Child);
      end if;
   end Run_Middleware;

   --  Run the handler, the machine's Run_Handler. A handler that raises is
   --  caught here: its effects are discarded, and the failure is the outcome of
   --  this frame's inner chain, so no exception leaves the run (ADR-0042, § 3).
   procedure Run_Handler (Next : in out Chain; Context : in out Ctx.Execution_Context; Frame : Mach.Frame_Index) is
      Child        : constant Mach.Token := Mach.Token_Of (Next.Run, Frame);
      Before_State : constant Ctx.Execution_State := Context.State;
      Before_Diag  : constant Diag.Diagnostic_List := Diag.Reported;
      Failed       : Boolean := False;
      Name         : String_Type := Empty_String;
      Text         : String_Type := Empty_String;
   begin
      begin
         Handler_Handle.Callbacks.Invoke (Next.Handler, Context);
      exception
         when Driver_Fault =>
            raise;
         when Error : others =>
            Failed := True;
            Name := To_String_Type (Ada.Exceptions.Exception_Name (Error));
            Text := To_String_Type (Ada.Exceptions.Exception_Message (Error));
      end;

      if Failed then
         Frame_Raised (Next, Context, Child, Before_State, Before_Diag, True, Name, Text);
      else
         Frame_Done (Next, Context, Child);
      end if;
   end Run_Handler;

   procedure Proceed (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Caller : constant Mach.Token := Mach.Token_Of (Next.Run, Next.Run.Activation);
      Act    : Mach.Action;
   begin
      --  Liveness (llr_1_cmd.26): the driver checks the continuation before it runs
      --  anything. A continuation that is not live is a driver fault, not a callback error.
      if not Mach.Is_Live (Next.Run, Caller) then
         raise Driver_Fault with "driver fault: continuation of a frame that is not running";
      end if;

      Mach.Chain_Next (Next.Run, Caller, Obs.Observe (Context), Act);

      case Act.Kind is
         when Mach.Noop             =>
            --  One-shot: nothing changes, and the checkpoint is kept.
            return;

         when Mach.Chain_End        =>
            null;

         when Mach.Enter_Middleware =>
            Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
            Run_Middleware (Next, Context, Act.Frame);

         when Mach.Run_Handler      =>
            Ctx.Set_Phase (Context, Ctx.Phase_Handler);
            Run_Handler (Next, Context, Act.Frame);

         when others                =>
            raise Driver_Fault with "driver fault: the machine asked the chain for a stage action";
      end case;

      --  The Next of this frame returns now: its checkpoint, then its freeze.
      Next.Checkpoint_State := Context.State;
      Next.Checkpoint_Diag := Diagnostic_Snapshot (Diag.Reported);
      Settle (Next, Context);

   --  Any exception that reaches this point comes from the driver's own calls to the machine (a contract of
   --  Chain_Next, or Settle's). The callbacks' exceptions were caught in their frames. Such a failed assertion of the
   --  framework is a driver fault, so it is re-raised as one, and no frame turns it into a callback error.
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Proceed;

end Aclida.CLI.Middleware_Chain.Callbacks;
