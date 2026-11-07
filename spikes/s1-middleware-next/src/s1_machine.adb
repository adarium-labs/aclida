-------------------------------------------------------------------------------
--  S1_Machine - Middleware chain run as a sans-IO state machine (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body S1_Machine
  with SPARK_Mode => On
is

   procedure Start
     (M : out Machine; Count : Middleware_Count; Has_Handler : Boolean; Initial : Observed_Outcome; First : out Token)
   is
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
         Observed    => Initial,
         Raised      => False,
         Raised_By   => 0);
      First := (Frame => 0, Gen => 0);
   end Start;

   procedure Next_Action (M : in out Machine; Tok : Token; Act : out Action) is
   begin
      Act := (Kind => Noop, Tok => Tok);

      if M.Raised or else M.Consumed (Tok.Frame) then
         return;
      end if;
      M.Consumed (Tok.Frame) := True;

      if M.Entered < M.Count then
         M.Entered := M.Entered + 1;
         M.Activation := M.Entered;
         M.Snapshot (M.Entered) := M.Observed;
         Act := (Kind => Enter_Middleware, Tok => (Frame => M.Entered, Gen => M.Gens (M.Entered)));

      elsif M.Has_Handler and then M.Entered = M.Count then
         M.Entered := M.Count + 1;
         M.Activation := M.Entered;
         M.Snapshot (M.Entered) := M.Observed;
         Act := (Kind => Run_Handler, Tok => (Frame => M.Entered, Gen => M.Gens (M.Entered)));

      else
         --  Nothing left: this Proceed ends here, and its checkpoint is the
         --  summary now (main: Proceed writes the checkpoint on every path).
         M.Checkpoint (Tok.Frame) := M.Observed;
         Act := (Kind => Chain_End, Tok => Tok);
      end if;
   end Next_Action;

   procedure Frame_Returned
     (M           : in out Machine;
      Tok         : Token;
      Result      : Frame_Result;
      Observed_In : Observed_Outcome;
      Restore     : out Restore_Choice)
   is
   begin
      --  The token dies with its frame, and the caller runs again.
      M.Gens (Tok.Frame) := M.Gens (Tok.Frame) + 1;
      M.Activation := Tok.Frame - 1;

      if Result = Returned then
         Restore := Keep;
         M.Observed := Observed_In;
      else
         Restore := Restore_For (M, Tok.Frame);
         M.Observed := Restored_Observed (M, Tok.Frame);
         if not M.Raised then
            M.Raised_By := Tok.Frame;
         end if;
         M.Raised := True;
      end if;

      M.Checkpoint (Tok.Frame - 1) := M.Observed;
   end Frame_Returned;

   procedure Stage_Done (M : in out Machine; Observed_In : Observed_Outcome; Kind : out Chain_Kind) is
   begin
      M.Observed := Observed_In;
      Kind := Chain_Kind_Of (M.Raised, Observed_In);
   end Stage_Done;

end S1_Machine;
