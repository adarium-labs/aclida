-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_16_Walk.Model;

package body Aclida.UTF_16_Walk
  with SPARK_Mode
is
   --  The loops keep their invariants (proved); at run time they are not
   --  evaluated, which keeps the ghost model out of the execution cost.
   pragma
     Assertion_Policy
       (Ghost => Ignore, Post => Ignore, Loop_Invariant => Ignore, Loop_Variant => Ignore);

   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_16_Walk.Model;

   function Units_Of_Step (Units : Wide_String; Index : Natural) return Positive is
   begin
      if Is_Pair (Units, Index) then
         return 2;
      else
         return 1;
      end if;
   end Units_Of_Step;

   -----------------------------
   -- Lemma_Scalar_Octets --
   -----------------------------

   procedure Lemma_Scalar_Octets (Units : Wide_String; Index : Natural) is null;

   ------------------
   -- Scalar_Count --
   ------------------

   function Scalar_Count (Units : Wide_String) return Natural is
      Index : Natural := 0;
      Count : Natural := 0;
   begin
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Count <= Index);
         pragma Loop_Variant (Increases => Index);
         declare
            Step : constant Positive := Units_Of_Step (Units, Index);
         begin
            Index := Index + Step;
            Count := Count + 1;
         end;
      end loop;
      return Count;
   end Scalar_Count;

   --------------------
   -- Octets_Before --
   --------------------

   function Octets_Before (Units : Wide_String; Scalars : Natural) return Natural is
      Index  : Natural := 0;
      Octets : Natural := 0;
      Done   : Natural := 0;
   begin
      while Done < Scalars and then Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Octets + Raw_From (Units, Index) = Raw_From (Units, 0));
         pragma Loop_Variant (Increases => Index);
         Lemma_Unfold (Units, Index);
         Octets := Octets + Octets_Of_Step (Units, Index);
         Index := Index + Units_Of_Step (Units, Index);
         Done := Done + 1;
      end loop;
      return Octets;
   end Octets_Before;

   ----------
   -- Text --
   ----------

   function Text (Units : Wide_String) return Aclida.UTF_8.UTF_8_String is
      Total : Natural := 0;
      Index : Natural := 0;
   begin
      --  Measure: the raw octets of the whole walk.
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Total + Raw_From (Units, Index) = Raw_From (Units, 0));
         pragma Loop_Variant (Increases => Index);
         Lemma_Unfold (Units, Index);
         Total := Total + Octets_Of_Step (Units, Index);
         Index := Index + Units_Of_Step (Units, Index);
      end loop;

      declare
         Measured : constant Natural := Total;
         Result   : String (1 .. Measured) := [others => Character'First];
         Next     : Natural := 1;
      begin
         --  Fill: one scalar per step, each written in as many octets as it measured.
         Index := 0;
         while Index < Units'Length loop
            pragma Loop_Invariant (Index <= Units'Length);
            pragma Loop_Invariant (Next >= 1);
            pragma Loop_Invariant (Next - 1 + Raw_From (Units, Index) = Measured);
            pragma Loop_Variant (Increases => Index);
            Lemma_Unfold (Units, Index);
            Lemma_Scalar_Octets (Units, Index);
            Put (Scalar_Of_Step (Units, Index), Result, Next);
            Index := Index + Units_Of_Step (Units, Index);
         end loop;
         return Result;
      end;
   end Text;

end Aclida.UTF_16_Walk;
