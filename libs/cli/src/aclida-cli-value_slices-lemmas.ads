-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas of Aclida.CLI.Value_Slices: the boundaries of a well-formed
--  text and the well-formedness of its cut at two boundaries (private, SPARK).
--
--  @description
--  Each lemma is ghost and proved by GNATprove; none is executed. The moves
--  are: a boundary is the start of a well-formed sequence (or the end), so a
--  step that starts before a boundary ends at or before it (Lemma_Straddle);
--  the octets of a cut keep their sequences, which therefore lie inside the
--  cut (Lemma_Covered); every offset of the cut is covered, so the cut is
--  well formed (Lemma_Slice_Well_Formed).

with Aclida.OS_Ingress_Decoding;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Boundaries;
with Aclida.UTF_8_Steps;

private package Aclida.CLI.Value_Slices.Lemmas
  with SPARK_Mode => On, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_Boundaries;
   use Aclida.UTF_8_Steps;

   --  A step that starts at Back octets before a boundary Position (Back from
   --  1 to 3) consumes at most Back octets in the well-formed sense: the
   --  sequence there is not longer than the distance to the boundary.
   procedure Lemma_Back_Bound (S : UTF_8_String; Position, Back : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Back in 1 .. 3 and then Back <= Position and then Position <= S'Length and then Is_Boundary (S, Position),
     Post   => Sequence_Width_At (S, Position - Back) <= Back;

   --  A boundary Position below the end is the start of a well-formed sequence.
   procedure Lemma_Boundary_Start (S : UTF_8_String; Position : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Position <= S'Length and then Is_Boundary (S, Position),
     Post   => Boundary (S, Position);

   --  The boundary Octets_Before (S, Scalars) is a character boundary of S.
   procedure Lemma_Boundary_Octets (S : UTF_8_String; Scalars : Natural)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Boundary (S, Aclida.OS_Ingress_Decoding.Octets_Before (S, Scalars));

   --  No step that starts before a boundary Bound runs past it: the step at
   --  Start, below Bound, ends at or before Bound.
   procedure Lemma_Straddle (S : UTF_8_String; Start, Bound : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Start < Bound and then Bound <= S'Length and then Boundary (S, Bound),
     Post   => Step_Width (S, Start) <= Bound - Start;

   --  The scalar range [Before, Through) cuts the decoding at two boundaries
   --  that are ordered.
   procedure Lemma_Scalar_Order (S : String; Before, Through : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Before <= Through
       and then Through <= Aclida.OS_Ingress_Decoding.Scalar_Count (S),
     Post   =>
       Aclida.OS_Ingress_Decoding.Octets_Before (S, Before) <= Aclida.OS_Ingress_Decoding.Octets_Before (S, Through);

   --  The offset Position of the cut S (Low + 1 .. High) is covered by a
   --  well-formed sequence of the cut.
   procedure Lemma_Covered (S : UTF_8_String; Low, High, Position : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High)
       and then Position < High - Low,
     Post   => Is_Covered (S (Low + 1 .. High), Position);

   --  The cover of Position is the sequence that starts Back octets before
   --  it, and it lies inside the cut.
   procedure Lemma_Back_Covered (S : UTF_8_String; Low, High, Position, Back : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High)
       and then Position < High - Low
       and then Back in 1 .. 3
       and then Back <= Low + Position
       and then Sequence_Width_At (S, Low + Position - Back) > Back,
     Post   => Is_Covered (S (Low + 1 .. High), Position);

   --  The cut of a well-formed text at two boundaries is well formed.
   procedure Lemma_Slice_Well_Formed (S : UTF_8_String; Low, High : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High),
     Post   => Is_Well_Formed (S (Low + 1 .. High));

end Aclida.CLI.Value_Slices.Lemmas;
