-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam - Test seam of the diagnostic token cut (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Diagnostic_Token_Cuts;

package body Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam is

   function Capacity_Text (Unit : String; Limit : Natural) return String is
   begin
      return Aclida.CLI.Diagnostic_Token_Cuts.Capacity_Text (Unit, Limit);
   end Capacity_Text;

end Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam;
