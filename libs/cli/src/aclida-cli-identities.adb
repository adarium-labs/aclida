-------------------------------------------------------------------------------
--  Aclida.CLI.Identities - Root Identity Issuer (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Identities
  with SPARK_Mode, Refined_State => (Issuer_State => Last)
is

   -----------
   -- Issue --
   -----------

   procedure Issue (Id : out Root_Identity) with Refined_Global => (In_Out => Last) is
   begin
      Last := Last + 1;
      Id := Last;
   end Issue;

end Aclida.CLI.Identities;
