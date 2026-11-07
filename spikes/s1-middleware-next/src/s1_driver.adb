-------------------------------------------------------------------------------
--  S1_Driver - Off driver of one middleware run (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;

package body S1_Driver
  with SPARK_Mode => Off
is

   use type M.Outcome;
   use Ada.Strings.Unbounded;

   function Img (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   procedure Apply (State : in out Run_State; Effect : Effect_Kind) is
   begin
      case Effect is
         when No_Effect   => null;
         when Set_Nonzero => State.Nonzero := True;
         when Set_Error   => State.Error := True;
         when Set_Both    =>
            State.Nonzero := True;
            State.Error := True;
      end case;
   end Apply;

   procedure Scripted (Next : in out Continuation) is
      Step : constant Behaviour := Next.Run.Script (Next.Tok.Frame);
   begin
      if Next.Tok.Frame = 1 and then Next.Run.Save_Token then
         Next.Run.Saved := Next.Tok;
      end if;

      Apply (Next.Run.Ctx, Step.Effect_Before);
      if Step.Raise_At = Raise_Before_Next then
         raise Scripted_Raise;
      end if;

      for Call in 1 .. Step.Next_Calls loop
         Proceed (Next);
      end loop;

      Apply (Next.Run.Ctx, Step.Effect_After);
      if Step.Raise_At = Raise_After_Next then
         raise Scripted_Raise;
      end if;
   end Scripted;

   --  Report the outcome of the frame just run to the core, and put back the
   --  context the core chooses. A raise met on a clean run is checked: the
   --  restored driver context must agree with the core's status.
   procedure Finish (Run : access Run_Record; Tok : M.Token; Failed : Boolean) is
      Restore       : M.Restore_Choice;
      Was_Raised    : constant Boolean := Run.Core.Raised;
      Handler_Frame : constant Boolean := Run.Core.Has_Handler and then Tok.Frame = Run.Core.Count + 1;
      Result        : constant M.Frame_Result := (if Failed then M.Raised else M.Returned);
   begin
      M.Frame_Returned (Run.Core, Tok, Result, Observed (Run.Ctx), Restore);

      case Restore is
         when M.Keep            => null;
         when M.From_Snapshot   => Run.Ctx := Run.Snap (Tok.Frame);
         when M.From_Checkpoint => Run.Ctx := Run.Chk (Tok.Frame);
      end case;
      Run.Chk (Tok.Frame - 1) := Run.Ctx;

      if Handler_Frame then
         Append (Run.Trace, (if Failed then " HX" else " HR"));
      else
         Append (Run.Trace, (if Failed then " X" else " R") & Img (Tok.Frame));
      end if;

      if Failed and then not Was_Raised then
         if Observed (Run.Ctx) /= (if Run.Core.Status = M.Callback_Error then M.Clean else Run.Core.Status) then
            raise Program_Error
              with "driver context disagrees with the core at frame " & Img (Tok.Frame);
         end if;
      end if;
   end Finish;

   procedure Call_Handler (Run : access Run_Record) is
   begin
      Apply (Run.Ctx, Run.Handler.Effect);
      if Run.Handler.Raises then
         raise Handler_Raise;
      end if;
   end Call_Handler;

   procedure Proceed (Next : in out Continuation) is
      Run : constant access Run_Record := Next.Run;
      Act : M.Action;
   begin
      --  An escaped or stale continuation: rejected, nothing runs.
      if not M.Is_Live (Run.Core, Next.Tok) then
         Run.Stale := Run.Stale + 1;
         return;
      end if;

      M.Next_Action (Run.Core, Next.Tok, Act);

      case Act.Kind is
         when M.Noop =>
            null;

         when M.Enter_Middleware =>
            Append (Run.Trace, " E" & Img (Act.Tok.Frame));
            Run.Snap (Act.Tok.Frame) := Run.Ctx;
            declare
               Child  : Continuation := (Run => Run, Tok => Act.Tok);
               Failed : Boolean := False;
            begin
               begin
                  Run.Mws (Act.Tok.Frame).all (Child);
               exception
                  when others => Failed := True;
               end;
               Finish (Run, Act.Tok, Failed);
            end;

         when M.Run_Handler =>
            Append (Run.Trace, " H");
            Run.Snap (Act.Tok.Frame) := Run.Ctx;
            declare
               Failed : Boolean := False;
            begin
               begin
                  Call_Handler (Run);
               exception
                  when others => Failed := True;
               end;
               Finish (Run, Act.Tok, Failed);
            end;
      end case;
   end Proceed;

   procedure Execute_Stage (Input : Stage_Input; Result : out Stage_Result) is
      Run      : aliased Run_Record;
      First    : M.Token;
      Hook_Saw : M.Outcome;
   begin
      Run.Mws := Input.Mws;
      Run.Script := Input.Script;
      Run.Handler := (Effect => Input.Handler.Effect, Raises => Input.Handler.Raises);
      Run.Save_Token := Input.Save_Token;
      M.Start (Run.Core, Input.Count, Input.Has_Handler, First);

      declare
         --  Unchecked_Access: the accessibility rule cannot see that the
         --  continuation does not outlive this call (trusted, see study).
         Stage_Entry : Continuation := (Run => Run'Unchecked_Access, Tok => First);
      begin
         Proceed (Stage_Entry);
      end;

      --  Post-handler hook. Under Execute_Command's pre-stage rule it does not
      --  run when the pre-prerequisite stage ended in an error or a raise.
      Hook_Saw := Run.Core.Status;
      if not (Input.Pre_Stage and then (Hook_Saw = M.Error or else Hook_Saw = M.Callback_Error)) then
         Append (Run.Trace, " P");
         Run.Hook_Runs := Run.Hook_Runs + 1;
         M.Hook_Done (Run.Core, Input.Hook);
      end if;

      if Input.Escape then
         declare
            Escaped : Continuation := (Run => Run'Unchecked_Access, Tok => Run.Saved);
         begin
            Proceed (Escaped);
         end;
      end if;

      Result :=
        (Status    => Run.Core.Status,
         Trace     => Run.Trace,
         Hook_Runs => Run.Hook_Runs,
         Hook_Saw  => Hook_Saw,
         Stale     => Run.Stale);
   end Execute_Stage;

end S1_Driver;
