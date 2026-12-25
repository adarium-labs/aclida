-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Diagnostic_Token_Counts
  with SPARK_Mode => On
is
   use Aclida.UTF_8;

   function Count (S : String; B : Natural) return Natural
   is (if B = 0 then 0 elsif Octet_At (S, B - 1) in 16#80# .. 16#BF# then Count (S, B - 1) else Count (S, B - 1) + 1);

   procedure Lemma_Unfold (S : String; B : Natural) is null;

end Aclida.CLI.Diagnostic_Token_Counts;
