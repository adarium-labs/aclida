-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Context_Impl.Vectors - Formal vector of hook context entries
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Context_Impl.Vectors
--
--  Purpose: The formal vector of hook context entries, instantiated here as a
--  child of Aclida.CLI.Hook_Context_Impl, which sees the full type of the
--  entry in its private part (ADR-0045 U5e, A-U5e-7.1).

with SPARK.Containers.Formal.Vectors;

package Aclida.CLI.Hook_Context_Impl.Vectors is new
  SPARK.Containers.Formal.Vectors
    (Index_Type   => Positive,
     Element_Type => Aclida.CLI.Hook_Context_Impl.Entry_Type,
     "="          => Aclida.CLI.Hook_Context_Impl.Entry_Equal);
