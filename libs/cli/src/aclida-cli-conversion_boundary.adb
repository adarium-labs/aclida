-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Boundary - Whole-Value Conversion Seam (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Production body: the plain conversion, no state.  The test scenario
--  ACLIDA_CONVERSION_PROBE=enabled compiles libs/cli/probe instead of this file.

package body Aclida.CLI.Conversion_Boundary
  with SPARK_Mode => Off
is

   function To_Wide
     (Source : String_Type;
      Site   : String := GNAT.Source_Info.Source_Location) return Wide_Wide_String
   is
      pragma Unreferenced (Site);
   begin
      return To_Wide_Wide_String (Source);
   end To_Wide;

end Aclida.CLI.Conversion_Boundary;
