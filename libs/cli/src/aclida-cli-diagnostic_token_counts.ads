-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The code points of the first octets of a UTF-8 text (private, SPARK, ghost).
--
--  @description
--  Count is the number of octets of a prefix that are not continuation octets
--  (16#80# .. 16#BF#): the code points of a well-formed text. Its definition is
--  recursive and lives in the body of this small unit alone: the proofs of
--  Aclida.CLI.Diagnostic_Token_Cuts do not carry it, and reach it through
--  Lemma_Unfold, one step at a time.

with Aclida.UTF_8;

private package Aclida.CLI.Diagnostic_Token_Counts
  with SPARK_Mode => On, Always_Terminates
is

   --  The number of code points in the first B octets of S: the octets that
   --  are not continuation octets.
   function Count (S : String; B : Natural) return Natural
   with Ghost, Global => null, Pre => B <= S'Length, Post => Count'Result <= B, Subprogram_Variant => (Decreases => B);

   --  The definition of Count, unfolded once.
   procedure Lemma_Unfold (S : String; B : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => B <= S'Length,
     Post   =>
       (if B = 0
        then Count (S, B) = 0
        elsif Aclida.UTF_8.Octet_At (S, B - 1) in 16#80# .. 16#BF#
        then Count (S, B) = Count (S, B - 1)
        else Count (S, B) = Count (S, B - 1) + 1);

end Aclida.CLI.Diagnostic_Token_Counts;
