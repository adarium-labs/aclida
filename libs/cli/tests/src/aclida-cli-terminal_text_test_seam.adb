-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Terminal_Text_Test_Seam
  with SPARK_Mode => Off
is

   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Terminal_Seam.To_Text (Item);
   end To_Text;

end Aclida.CLI.Terminal_Text_Test_Seam;
