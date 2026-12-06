-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The step boundaries of the decoding of octets into well-formed UTF-8, as a
--  local property of the octets (ghost model).
--
--  @description
--  The decoding (Aclida.UTF_8_Steps) walks S from offset 0, one step at a
--  time, until the end of S. The offsets it stops at are the boundaries of
--  S. A boundary is a local property, with no reference to the walk: an
--  offset is a boundary when no step that starts one to three octets before
--  it runs past it. This works because a step longer than one octet starts
--  with a lead octet and goes on with continuation octets only: a lead octet
--  is always a boundary, and the step that starts there covers the
--  continuation octets that follow it. So the walk stops at 0, the step at a
--  boundary ends at the next boundary (Lemma_Next_Boundary) and no step runs
--  past a boundary (Lemma_No_Straddle). Since it is local, the boundaries of a
--  slice of S cut at two boundaries are those of S, shifted.
--
--  Is_Boundary is opaque: clients reach its definition through
--  Lemma_Boundary_Back only. Every entity is ghost and not executed (the
--  assertion policy below); GNATprove proves the lemmas.

with Aclida.UTF_8_Steps;

private package Aclida.UTF_8_Boundaries
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8_Steps;

   --  Offset is a boundary of S: no step that starts one to three octets
   --  before it runs past it.
   function Is_Boundary (S : String; Offset : Natural) return Boolean
   with Ghost, Global => null, Pre => Offset <= S'Length;

   --  The definition of a boundary, at one offset before it.
   procedure Lemma_Boundary_Back (S : String; Offset, Back : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset <= S'Length and then Is_Boundary (S, Offset) and then Back in 1 .. Natural'Min (3, Offset),
     Post   => Step_Width (S, Offset - Back) <= Back;

   --  0 and S'Length are boundaries.
   procedure Lemma_Ends (S : String)
   with Ghost, Global => null, Post => Is_Boundary (S, 0) and then Is_Boundary (S, S'Length);

   --  The step at a boundary ends at a boundary.
   procedure Lemma_Next_Boundary (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Is_Boundary (S, Offset),
     Post   => Is_Boundary (S, Offset + Step_Width (S, Offset));

   --  A step that starts at a boundary does not run past a later boundary.
   procedure Lemma_No_Straddle (S : String; Offset, Later : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < Later
       and then Later <= S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Later),
     Post   => Step_Width (S, Offset) <= Later - Offset;

   --  The boundary before the boundary Offset: the start of the step that
   --  ends at Offset.
   function Previous (S : String; Offset : Natural) return Natural
   with
     Ghost,
     Global => null,
     Pre    => Offset in 1 .. S'Length and then Is_Boundary (S, Offset),
     Post   =>
       Previous'Result < Offset
       and then Is_Boundary (S, Previous'Result)
       and then Previous'Result + Step_Width (S, Previous'Result) = Offset;

end Aclida.UTF_8_Boundaries;
