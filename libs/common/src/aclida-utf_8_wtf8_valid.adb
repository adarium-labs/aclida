-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Width_Lemmas;

package body Aclida.UTF_8_WTF8_Valid
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_WTF8_Model;
   use Aclida.UTF_8_WTF8_Predicate;
   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_8_Width_Lemmas;

   procedure Lemma_Interior (S : String; Start, Index : Natural) is null;

   procedure Lemma_Lead (S : String; Start : Natural) is null;

   --  No step that starts before Offset reaches beyond Offset, when a step
   --  ends at Offset.
   procedure Lemma_No_Cover (S : String; Previous, Offset, Start : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset <= S'Length
       and then Previous < Offset
       and then Width (S, Previous) > 0
       and then Previous + Width (S, Previous) = Offset
       and then Start < Offset
       and then Width (S, Start) > 0,
     Post   => Start + Width (S, Start) <= Offset;

   procedure Lemma_No_Cover (S : String; Previous, Offset, Start : Natural) is
      pragma Unreferenced (Offset);
   begin
      Lemma_Lead (S, Start);
      Lemma_Lead (S, Previous);
      if Start > Previous then
         Lemma_Interior (S, Previous, Start - Previous);
      elsif Start < Previous and then Previous < Start + Width (S, Start) then
         Lemma_Interior (S, Start, Previous - Start);
      end if;
   end Lemma_No_Cover;

   --  The step that ends at Offset leaves a step to start there.
   procedure Lemma_Boundary (S : String; Previous, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Previous < Offset
       and then Width (S, Previous) > 0
       and then Previous + Width (S, Previous) = Offset
       and then Is_Accounted (S, Offset),
     Post   => Width (S, Offset) > 0;

   procedure Lemma_Boundary (S : String; Previous, Offset : Natural) is
   begin
      Lemma_Covered_Cases (S, Offset);
      if Offset >= 1 then
         if Sequence_Width_At (S, Offset - 1) > 0 then
            Lemma_No_Cover (S, Previous, Offset, Offset - 1);
         end if;
         if Is_Triplet_At (S, Offset - 1) then
            Lemma_No_Cover (S, Previous, Offset, Offset - 1);
         end if;
      end if;
      if Offset >= 2 then
         if Sequence_Width_At (S, Offset - 2) > 0 then
            Lemma_No_Cover (S, Previous, Offset, Offset - 2);
         end if;
         if Is_Triplet_At (S, Offset - 2) then
            Lemma_No_Cover (S, Previous, Offset, Offset - 2);
         end if;
      end if;
      if Offset >= 3 and then Sequence_Width_At (S, Offset - 3) > 0 then
         Lemma_No_Cover (S, Previous, Offset, Offset - 3);
      end if;
   end Lemma_Boundary;

   --  The walk of S from Offset is valid, when Offset is 0 or the end of a step.
   procedure Lemma_Walk_From (S : String; Previous, Offset : Natural)
   with
     Ghost,
     Global             => null,
     Pre                =>
       Satisfies (S)
       and then Offset <= S'Length
       and then (Offset = 0
                 or else (Previous < Offset
                          and then Width (S, Previous) > 0
                          and then Previous + Width (S, Previous) = Offset)),
     Post               => Walk_Valid (S, Offset),
     Subprogram_Variant => (Decreases => S'Length - Offset);

   procedure Lemma_Walk_From (S : String; Previous, Offset : Natural) is
   begin
      if Offset < S'Length then
         Lemma_Unfold (S, Offset);
         pragma Assert (Is_Accounted (S, Offset));
         if Offset > 0 then
            Lemma_Boundary (S, Previous, Offset);
         else
            Lemma_Covered_Cases (S, 0);
         end if;
         pragma Assert (Width (S, Offset) > 0);
         pragma Assert (Step_Width (S, Offset) = Width (S, Offset));
         Lemma_Walk_From (S, Offset, Offset + Step_Width (S, Offset));
      end if;
   end Lemma_Walk_From;

   procedure Lemma_Walk_Valid (S : String) is
   begin
      Lemma_Walk_From (S, 0, 0);
   end Lemma_Walk_Valid;

end Aclida.UTF_8_WTF8_Valid;
