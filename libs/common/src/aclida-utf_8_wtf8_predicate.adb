-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_WTF8_Predicate
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   procedure Lemma_Triplet_Offset (S : String; Offset : Natural) is null;

   procedure Lemma_Reduced_Not_Pair (S : String; Offset : Natural) is
   begin
      if Is_Reduced_Pair (S, Offset) then
         --  The lead ED A0 (resp. ED B0) at Offset (resp. Offset + 3) is covered by
         --  no sequence, so it is accounted only by a triplet starting there.
         pragma Assert (not Aclida.UTF_8.Is_Covered (S, Offset));
         pragma Assert (Is_Accounted (S, Offset));
         pragma Assert (Aclida.UTF_8.Octet_At (S, Offset + 2) in 16#80# .. 16#BF#);
         pragma Assert (not Aclida.UTF_8.Is_Covered (S, Offset + 3));
         pragma Assert (Is_Accounted (S, Offset + 3));
         pragma Assert (Aclida.UTF_8.Octet_At (S, Offset + 5) in 16#80# .. 16#BF#);
         pragma Assert (Is_Joined_Pair (S, Offset));
         pragma Assert (not Is_Joined_Pair (S, Offset));
      end if;
   end Lemma_Reduced_Not_Pair;

   procedure Lemma_Satisfies (S : String) is
   begin
      if S'Length > 0 then
         for Offset in Natural range 0 .. S'Length - 1 loop
            if not Aclida.UTF_8.Is_Covered (S, Offset) then
               Lemma_Triplet_Offset (S, Offset);
            end if;
            Lemma_Reduced_Not_Pair (S, Offset);
            pragma
              Loop_Invariant
                (for all Index in Natural range 0 .. Offset => not Is_Reduced_Pair (S, Index));
            pragma
              Loop_Invariant
                (for all Index in Natural range 0 .. Offset =>
                   Aclida.UTF_8.Is_Covered (S, Index)
                   or else (for some Back in Natural range 0 .. 2 =>
                              Back <= Index
                              and then Index - Back <= S'Length - 3
                              and then Aclida.UTF_8.Octet_At (S, Index - Back) = 16#ED#
                              and then Aclida.UTF_8.Octet_At (S, Index - Back + 1) in 16#A0# .. 16#BF#
                              and then Aclida.UTF_8.Octet_At (S, Index - Back + 2) in 16#80# .. 16#BF#));
         end loop;
      end if;
   end Lemma_Satisfies;

   procedure Lemma_Accounted_Offset (S : String; Offset : Natural) is null;

   procedure Lemma_Of_Is_WTF_8 (S : String) is
   begin
      if S'Length > 0 then
         for Offset in Natural range 0 .. S'Length - 1 loop
            Lemma_Accounted_Offset (S, Offset);
            pragma Loop_Invariant (for all Index in Natural range 0 .. Offset => Is_Accounted (S, Index));
         end loop;
      end if;
   end Lemma_Of_Is_WTF_8;

   procedure Lemma_Is_WTF_8_Iff_Satisfies (S : String) is
   begin
      if Satisfies (S) then
         Lemma_Satisfies (S);
      elsif Aclida.UTF_8.WTF_8.Is_WTF_8 (S) then
         Lemma_Of_Is_WTF_8 (S);
      end if;
   end Lemma_Is_WTF_8_Iff_Satisfies;

end Aclida.UTF_8_WTF8_Predicate;
