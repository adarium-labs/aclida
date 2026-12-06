-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  What it means for T to be the decoding of the octets S into well-formed
--  UTF-8 (ghost model of Aclida.UTF_8_Decoding.Decode).
--
--  @description
--  Decodes (S, T) states that T is the decoding of S: for every boundary P,
--  T holds from offset Out_At (S, P) the octets the step at P emits, and T
--  ends after the last one. It is stated position by position, with no
--  recursion, on the ghost model of the walk (Aclida.UTF_8_Walk), and is
--  opaque: clients use the lemmas below and those of
--  Aclida.UTF_8_Decoded.Properties.
--
--  Every entity is ghost and not executed (the assertion policy below);
--  GNATprove proves the lemmas.

with Aclida.UTF_8_Boundaries;
with Aclida.UTF_8_Steps;
with Aclida.UTF_8_Walk;

private package Aclida.UTF_8_Decoded
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8_Boundaries;
   use Aclida.UTF_8_Steps;
   use Aclida.UTF_8_Walk;

   --  T holds the octets that the steps at the boundaries before Offset emit,
   --  each at its place: for a boundary P < Offset, from offset Out_At (S, P),
   --  ending at most at Out_At (S, Offset), itself at most T'Length.
   function Decodes_Up_To (S, T : String; Offset : Natural) return Boolean
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_LENGTH and then Offset <= S'Length and then Is_Boundary (S, Offset);

   --  T is the decoding of S.
   function Decodes (S, T : String) return Boolean
   is (Is_Boundary (S, S'Length)
       and then T'Length = Out_At (S, S'Length)
       and then Decodes_Up_To (S, T, S'Length))
   with Ghost, Global => null, Pre => S'Length <= MAX_LENGTH;

   --  Nothing is decoded before the boundary 0.
   procedure Lemma_Decodes_Start (S, T : String)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_LENGTH and then Is_Boundary (S, 0) and then Out_At (S, 0) = 0,
     Post   => Decodes_Up_To (S, T, 0);

   --  The octets of the step at Offset, written at Out_At (S, Offset), extend
   --  the decoding to the next boundary.
   procedure Lemma_Decodes_Extend (S, T : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset < S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Offset + Step_Width (S, Offset))
       and then Out_At (S, Offset + Step_Width (S, Offset)) = Out_At (S, Offset) + Emit_Width (S, Offset)
       and then Out_At (S, Offset + Step_Width (S, Offset)) <= T'Length
       and then Decodes_Up_To (S, T, Offset)
       and then (for all D in 0 .. Emit_Width (S, Offset) - 1 =>
                   T (T'First + Out_At (S, Offset) + D) = Emit_Octet (S, Offset, D)),
     Post   => Decodes_Up_To (S, T, Offset + Step_Width (S, Offset));

   --  The decoding up to Offset depends only on the octets of T before
   --  Out_At (S, Offset).
   procedure Lemma_Decodes_Frame (S, Old_T, New_T : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset <= S'Length
       and then Is_Boundary (S, Offset)
       and then New_T'First = Old_T'First
       and then New_T'Length = Old_T'Length
       and then Decodes_Up_To (S, Old_T, Offset)
       and then (for all J in 0 .. Out_At (S, Offset) - 1 => New_T (New_T'First + J) = Old_T (Old_T'First + J)),
     Post   => Decodes_Up_To (S, New_T, Offset);

   --  What the decoding up to Offset says of the step at the boundary P.
   procedure Lemma_Decodes_Step (S, T : String; Offset, P : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset <= S'Length
       and then Is_Boundary (S, Offset)
       and then P < Offset
       and then Is_Boundary (S, P)
       and then Decodes_Up_To (S, T, Offset),
     Post   =>
       Out_At (S, Offset) <= T'Length
       and then Out_At (S, P) + Emit_Width (S, P) <= Out_At (S, Offset)
       and then (for all D in 0 .. Emit_Width (S, P) - 1 =>
                   T (T'First + Out_At (S, P) + D) = Emit_Octet (S, P, D));

end Aclida.UTF_8_Decoded;
