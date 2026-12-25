-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam - Test seam of the diagnostic token cut (U5c)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Diagnostic_Token_Cuts.
--  This child of Aclida.CLI exists only in the test tree: the library does not
--  ship it. The pattern is that of Aclida.CLI.Failure_Cut_Test_Seam.

package Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam is

   --  Aclida.CLI.Diagnostic_Token_Cuts.Capacity_Text: the diagnostic of an
   --  exhausted capacity, for an ASCII Unit of at most 24 octets.
   function Capacity_Text (Unit : String; Limit : Natural) return String;

end Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam;
