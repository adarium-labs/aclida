-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas: the width of a sequence depends on its octets only (private,
--  SPARK, lot utf8-u3w W1).
--
--  @description
--  Aclida.UTF_8.Sequence_Width_At and the step of Aclida.UTF_8_WTF8_Steps
--  look at the octets of one sequence and at the end of the string. A
--  sequence that is valid in a string is the same sequence, with the same
--  width and the same code point, at any other place where the same octets
--  have room to follow. The lemmas are stated apart from their clients, whose
--  proofs then carry two facts instead of the table of Unicode Table 3-7.

with Aclida.UTF_8;
with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_Width_Lemmas
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The same well-formed sequence at another place keeps its width.
   procedure Lemma_Sequence_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S_Offset < S'Length
       and then T_Offset < T'Length
       and then Aclida.UTF_8.Sequence_Width_At (S, S_Offset) > 0
       and then Aclida.UTF_8.Sequence_Width_At (S, S_Offset) <= T'Length - T_Offset
       and then (for all Index in 0 .. Aclida.UTF_8.Sequence_Width_At (S, S_Offset) - 1 =>
                   Aclida.UTF_8.Octet_At (S, S_Offset + Index) = Aclida.UTF_8.Octet_At (T, T_Offset + Index)),
     Post   => Aclida.UTF_8.Sequence_Width_At (T, T_Offset) = Aclida.UTF_8.Sequence_Width_At (S, S_Offset);

   --  The same step of WTF-8 (a sequence or a surrogate triplet) at another place
   --  keeps its width, its code point and its triplet class.
   procedure Lemma_Step_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S_Offset < S'Length
       and then T_Offset < T'Length
       and then Aclida.UTF_8_WTF8_Steps.Width (S, S_Offset) > 0
       and then Aclida.UTF_8_WTF8_Steps.Width (S, S_Offset) <= T'Length - T_Offset
       and then (for all Index in 0 .. Aclida.UTF_8_WTF8_Steps.Width (S, S_Offset) - 1 =>
                   Aclida.UTF_8.Octet_At (S, S_Offset + Index) = Aclida.UTF_8.Octet_At (T, T_Offset + Index)),
     Post   =>
       Aclida.UTF_8_WTF8_Steps.Width (T, T_Offset) = Aclida.UTF_8_WTF8_Steps.Width (S, S_Offset)
       and then Aclida.UTF_8_WTF8_Steps.Code_Point (T, T_Offset) = Aclida.UTF_8_WTF8_Steps.Code_Point (S, S_Offset)
       and then Aclida.UTF_8_WTF8_Steps.Is_High_Triplet (T, T_Offset)
                = Aclida.UTF_8_WTF8_Steps.Is_High_Triplet (S, S_Offset)
       and then Aclida.UTF_8_WTF8_Steps.Is_Low_Triplet (T, T_Offset)
                = Aclida.UTF_8_WTF8_Steps.Is_Low_Triplet (S, S_Offset);

   --  Is_Covered written as the four offsets that can start the sequence.
   procedure Lemma_Covered_Cases (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length,
     Post   =>
       Aclida.UTF_8.Is_Covered (S, Offset)
       = (Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0
          or else (Offset >= 1 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 1) > 1)
          or else (Offset >= 2 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 2) > 2)
          or else (Offset >= 3 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 3) > 3));

   --  A step of WTF-8 is the minimal encoding of its code point: it has the
   --  width of the encoded length and the octets of the atom.
   procedure Lemma_Step_Is_Atom (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Aclida.UTF_8_WTF8_Steps.Width (S, Offset) > 0,
     Post   =>
       Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset) <= 16#10_FFFF#
       and then Aclida.UTF_8_WTF8_Steps.Width (S, Offset)
                = Aclida.UTF_8_WTF8_Steps.Encoded_Length (Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset))
       and then (for all Index in 0 .. Aclida.UTF_8_WTF8_Steps.Width (S, Offset) - 1 =>
                   Aclida.UTF_8.Octet_At (S, Offset + Index)
                   = Aclida.UTF_8.Octet_At
                       (Aclida.UTF_8_WTF8_Steps.Atom (Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset)), Index));

end Aclida.UTF_8_Width_Lemmas;
