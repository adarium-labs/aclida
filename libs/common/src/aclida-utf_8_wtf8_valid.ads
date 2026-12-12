-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas: a string that satisfies Is_WTF_8 is a walk of valid steps
--  (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  Is_WTF_8 says that every octet is covered by a well-formed sequence or by a
--  surrogate triplet that starts at most three octets before it. The model of
--  Aclida.UTF_8_WTF8_Model walks the string from the start, one step at a
--  time, and needs each step to be one sequence or one triplet. The two agree
--  because the octets inside a sequence are continuation octets and the first
--  octet of a sequence is not: a step that ends at an offset leaves no earlier
--  sequence covering the offset, so the offset starts a sequence or a triplet.

with Aclida.UTF_8;
with Aclida.UTF_8_WTF8_Model;
with Aclida.UTF_8_WTF8_Predicate;
with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_WTF8_Valid
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The octets of a step after its first are continuation octets.
   procedure Lemma_Interior (S : String; Start, Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Start < S'Length
       and then Aclida.UTF_8_WTF8_Steps.Width (S, Start) > 0
       and then Index > 0
       and then Index < Aclida.UTF_8_WTF8_Steps.Width (S, Start),
     Post   => Aclida.UTF_8.Octet_At (S, Start + Index) in 16#80# .. 16#BF#;

   --  The first octet of a step is not a continuation octet.
   procedure Lemma_Lead (S : String; Start : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Start < S'Length and then Aclida.UTF_8_WTF8_Steps.Width (S, Start) > 0,
     Post   => Aclida.UTF_8.Octet_At (S, Start) not in 16#80# .. 16#BF#;

   --  A string that satisfies Is_WTF_8 is a walk of valid steps.
   procedure Lemma_Walk_Valid (S : String)
   with
     Ghost,
     Global => null,
     Pre    => Aclida.UTF_8_WTF8_Predicate.Satisfies (S),
     Post   => Aclida.UTF_8_WTF8_Model.Walk_Valid (S, 0);

end Aclida.UTF_8_WTF8_Valid;
