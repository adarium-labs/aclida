-------------------------------------------------------------------------------
--  Aclida.CLI.Generic_Identities - Identity Issuer (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Generic_Identities
  with SPARK_Mode, Refined_State => (Issuer_State => Last)
is

   --  The issuer's state: in the body, out of reach of every other unit.
   Last : Root_Identity := NO_IDENTITY;

   -----------------
   -- Last_Issued --
   -----------------

   function Last_Issued return Root_Identity
   is (Last)
   with Refined_Global => Last;

   -----------
   -- Issue --
   -----------

   procedure Issue (Id : out Root_Identity) with Refined_Global => (In_Out => Last) is
   begin
      Last := Last + 1;
      Id := Last;
   end Issue;

end Aclida.CLI.Generic_Identities;
