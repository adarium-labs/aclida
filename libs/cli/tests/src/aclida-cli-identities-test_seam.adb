-------------------------------------------------------------------------------
--  Aclida.CLI.Identities.Test_Seam - Issuer state seam for the tests (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Identities.Test_Seam is

   function Current_Last_Issued return Root_Identity
   is (Last);

   procedure Set_Last_Issued (Value : Root_Identity) is
   begin
      Last := Value;
   end Set_Last_Issued;

end Aclida.CLI.Identities.Test_Seam;
