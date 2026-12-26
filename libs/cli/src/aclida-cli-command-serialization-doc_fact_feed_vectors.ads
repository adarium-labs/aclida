-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors - Doc fact vector
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors
--
--  Purpose: Public instance of Ada.Containers.Vectors over Doc_Fact_Entry,
--  the documentation facts of a root command (ADR-0035).  Declared as a
--  library-level child of the serialization package, after the parent
--  specification has frozen Doc_Fact_Entry, so that Root_Command can hold a
--  vector of facts without redeclaring the instance.  Its element has private
--  texts: the instance is only legal once the parent's private part is seen,
--  which a child unit does.
--
--  Responsibilities:
--    * Provide the Vectors instance Doc_Fact_Feed_Vectors with the predefined
--      equality of Doc_Fact_Entry (no public subprogram is added).
--
--  Ancestry: Aclida.CLI.Command.Serialization (parent); the parent cannot
--  with this unit (no circular dependency), so its private Dump_Input keeps
--  its own instance.

pragma SPARK_Mode (On);

with Ada.Containers.Vectors;

package Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors is new
  Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Aclida.CLI.Command.Serialization.Doc_Fact_Entry);
