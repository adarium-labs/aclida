-------------------------------------------------------------------------------
--  Aclida.CLI.Boundary_Cuts_Test_Seam - Test seam of the UTF-8 boundary predicate (U5c)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Boundary_Cuts. This
--  child of Aclida.CLI exists only in the test tree: the library does not ship
--  it. The pattern is that of Aclida.CLI.Failure_Cut_Test_Seam.

package Aclida.CLI.Boundary_Cuts_Test_Seam is

   --  Aclida.CLI.Boundary_Cuts.Is_Boundary, on a 1-based well-formed String
   --  and an Offset not past its end.
   function Is_Boundary (S : String; Offset : Natural) return Boolean;

end Aclida.CLI.Boundary_Cuts_Test_Seam;
