-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas of Aclida.CLI.Value_Slices: the boundaries of a well-formed
--  text, the walk model Boundary_After and the well-formedness of its cut at
--  two boundaries (private, SPARK).
--
--  @description
--  Each lemma is ghost and proved by GNATprove; none is executed. The moves
--  are: a boundary is the start of a well-formed sequence (or the end), so a
--  step that starts before a boundary ends at or before it (Lemma_Straddle);
--  the octets of a cut keep their sequences, which therefore lie inside the
--  cut (Lemma_Covered); every offset of the cut is covered, so the cut is
--  well formed (Lemma_Slice_Well_Formed). The walk model is a chain of
--  boundaries (Lemma_Model_Boundary), saturated at the end (Lemma_Stall), and
--  non-decreasing in the number of characters (Lemma_Monotone).

with Aclida.Conversion;
with Aclida.UTF_8;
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

   --  No step that starts before a boundary Bound runs past it: the step at
   --  Start, below Bound, ends at or before Bound.
   procedure Lemma_Straddle (S : UTF_8_String; Start, Bound : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Start < Bound and then Bound <= S'Length and then Boundary (S, Bound),
     Post   => Step_Width (S, Start) <= Bound - Start;

   --  The model offset after Scalars characters is a step boundary of S (the
   --  decoding boundary of Aclida.UTF_8_Boundaries).
   procedure Lemma_Model_Boundary (S : UTF_8_String; Scalars : Natural)
   with
     Ghost,
     Global             => null,
     Subprogram_Variant => (Decreases => Scalars),
     Post               => Is_Boundary (S, Boundary_After (S, Scalars));

   --  Once the model reaches the end of S, it stays there.
   procedure Lemma_Stall (S : UTF_8_String; Count, Scalars : Natural)
   with
     Ghost,
     Global             => null,
     Subprogram_Variant => (Decreases => Scalars - Count),
     Pre                => Count <= Scalars and then Boundary_After (S, Count) = S'Length,
     Post               => Boundary_After (S, Scalars) = S'Length;

   --  The model offset is at most the length of S.
   procedure Lemma_Model_Bound (S : UTF_8_String; Scalars : Natural)
   with
     Ghost,
     Global             => null,
     Subprogram_Variant => (Decreases => Scalars),
     Post               => Boundary_After (S, Scalars) <= S'Length;

   --  The model offset does not decrease as the number of characters grows.
   procedure Lemma_Monotone (S : UTF_8_String; Before, Through : Natural)
   with
     Ghost,
     Global             => null,
     Subprogram_Variant => (Decreases => Through),
     Pre                => Before <= Through,
     Post               => Boundary_After (S, Before) <= Boundary_After (S, Through);

   --  The cut of S (Low + 1 .. High) is covered at the offset Position: the
   --  cover is the sequence that starts there, or one that starts Back octets
   --  before and reaches past it, and it lies inside the cut.
   procedure Lemma_Covered (S : UTF_8_String; Low, High, Position : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'First = 1
       and then S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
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
       and then S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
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
       and then S'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
       and then Low <= High
       and then High <= S'Length
       and then Boundary (S, Low)
       and then Boundary (S, High),
     Post   => Is_Well_Formed (S (Low + 1 .. High));

end Aclida.CLI.Value_Slices.Lemmas;
