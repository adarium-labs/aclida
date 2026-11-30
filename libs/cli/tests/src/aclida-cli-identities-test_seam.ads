-------------------------------------------------------------------------------
--  Aclida.CLI.Identities.Test_Seam - Issuer state seam for the tests (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Identities.Test_Seam
--
--  Purpose: Lets the test suite move the issuer to the edge of exhaustion
--           (MAX_IDENTITY cannot be reached by calling Issue) and put it
--           back. Test code only: part of the test project, never of the
--           library.
--
--  Requirements Coverage: none (test support).
--  SPARK Status: Not Applicable (test code).

package Aclida.CLI.Identities.Test_Seam is

   --  The issuer's last identity (the non-ghost twin of Last_Issued).
   function Current_Last_Issued return Root_Identity;

   --  Sets the issuer's last identity.
   procedure Set_Last_Issued (Value : Root_Identity);

end Aclida.CLI.Identities.Test_Seam;
