-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Text_Seam
  with SPARK_Mode
is

   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return Aclida.Errors.String_Error is
   begin
      return Aclida.Errors.Make_Error (Message);
   end Make_Error;

   function Message_Text (Octets : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      if Octets'Length <= Limit then
         return Aclida.UTF_8.Substitution.To_Well_Formed (Octets);
      elsif Aclida.UTF_8.Is_Well_Formed (Octets) then
         return Octets;
      else
         return OVERSIZED_MALFORMED_MESSAGE;
      end if;
   end Message_Text;

end Aclida.CLI.Text_Seam;
