-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Walk.Lemmas
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   ----------------------
   -- Lemma_Walk_Start --
   ----------------------

   procedure Lemma_Walk_Start (S : String) is
   begin
      Aclida.UTF_8_Boundaries.Lemma_Ends (S);
      Lemma_Unfold (S, 0);
   end Lemma_Walk_Start;

   ---------------------
   -- Lemma_Walk_Next --
   ---------------------

   procedure Lemma_Walk_Next (S : String; Offset : Natural) is
      Next : constant Natural := Offset + Step_Width (S, Offset);
   begin
      Lemma_Next_Boundary (S, Offset);
      declare
         Start : constant Natural := Previous (S, Next);
      begin
         if Start < Offset then
            Lemma_No_Straddle (S, Start, Offset);
         elsif Start > Offset then
            Lemma_No_Straddle (S, Offset, Start);
         end if;
         pragma Assert (Start = Offset);
      end;
      Lemma_Unfold (S, Next);
      pragma Assert (Next <= S'Length);
      pragma Assert (Steps_To (S, Next) = Steps_To (S, Offset) + 1);
      if S'Length <= MAX_LENGTH then
         pragma Assert (Out_At (S, Next) = Out_At (S, Offset) + Emit_Width (S, Offset));
      end if;
   end Lemma_Walk_Next;

   --------------------------
   -- Lemma_Steps_Increase --
   --------------------------

   procedure Lemma_Steps_Increase (S : String; Offset, Later : Natural) is
      Current : Natural;
   begin
      Lemma_No_Straddle (S, Offset, Later);
      Lemma_Walk_Next (S, Offset);
      Current := Offset + Step_Width (S, Offset);
      while Current < Later loop
         pragma Loop_Invariant (Current in Offset + 1 .. Later);
         pragma Loop_Invariant (Is_Boundary (S, Current));
         pragma Loop_Invariant (Steps_To (S, Offset) < Steps_To (S, Current));
         pragma Loop_Variant (Increases => Current);
         Lemma_No_Straddle (S, Current, Later);
         Lemma_Walk_Next (S, Current);
         Current := Current + Step_Width (S, Current);
      end loop;
   end Lemma_Steps_Increase;

   ------------------------
   -- Lemma_Out_Increase --
   ------------------------

   procedure Lemma_Out_Increase (S : String; Offset, Later : Natural) is
      Current : Natural := Offset;
   begin
      while Current < Later loop
         pragma Loop_Invariant (Current in Offset .. Later);
         pragma Loop_Invariant (Is_Boundary (S, Current));
         pragma Loop_Invariant (Out_At (S, Offset) <= Out_At (S, Current));
         pragma Loop_Variant (Increases => Current);
         Lemma_No_Straddle (S, Current, Later);
         Lemma_Walk_Next (S, Current);
         Current := Current + Step_Width (S, Current);
      end loop;
   end Lemma_Out_Increase;

end Aclida.UTF_8_Walk.Lemmas;
