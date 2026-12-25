-------------------------------------------------------------------------------
--  Aclida.CLI.Boundary_Cuts_Test_Seam - Test seam of the UTF-8 boundary predicate (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Boundary_Cuts;
with Aclida.UTF_8;

package body Aclida.CLI.Boundary_Cuts_Test_Seam is

   function Is_Boundary (S : String; Offset : Natural) return Boolean is
      Text : constant Aclida.UTF_8.UTF_8_String := S;
   begin
      return Aclida.CLI.Boundary_Cuts.Is_Boundary (Text, Offset);
   end Is_Boundary;

end Aclida.CLI.Boundary_Cuts_Test_Seam;
