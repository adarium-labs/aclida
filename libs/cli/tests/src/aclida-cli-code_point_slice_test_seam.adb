-------------------------------------------------------------------------------
--  Aclida.CLI.Code_Point_Slice_Test_Seam - Test seam of the code-point slice
--  (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Code_Point_Slice;

package body Aclida.CLI.Code_Point_Slice_Test_Seam
  with SPARK_Mode => Off
is

   function Slice (Whole : String_Type; First, Last : Natural) return String_Type is
   begin
      return Aclida.CLI.Code_Point_Slice.Slice (Whole, First, Last);
   end Slice;

end Aclida.CLI.Code_Point_Slice_Test_Seam;
