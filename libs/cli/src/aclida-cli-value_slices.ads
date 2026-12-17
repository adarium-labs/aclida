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
--  The text is the repaired text of an OS value (ADR-0045): it is well formed,
--  and it may be up to Aclida.Conversion.MAX_INPUT_LENGTH octets long (three
--  times the ingress limit at most). The walk over it is private to this unit:
--  it steps through the text with Aclida.UTF_8_Steps, one step per character,
--  and it does not call Aclida.OS_Ingress_Decoding, whose bound is the
--  decoding bound of Aclida.UTF_8.Substitution (a shorter text).
--
--  Boundary_After is the ghost model of the walk: the offset after a number of
--  characters, saturated at the end of S. Octets_Before_Scalars and
--  Scalar_Count run the walk; the proofs are in the child unit
--  Aclida.CLI.Value_Slices.Lemmas.

with Aclida.Conversion;
with Aclida.UTF_8;
with Aclida.UTF_8_Steps;

private package Aclida.CLI.Value_Slices
  with SPARK_Mode => On, Always_Terminates
is
   --  The contracts that name the ghost model are not executed (as in
   --  Aclida.OS_Ingress_Decoding); the preconditions are checked.
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   --  Offset Position is a character boundary of S: the end of S, or the
   --  start of a well-formed sequence.
   function Boundary (S : Aclida.UTF_8.UTF_8_String; Position : Natural) return Boolean
   is (Position = S'Length or else (Position < S'Length and then Aclida.UTF_8.Sequence_Width_At (S, Position) > 0))
   with Global => null;

   --  Ghost model of the walk: the offset after Scalars characters of S, from
   --  offset 0. A character takes one step of Aclida.UTF_8_Steps; the offset
   --  stays at the end of S once it is reached.
   --  The model is a function with a body and a defining postcondition, not an
   --  expression function: a proof uses one instance of the equation at a time.
   function Boundary_After (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Subprogram_Variant => (Decreases => Scalars),
     Post               =>
       (if Scalars = 0
        then Boundary_After'Result = 0
        else
          (declare
             Previous : constant Natural := Boundary_After (S, Scalars - 1);
           begin
             (if Previous >= S'Length
              then Boundary_After'Result = S'Length
              else Boundary_After'Result = Previous + Aclida.UTF_8_Steps.Step_Width (S, Previous))));

   --  The number of characters (scalars) of S.
   function Scalar_Count (S : Aclida.UTF_8.UTF_8_String) return Natural
   with Global => null, Pre => S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH, Post => Scalar_Count'Result <= S'Length;

   --  The octets of S between the boundaries Low and High, with lower bound
   --  1. Low = High gives the empty string.
   function Cut (S : Aclida.UTF_8.UTF_8_String; Low, High : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High),
     Post   =>
       Cut'Result'First = 1
       and then Cut'Result'Length = High - Low
       and then (if Low < High then Cut'Result = S (Low + 1 .. High));

   --  The offset of the boundary after the first Scalars characters of S: the
   --  boundary after them, or the end of S when S holds fewer characters.
   function Octets_Before_Scalars (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH,
     Post   =>
       Octets_Before_Scalars'Result = Boundary_After (S, Scalars) and then Boundary (S, Octets_Before_Scalars'Result);

   --  The characters Before to Through - 1 of S (zero-based character ranks),
   --  as octets with lower bound 1.
   function Scalar_Slice (S : Aclida.UTF_8.UTF_8_String; Before, Through : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
       and then Before <= Through
       and then Through <= Scalar_Count (S),
     Post   =>
       Scalar_Slice'Result'First = 1
       and then Scalar_Slice'Result'Length + Boundary_After (S, Before) = Boundary_After (S, Through)
       and then (declare
                   Low  : constant Natural := Boundary_After (S, Before);
                   High : constant Natural := Boundary_After (S, Through);
                 begin
                   (if Low < High then Scalar_Slice'Result = S (Low + 1 .. High)));

end Aclida.CLI.Value_Slices;
