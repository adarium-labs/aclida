-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Vectors - Bounded vectors of prerequisites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Prerequisites.Vectors
--
--  Purpose: The SPARK formal vector of prerequisites, instantiated over
--  Prerequisite_Definition with the equality Prerequisites_Equal.
--
--  Design Notes:
--    The instance cannot sit in the visible part of Aclida.CLI.Prerequisites:
--    Prerequisite_Definition is private there, and an instance needs its full
--    view. A child unit sees the private part of its parent.
--
--  External Effects: None
--  Thread Safety:    Not thread-safe; intended for single-command execution.
--  SPARK Status:     Compatible surface (generic instance of the SPARK formal vectors).

with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Prerequisites.Equivalence;

package Aclida.CLI.Prerequisites.Vectors
  with SPARK_Mode
is

   package Prerequisite_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type    => Positive,
        Element_Type  => Prerequisite_Definition,
        "="           => Prerequisites_Equal,
        Eq_Reflexive  => Aclida.CLI.Prerequisites.Equivalence.Reflexive,
        Eq_Symmetric  => Aclida.CLI.Prerequisites.Equivalence.Symmetric,
        Eq_Transitive => Aclida.CLI.Prerequisites.Equivalence.Transitive);

   subtype Prerequisite_Vector is Prerequisite_Vectors.Vector;

end Aclida.CLI.Prerequisites.Vectors;
