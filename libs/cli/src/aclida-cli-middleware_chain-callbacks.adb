-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain.Callbacks - Middleware dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with Ada.Assertions;
with Ada.Exceptions;

with Aclida.CLI.Command;
with Aclida.CLI.Context.Observation;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Handler_Handle.Callbacks;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Recording;
with Aclida.CLI.Translator_Failure;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Storage;

package body Aclida.CLI.Middleware_Chain.Callbacks
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Diag renames Aclida.CLI.Diagnostics;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Obs renames Aclida.CLI.Context.Observation;

   use type Mach.Observed;
   use type Mach.Restore_Choice;

   --  The stored text of an exception name or message. Octets that are not UTF-8 are repaired by Message_Text
   --  (within the conversion limit); nothing raises.
   function Stored_Text (Octets : String) return Aclida.UTF_8_Storage.Stored_String
   is (Aclida.UTF_8_Storage.To_Stored
         (Aclida.CLI.Text_Seam.Message_Text (Octets, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)));

   function To_Handle (Middleware : Middleware_Procedure) return Handle is
   begin
      return Handle (Middleware);
   end To_Handle;

   --  The message of a middleware that raised: the command, and the exception
   --  name and message (the predicate and hook messages have the same shape).
   function Middleware_Raised_Text
     (Context : Ctx.Execution_Context; Exception_Name, Exception_Message : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   is
      Command_Name : constant Aclida.UTF_8.UTF_8_String := Cmd.Get_Name (Context.Command_Definition);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the middleware of the command '{0}' raised the exception '{1}': {2}",
           Ctxt    => "error",
           Params  =>
             [I18n_Calls.To_Param (Command_Name),
              I18n_Calls.To_Param (Exception_Name),
              I18n_Calls.To_Param (Aclida.CLI.I18n.Call_Sites.Opaque (Exception_Message))],
           Default =>
             "the middleware of the command '"
             & Command_Name
             & "' raised the exception '"
             & Exception_Name
             & "': "
             & Exception_Message);
   end Middleware_Raised_Text;

   --  The message of a handler that raised: the command, and the exception
   --  name and message (ADR-0042, layer 4).
   function Handler_Raised_Text
     (Context : Ctx.Execution_Context; Exception_Name, Exception_Message : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   is
      Command_Name : constant Aclida.UTF_8.UTF_8_String := Cmd.Get_Name (Context.Command_Definition);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the handler of the command '{0}' raised the exception '{1}': {2}",
           Ctxt    => "error",
           Params  =>
             [I18n_Calls.To_Param (Command_Name),
              I18n_Calls.To_Param (Exception_Name),
              I18n_Calls.To_Param (Aclida.CLI.I18n.Call_Sites.Opaque (Exception_Message))],
           Default =>
             "the handler of the command '"
             & Command_Name
             & "' raised the exception '"
             & Exception_Name
             & "': "
             & Exception_Message);
   end Handler_Raised_Text;

   --  The driver's own calls to the machine, to the observation and to the chain. A contract of one of them that the
   --  driver broke is a defect of the driver, so it is re-raised as Driver_Fault. Each wrapper is one call, and user
   --  code never runs inside one: the callbacks run outside these blocks (Run_Middleware, Run_Handler), and the
   --  translation seam runs outside them too, so a user exception of any kind keeps its identity.

   procedure Drive_Next (Run : in out Mach.Machine; Act : out Mach.Action) is
   begin
      Mach.Next (Run, Act);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Next;

   procedure Drive_Chain_Next
     (Run : in out Mach.Machine; Continuation : Mach.Token; Observed_In : Mach.Observed; Act : out Mach.Chain_Action) is
   begin
      Mach.Chain_Next (Run, Continuation, Observed_In, Act);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Chain_Next;

   procedure Drive_Frame_Returned
     (Run          : in out Mach.Machine;
      Child        : Mach.Token;
      Result       : Mach.Frame_Result;
      Observed_In  : Mach.Observed;
      Text_Present : Boolean;
      Restore      : out Mach.Restore_Choice) is
   begin
      Mach.Frame_Returned (Run, Child, Result, Observed_In, Text_Present, Restore);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Frame_Returned;

   procedure Drive_Stage_Done
     (Run : in out Mach.Machine; Observed_In : Mach.Observed; Predicate_Total : Mach.Predicate_Count) is
   begin
      Mach.Stage_Done (Run, Observed_In, Predicate_Total);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Stage_Done;

   procedure Drive_Report_Predicate
     (Run : in out Mach.Machine; Outcome : Mach.Predicate_Outcome; Observed_In : Mach.Observed; Text_Present : Boolean)
   is
   begin
      Mach.Report_Predicate (Run, Outcome, Observed_In, Text_Present);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Report_Predicate;

   procedure Drive_Report_Hooks
     (Run : in out Mach.Machine; Outcome : Mach.Hook_Outcome; Observed_In : Mach.Observed; Text_Present : Boolean) is
   begin
      Mach.Report_Hooks (Run, Outcome, Observed_In, Text_Present);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Report_Hooks;

   procedure Drive_Add (Item : in out Chain; Middleware : Handle) is
   begin
      Add (Item, Middleware);
   exception
      when Error : Ada.Assertions.Assertion_Error =>
         raise Driver_Fault with Ada.Exceptions.Exception_Message (Error);
   end Drive_Add;

   procedure Settle (Next : in out Chain; Context : in out Ctx.Execution_Context) is
   begin
      Context.State.Frozen_Below := Next.Run.Current.Frozen;
      Context.State.In_Hook := Next.Run.In_Hook;
      --  An explicit check, in every build: a mismatch is a defect of the driver, not of a callback.
      if Obs.Observe (Context) /= Next.Run.Current.Status then
         raise Driver_Fault with "driver context disagrees with the machine";
      end if;
   end Settle;

   --  A frame returned normally: the machine takes the context as it is now.
   procedure Frame_Done (Next : in out Chain; Context : in out Ctx.Execution_Context; Child : Mach.Token) is
      Restore : Mach.Restore_Choice;
   begin
      Drive_Frame_Returned (Next.Run, Child, Mach.Returned, Obs.Observe (Context), False, Restore);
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
      Before_Guard   : Boolean;
      Is_Handler     : Boolean;
      Exception_Name : Aclida.UTF_8_Storage.Stored_String;
      Exception_Text : Aclida.UTF_8_Storage.Stored_String)
   is
      Restore : Mach.Restore_Choice;
      First   : constant Boolean := not Next.Run.Raised;
   begin
      Drive_Frame_Returned (Next.Run, Child, Mach.Raised, Obs.Observe (Context), True, Restore);

      if Restore = Mach.From_Checkpoint then
         Context.State := Next.Checkpoint_State;
         Aclida.CLI.Recording.Restore (Diag.Diagnostic_List (Next.Checkpoint_Diag));
         Aclida.CLI.Translator_Failure.Set_Translator_Disabled (Next.Checkpoint_Guard);
      else
         Context.State := Before_State;
         Aclida.CLI.Recording.Restore (Before_Diag);
         Aclida.CLI.Translator_Failure.Set_Translator_Disabled (Before_Guard);
      end if;
      Settle (Next, Context);

      if First then
         Next.Recording := True;
         if Is_Handler then
            Next.Raised_Message :=
              (Stored =>
                 Aclida.UTF_8_Storage.To_Stored
                   (Handler_Raised_Text
                      (Context,
                       Aclida.UTF_8_Storage.Value (Exception_Name),
                       Aclida.UTF_8_Storage.Value (Exception_Text))));
         else
            Next.Raised_Message :=
              (Stored =>
                 Aclida.UTF_8_Storage.To_Stored
                   (Middleware_Raised_Text
                      (Context,
                       Aclida.UTF_8_Storage.Value (Exception_Name),
                       Aclida.UTF_8_Storage.Value (Exception_Text))));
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
      Before_Guard : constant Boolean := Aclida.CLI.Translator_Failure.Translator_Disabled;
      Failed       : Boolean := False;
      Name         : Aclida.UTF_8_Storage.Stored_String;
      Text         : Aclida.UTF_8_Storage.Stored_String;
   begin
      begin
         Middleware.all (Context, Next);
      exception
         when Driver_Fault =>
            raise;
         when Error : others =>
            --  Structural-coverage exemption: re-raise of a failure while a raise message is built: a translator
            --  failure is contained under the run's Fallback policy (root_command), so only a heap Storage_Error
            --  can reach this arm; no test can provoke it and this Off body is not analysed by GNATprove.
            pragma
              Annotate
                (Xcov,
                 Exempt_On,
                 "re-raise of a failure while a raise message is built: a translator failure is contained under the "
                   & "run's Fallback policy (root_command), so only a heap Storage_Error can reach this arm; no test "
                   & "can provoke it and this Off body is not analysed by GNATprove");
            if Next.Recording then
               raise;
            end if;
            pragma Annotate (Xcov, Exempt_Off);
            Failed := True;
            Name := Stored_Text (Ada.Exceptions.Exception_Name (Error));
            Text := Stored_Text (Ada.Exceptions.Exception_Message (Error));
      end;

      if Failed then
         Frame_Raised (Next, Context, Child, Before_State, Before_Diag, Before_Guard, False, Name, Text);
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
      Before_Guard : constant Boolean := Aclida.CLI.Translator_Failure.Translator_Disabled;
      Failed       : Boolean := False;
      Name         : Aclida.UTF_8_Storage.Stored_String;
      Text         : Aclida.UTF_8_Storage.Stored_String;
   begin
      begin
         Handler_Handle.Callbacks.Invoke (Next.Handler, Context);
      exception
         when Driver_Fault =>
            raise;
         when Error : others =>
            Failed := True;
            Name := Stored_Text (Ada.Exceptions.Exception_Name (Error));
            Text := Stored_Text (Ada.Exceptions.Exception_Message (Error));
      end;

      if Failed then
         Frame_Raised (Next, Context, Child, Before_State, Before_Diag, Before_Guard, True, Name, Text);
      else
         Frame_Done (Next, Context, Child);
      end if;
   end Run_Handler;

   procedure Proceed (Next : in out Chain; Context : in out Ctx.Execution_Context) is
      Caller : constant Mach.Token := Mach.Token_Of (Next.Run, Next.Run.Activation);
      Act    : Mach.Chain_Action;
   begin
      --  The continuation is the running frame's own token, so its liveness is not checked here:
      --  Chain_Next's precondition (Is_Live) is the check (llr_1_cmd.26, ADR-0042 § 3.3).
      Drive_Chain_Next (Next.Run, Caller, Obs.Observe (Context), Act);

      case Act.Kind is
         when Mach.Noop             =>
            --  One-shot: nothing changes, and the checkpoint is kept.
            return;

         when Mach.Chain_End        =>
            null;

         when Mach.Enter_Middleware =>
            Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
            --  The freeze the machine decided at this Next holds while the frame it enters runs (llr_1_cmd.34).
            Settle (Next, Context);
            Run_Middleware (Next, Context, Act.Frame);

         when Mach.Run_Handler      =>
            Ctx.Set_Phase (Context, Ctx.Phase_Handler);
            Settle (Next, Context);
            Run_Handler (Next, Context, Act.Frame);
      end case;

      --  The Next of this frame returns now: its checkpoint, then its freeze.
      Next.Checkpoint_State := Context.State;
      Next.Checkpoint_Diag := Diagnostic_Snapshot (Diag.Reported);
      Next.Checkpoint_Guard := Aclida.CLI.Translator_Failure.Translator_Disabled;
      Settle (Next, Context);

   end Proceed;

end Aclida.CLI.Middleware_Chain.Callbacks;
