-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Equivalence - Ghost lemmas of prerequisite equality
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Prerequisites.Equivalence
--
--  Purpose: Ghost lemmas stating that Prerequisites_Equal is reflexive,
--  symmetric and transitive, as the SPARK formal vectors require of their "=".
--
--  Design Notes:
--    The formal vectors take Eq_Reflexive, Eq_Symmetric and Eq_Transitive as
--    generic formals, whose defaults are null. Without them the prover must
--    establish the equivalence on the whole case of Prerequisites_Equal at
--    once and runs out of steps. Each body here splits the proof by kind.
--
--  External Effects: None (ghost code).
--  Thread Safety:    Not applicable (ghost code).
--  SPARK Status:     Compatible surface; the bodies are proved by GNATprove.

package Aclida.CLI.Prerequisites.Equivalence
  with SPARK_Mode
is

   procedure Reflexive (X : Prerequisite_Definition)
   with Ghost, Post => Prerequisites_Equal (X, X);

   procedure Symmetric (X, Y : Prerequisite_Definition)
   with Ghost, Pre => Prerequisites_Equal (X, Y), Post => Prerequisites_Equal (Y, X);

   procedure Transitive (X, Y, Z : Prerequisite_Definition)
   with
     Ghost,
     Pre  => Prerequisites_Equal (X, Y) and then Prerequisites_Equal (Y, Z),
     Post => Prerequisites_Equal (X, Z);

end Aclida.CLI.Prerequisites.Equivalence;
