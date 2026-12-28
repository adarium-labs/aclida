-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Terminal_Text_Test_Seam
  with SPARK_Mode => On
is

   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return
        Aclida.CLI.Text_Seam.Message_Text (String_Types.To_UTF_8 (Item), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   end To_Text;

end Aclida.CLI.Terminal_Text_Test_Seam;
