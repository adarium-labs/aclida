-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Aclida.UTF_8.WTF_8.Is_WTF_8 written offset by offset, and its equivalence
--  with the public predicate (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  Is_WTF_8 asks, for each offset, whether a sequence covers it or a surrogate
--  triplet starts at the offset or at one of the two before it (an
--  existential over three offsets). The proofs of the units that build a
--  WTF-8 string step by step work with the three offsets written out, which
--  solvers handle better than the existential. This unit states that the two
--  are the same predicate. Its two lemmas are the only place where the
--  existential is introduced or eliminated: Alt-Ergo proves them (the project
--  file adds it for this unit), where cvc5 and Z3 do not.

with Aclida.UTF_8;
with Aclida.UTF_8.WTF_8;

private package Aclida.UTF_8_WTF8_Predicate
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  A surrogate triplet ED A0..BF 80..BF starts at Offset.
   function Is_Triplet_At (S : String; Offset : Natural) return Boolean
   is (Offset <= S'Length - 3
       and then Aclida.UTF_8.Octet_At (S, Offset) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#A0# .. 16#BF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 2) in 16#80# .. 16#BF#)
   with Ghost, Global => null, Pre => Offset < S'Length;

   --  A sequence covers Offset, or a surrogate triplet starts at it or at one
   --  of the two octets before it.
   function Is_Accounted (S : String; Offset : Natural) return Boolean
   is (Aclida.UTF_8.Is_Covered (S, Offset)
       or else Is_Triplet_At (S, Offset)
       or else (Offset >= 1 and then Is_Triplet_At (S, Offset - 1))
       or else (Offset >= 2 and then Is_Triplet_At (S, Offset - 2)))
   with Ghost, Global => null, Pre => Offset < S'Length;

   --  A high-surrogate triplet is immediately followed by a low-surrogate one at
   --  Offset.
   function Is_Joined_Pair (S : String; Offset : Natural) return Boolean
   is (S'Length >= 6
       and then Offset <= S'Length - 6
       and then Aclida.UTF_8.Octet_At (S, Offset) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#A0# .. 16#AF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 3) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 4) in 16#B0# .. 16#BF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 5) in 16#80# .. 16#BF#)
   with Ghost, Global => null, Pre => Offset < S'Length;

   --  The four octets of the pair rejection of Is_WTF_8 (its continuation octets
   --  are implied by Is_Accounted; see Lemma_Reduced_Not_Pair).
   function Is_Reduced_Pair (S : String; Offset : Natural) return Boolean
   is (S'Length >= 6
       and then Offset <= S'Length - 6
       and then Aclida.UTF_8.Octet_At (S, Offset) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#A0# .. 16#AF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 3) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 4) in 16#B0# .. 16#BF#)
   with Ghost, Global => null, Pre => Offset < S'Length;

   --  Is_WTF_8 with the three offsets written out.
   function Satisfies (S : String) return Boolean
   is (S'Length = 0
       or else ((for all Offset in Natural range 0 .. S'Length - 1 => Is_Accounted (S, Offset))
                and then (for all Offset in Natural range 0 .. S'Length - 1 => not Is_Joined_Pair (S, Offset))))
   with Ghost, Global => null;

   --  The three offsets written out hold when the existential of Is_WTF_8 does
   --  (one offset of it).
   procedure Lemma_Triplet_Offset (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then (Is_Triplet_At (S, Offset)
                 or else (Offset >= 1 and then Is_Triplet_At (S, Offset - 1))
                 or else (Offset >= 2 and then Is_Triplet_At (S, Offset - 2))),
     Post   =>
       (for some Back in Natural range 0 .. 2 =>
          Back <= Offset
          and then Offset - Back <= S'Length - 3
          and then Aclida.UTF_8.Octet_At (S, Offset - Back) = 16#ED#
          and then Aclida.UTF_8.Octet_At (S, Offset - Back + 1) in 16#A0# .. 16#BF#
          and then Aclida.UTF_8.Octet_At (S, Offset - Back + 2) in 16#80# .. 16#BF#);

   --  No reduced pair starts at Offset when Satisfies holds: the surrogate
   --  triplets of its two leads are forced, so the full pair would be joined.
   procedure Lemma_Reduced_Not_Pair (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Satisfies (S),
     Post   => not Is_Reduced_Pair (S, Offset);

   --  Is_WTF_8 holds when the three offsets written out do.
   procedure Lemma_Satisfies (S : String)
   with Ghost, Global => null, Pre => Satisfies (S), Post => Aclida.UTF_8.WTF_8.Is_WTF_8 (S);

   --  The existential of Is_WTF_8 gives the three offsets written out (one offset).
   procedure Lemma_Accounted_Offset (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then (Aclida.UTF_8.Is_Covered (S, Offset)
                 or else (for some Back in Natural range 0 .. 2 =>
                            Back <= Offset
                            and then Offset - Back <= S'Length - 3
                            and then Aclida.UTF_8.Octet_At (S, Offset - Back) = 16#ED#
                            and then Aclida.UTF_8.Octet_At (S, Offset - Back + 1) in 16#A0# .. 16#BF#
                            and then Aclida.UTF_8.Octet_At (S, Offset - Back + 2) in 16#80# .. 16#BF#)),
     Post   => Is_Accounted (S, Offset);

   --  The three offsets written out hold when Is_WTF_8 does.
   procedure Lemma_Of_Is_WTF_8 (S : String)
   with Ghost, Global => null, Pre => Aclida.UTF_8.WTF_8.Is_WTF_8 (S), Post => Satisfies (S);

   --  Is_WTF_8 is the three offsets written out, for every string: the two
   --  lemmas above, one for each direction.
   procedure Lemma_Is_WTF_8_Iff_Satisfies (S : String)
   with
     Ghost,
     Global => null,
     --@covers llr_8_parse.72
     Post   => Aclida.UTF_8.WTF_8.Is_WTF_8 (S) = Satisfies (S);

end Aclida.UTF_8_WTF8_Predicate;
