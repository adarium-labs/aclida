-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The walk of the decoding through the boundaries, one step at a time
--  (ghost lemmas over Aclida.UTF_8_Walk).
--
--  @description
--  The lemmas a client proof uses to follow the walk: it starts at the
--  boundary 0 with no step, each step ends at the next boundary one scalar
--  and Emit_Width octets further, and a later boundary is more steps away.
--  Steps_To and Out_At are opaque here (unfolded once by Lemma_Unfold).
--
--  Every entity is ghost and not executed (the assertion policy below);
--  GNATprove proves the lemmas.

package Aclida.UTF_8_Walk.Lemmas
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The walk starts at the boundary 0 and ends at the boundary S'Length.
   procedure Lemma_Walk_Start (S : String)
   with
     Ghost,
     Global => null,
     Post   =>
       Is_Boundary (S, 0)
       and then Is_Boundary (S, S'Length)
       and then Steps_To (S, 0) = 0
       and then (if S'Length <= MAX_LENGTH then Out_At (S, 0) = 0);

   --  The step at a boundary ends at the next boundary, one scalar and
   --  Emit_Width octets further.
   procedure Lemma_Walk_Next (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Is_Boundary (S, Offset),
     Post   =>
       Is_Boundary (S, Offset + Step_Width (S, Offset))
       and then Steps_To (S, Offset + Step_Width (S, Offset)) = Steps_To (S, Offset) + 1
       and then (if S'Length <= MAX_LENGTH
                 then Out_At (S, Offset + Step_Width (S, Offset)) = Out_At (S, Offset) + Emit_Width (S, Offset));

   --  The walk reaches every boundary in order: a later boundary is more
   --  steps away from offset 0.
   procedure Lemma_Steps_Increase (S : String; Offset, Later : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < Later
       and then Later <= S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Later),
     Post   => Steps_To (S, Offset) < Steps_To (S, Later);

   --  A later boundary has at least as many octets emitted before it.
   procedure Lemma_Out_Increase (S : String; Offset, Later : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset <= Later
       and then Later <= S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Later),
     Post   => Out_At (S, Offset) <= Out_At (S, Later);

end Aclida.UTF_8_Walk.Lemmas;
