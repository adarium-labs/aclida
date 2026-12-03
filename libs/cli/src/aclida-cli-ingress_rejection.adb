-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Ingress;
with String_Types; use String_Types;

package body Aclida.CLI.Ingress_Rejection is

   procedure Reject_Oversized
     (Stderr : in out Aclida.Terminal.Terminal; Usage : Aclida.Defaults.Exit_Code; Code : out Aclida.Defaults.Exit_Code)
   is
   begin
      Aclida.Terminal.Emit
        (Stderr,
         Aclida.Terminal.Append_Newline
           (Aclida.Terminal.Plain (To_String_Type (Aclida.CLI.Ingress.Oversized_Message))));
      Code := Usage;
   end Reject_Oversized;

end Aclida.CLI.Ingress_Rejection;
