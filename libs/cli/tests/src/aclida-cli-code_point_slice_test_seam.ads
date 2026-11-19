-------------------------------------------------------------------------------
--  Aclida.CLI.Code_Point_Slice_Test_Seam - Test seam of the code-point slice
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Code_Point_Slice.Slice
--  (KI-046 L6).  This child of Aclida.CLI exists only in the test tree: the
--  library does not ship it.  A child of the private unit is treated as
--  private too (GNAT refuses the with: "private child unit"), so the seam
--  sits beside the unit, under Aclida.CLI, which the test project can name.
--  The pattern is that of Aclida.CLI.Help.Builder.Test_Seam.

with String_Types; use String_Types;

package Aclida.CLI.Code_Point_Slice_Test_Seam
  with SPARK_Mode => Off
is

   --  Aclida.CLI.Code_Point_Slice.Slice, unchanged.
   function Slice (Whole : String_Type; First, Last : Natural) return String_Type;

end Aclida.CLI.Code_Point_Slice_Test_Seam;
