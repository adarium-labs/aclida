-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Cuts of a well-formed UTF-8 text between two character boundaries, and the
--  octet offset of a character rank (private, pure SPARK, ADR-0045 section 4).
--
--  @description
--  A character boundary of a UTF_8_String S is a zero-based offset P, from 0
--  to S'Length, at which a well-formed sequence starts, or the end of S
--  (Boundary). Cut returns the octets between two boundaries as a string with
--  lower bound 1. Octets_Before_Scalars gives the boundary that follows a
--  number of characters (scalars) counted from the start, and Scalar_Slice
--  cuts the octets of a range of characters.
--
--  The proofs are in the child unit Aclida.CLI.Value_Slices.Lemmas: a cut of
--  well-formed text at two boundaries is well-formed, because each octet is
--  covered by its sequence, which starts inside the cut and ends before its
--  upper boundary (Lemma_Straddle).
--
--  Octets_Before_Scalars and Scalar_Slice call Aclida.OS_Ingress_Decoding,
--  proved in common, for the boundary walk; this unit does not modify it.

with Aclida.OS_Ingress_Decoding;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.CLI.Value_Slices
  with SPARK_Mode => On, Always_Terminates
is

   --  Offset Position is a character boundary of S: the end of S, or the
   --  start of a well-formed sequence.
   function Boundary (S : Aclida.UTF_8.UTF_8_String; Position : Natural) return Boolean
   is (Position = S'Length or else (Position < S'Length and then Aclida.UTF_8.Sequence_Width_At (S, Position) > 0))
   with Global => null;

   --  The octets of S between the boundaries Low and High, with lower bound
   --  1. Low = High gives the empty string.
   function Cut (S : Aclida.UTF_8.UTF_8_String; Low, High : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High),
     Post   =>
       Cut'Result'First = 1
       and then Cut'Result'Length = High - Low
       and then (if Low < High then Cut'Result = S (Low + 1 .. High));

   --  The number of octets of the first Scalars characters of S: the boundary
   --  after them, or the end of S when S holds fewer characters.
   function Octets_Before_Scalars (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   =>
       Octets_Before_Scalars'Result <= S'Length
       and then Octets_Before_Scalars'Result = Aclida.OS_Ingress_Decoding.Octets_Before (S, Scalars)
       and then Boundary (S, Octets_Before_Scalars'Result)
       and then (if Scalars = 0 then Octets_Before_Scalars'Result = 0);

   --  The characters Before to Through - 1 of S (zero-based character ranks),
   --  as octets with lower bound 1.
   function Scalar_Slice (S : Aclida.UTF_8.UTF_8_String; Before, Through : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Before <= Through
       and then Through <= Aclida.OS_Ingress_Decoding.Scalar_Count (S),
     Post   =>
       Scalar_Slice'Result'First = 1
       and then Scalar_Slice'Result'Length
                = Aclida.OS_Ingress_Decoding.Octets_Before (S, Through)
                  - Aclida.OS_Ingress_Decoding.Octets_Before (S, Before)
       and then (if Aclida.OS_Ingress_Decoding.Octets_Before (S, Before)
                   < Aclida.OS_Ingress_Decoding.Octets_Before (S, Through)
                 then
                   Scalar_Slice'Result
                   = S
                       (Aclida.OS_Ingress_Decoding.Octets_Before (S, Before)
                        + 1
                        .. Aclida.OS_Ingress_Decoding.Octets_Before (S, Through)));

end Aclida.CLI.Value_Slices;
