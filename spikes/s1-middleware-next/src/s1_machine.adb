-------------------------------------------------------------------------------
--  S1_Machine - Middleware chain run as a sans-IO state machine (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body S1_Machine
  with SPARK_Mode => On
is

   procedure Start (M : out Machine; Count : Middleware_Count; Has_Handler : Boolean; First : out Token) is
   begin
      M :=
        (Count       => Count,
         Has_Handler => Has_Handler,
         Entered     => 0,
         Activation  => 0,
         Gens        => [others => 0],
         Consumed    => [others => False],
         Snapshot    => [others => Clean],
         Checkpoint  => [others => Clean],
         Raised      => False,
         Raised_By   => 0,
         Status      => Clean);
      First := (Frame => 0, Gen => 0);
   end Start;

   procedure Next_Action (M : in out Machine; Tok : Token; Act : out Action) is
   begin
      Act := (Kind => Noop, Tok => (Frame => 0, Gen => 0));

      if M.Raised or else M.Consumed (Tok.Frame) then
         return;
      end if;
      M.Consumed (Tok.Frame) := True;

      if M.Entered < M.Count then
         M.Entered := M.Entered + 1;
         M.Activation := M.Entered;
         M.Snapshot (M.Entered) := M.Status;
         Act := (Kind => Enter_Middleware, Tok => (Frame => M.Entered, Gen => M.Gens (M.Entered)));

      elsif M.Has_Handler and then M.Entered = M.Count then
         M.Entered := M.Count + 1;
         M.Activation := M.Entered;
         M.Snapshot (M.Entered) := M.Status;
         Act := (Kind => Run_Handler, Tok => (Frame => M.Entered, Gen => M.Gens (M.Entered)));
      end if;
   end Next_Action;

   procedure Frame_Returned
     (M        : in out Machine;
      Tok      : Token;
      Result   : Frame_Result;
      Observed : Observed_Outcome;
      Restore  : out Restore_Choice) is
   begin
      --  The token dies with its frame, and the frame's caller runs again.
      M.Gens (Tok.Frame) := M.Gens (Tok.Frame) + 1;
      M.Activation := Tok.Frame - 1;

      if Result = Returned then
         Restore := Keep;
         if not M.Raised then
            M.Status := Observed;
         end if;
      else
         Restore := Restore_For (M, Tok.Frame);
         if not M.Raised then
            M.Status := Restored_Status (M, Tok.Frame);
            if M.Status = Clean then
               M.Status := Callback_Error;
            end if;
            M.Raised_By := Tok.Frame;
         end if;
         M.Raised := True;
      end if;

      M.Checkpoint (Tok.Frame - 1) := M.Status;
   end Frame_Returned;

   procedure Hook_Done (M : in out Machine; Result : Hook_Result) is
   begin
      if M.Status = Clean then
         case Result is
            when Hook_Ok       => null;
            when Hook_Rejected => M.Status := Error;
            when Hook_Raised   => M.Status := Callback_Error;
         end case;
      end if;
   end Hook_Done;

end S1_Machine;
