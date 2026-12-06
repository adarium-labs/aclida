-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The walk of the decoding of octets into well-formed UTF-8: its step
--  boundaries, and the scalars and octets emitted before each (ghost model).
--
--  @description
--  The decoding (Aclida.UTF_8_Steps) walks S from offset 0, one step at a
--  time, through the boundaries of S (Aclida.UTF_8_Boundaries) until the end
--  of S. Steps_To (S, B) is the number of steps from offset 0 to the boundary
--  B (the scalars decoded before B), Out_At (S, B) the number of octets they
--  emit. Both are defined in the body by recursion on the previous boundary
--  and are opaque to clients, which unfold them once through
--  Lemma_Unfold (the lemmas of Aclida.UTF_8_Walk.Lemmas): a client proof
--  follows the walk one step at a time, with no recursive definition in its
--  context (the definition of a recursive function makes the provers unfold
--  it without end).
--
--  Every entity is ghost and not executed (the assertion policy below);
--  GNATprove proves the lemmas.

with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Boundaries;
with Aclida.UTF_8_Steps;

private package Aclida.UTF_8_Walk
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8_Boundaries;
   use Aclida.UTF_8_Steps;

   --  The longest string whose emitted octets are counted (Out_At): three
   --  times its length is a Natural.
   MAX_LENGTH : constant Natural := Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   --  The number of steps of the walk from offset 0 to the boundary Offset.
   function Steps_To (S : String; Offset : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Offset <= S'Length and then Is_Boundary (S, Offset),
     Post               => Steps_To'Result <= Offset,
     Subprogram_Variant => (Decreases => Offset);

   --  The number of octets the steps of the walk before the boundary Offset
   --  emit.
   function Out_At (S : String; Offset : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => S'Length <= MAX_LENGTH and then Offset <= S'Length and then Is_Boundary (S, Offset),
     Post               => Out_At'Result <= 3 * Offset,
     Subprogram_Variant => (Decreases => Offset);

   --  The definitions of Steps_To and Out_At, unfolded once: no step
   --  before the boundary 0, and one step from the previous boundary.
   procedure Lemma_Unfold (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset <= S'Length and then Is_Boundary (S, Offset),
     Post   =>
       (if Offset = 0
        then Steps_To (S, Offset) = 0 and then (if S'Length <= MAX_LENGTH then Out_At (S, Offset) = 0)
        else
          Steps_To (S, Offset) = Steps_To (S, Previous (S, Offset)) + 1
          and then (if S'Length <= MAX_LENGTH
                    then Out_At (S, Offset) = Out_At (S, Previous (S, Offset)) + Emit_Width (S, Previous (S, Offset))));

end Aclida.UTF_8_Walk;
