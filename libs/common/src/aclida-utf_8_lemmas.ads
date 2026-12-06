-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Proof helpers of the well-formedness of UTF-8 octets (ghost procedures).
--
--  @description
--  The coverage lemmas that Aclida.UTF_8 and its children use to prove that
--  a sequence, a suffix or a concatenation stays well formed. They were the
--  private part of Aclida.UTF_8; they live in this private sibling of
--  Aclida.UTF_8 so that units outside the Aclida.UTF_8 hierarchy (the decoding
--  of raw OS values, ADR-0045 section 4) can use them too. The private part
--  of a package is not visible to its private siblings, so the lemmas are
--  declared here, in the visible part of a private unit.
--
--  Every procedure is ghost: it has no run-time effect, and its
--  postcondition is what the caller uses in its proof. The bodies are in
--  Aclida.UTF_8_Lemmas (body).

with Aclida.UTF_8;

private package Aclida.UTF_8_Lemmas
  with SPARK_Mode, Pure, Always_Terminates
is

   --  A well-formed sequence of A occurs at B_Offset in B when B holds the
   --  same octets there: it has the same width in B.
   procedure Lemma_Same_Width (A : String; A_Offset : Natural; B : String; B_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       A_Offset < A'Length
       and then B_Offset < B'Length
       and then Aclida.UTF_8.Sequence_Width_At (A, A_Offset) > 0
       and then Aclida.UTF_8.Sequence_Width_At (A, A_Offset) <= B'Length - B_Offset
       and then (for all D in 0 .. Aclida.UTF_8.Sequence_Width_At (A, A_Offset) - 1 =>
                   Aclida.UTF_8.Octet_At (A, A_Offset + D) = Aclida.UTF_8.Octet_At (B, B_Offset + D)),
     Post   => Aclida.UTF_8.Sequence_Width_At (B, B_Offset) = Aclida.UTF_8.Sequence_Width_At (A, A_Offset);

   --  An offset inside the well-formed sequence that starts at Start is
   --  covered.
   procedure Lemma_Covered_Inside (S : String; Start, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Start <= Offset
       and then Offset < S'Length
       and then Offset - Start < Aclida.UTF_8.Sequence_Width_At (S, Start),
     Post   => Aclida.UTF_8.Is_Covered (S, Offset);

   --  Coverage carries over to a string B that holds all the octets of A,
   --  starting at offset Shift.
   procedure Lemma_Covered_Transfer (A : String; B : String; Shift : Natural; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < A'Length
       and then Shift <= B'Length
       and then A'Length <= B'Length - Shift
       and then (for all D in 0 .. A'Length - 1 => Aclida.UTF_8.Octet_At (A, D) = Aclida.UTF_8.Octet_At (B, Shift + D))
       and then Aclida.UTF_8.Is_Covered (A, Offset),
     Post   => Aclida.UTF_8.Is_Covered (B, Shift + Offset);

   --  Self-synchronization: in a well-formed string, the offset that follows
   --  a well-formed sequence starts the next well-formed sequence.
   procedure Lemma_Next_Sequence (S : String; Start : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Start < S'Length
       and then Aclida.UTF_8.Sequence_Width_At (S, Start) > 0
       and then Aclida.UTF_8.Sequence_Width_At (S, Start) < S'Length - Start
       and then Aclida.UTF_8.Is_Covered (S, Start + Aclida.UTF_8.Sequence_Width_At (S, Start)),
     Post   => Aclida.UTF_8.Sequence_Width_At (S, Start + Aclida.UTF_8.Sequence_Width_At (S, Start)) > 0;

   --  A string that is exactly one well-formed sequence is well formed.
   procedure Lemma_Single_Sequence (T : String)
   with
     Ghost,
     Global => null,
     Pre    => T'Length > 0 and then Aclida.UTF_8.Sequence_Width_At (T, 0) = T'Length,
     Post   => Aclida.UTF_8.Is_Well_Formed (T);

end Aclida.UTF_8_Lemmas;
