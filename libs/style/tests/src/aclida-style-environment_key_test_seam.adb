-------------------------------------------------------------------------------
--  Aclida.Style.Environment_Key_Test_Seam - test-only view of the environment key
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.Style.Environment_Key;

package body Aclida.Style.Environment_Key_Test_Seam
  with SPARK_Mode => Off
is

   function Key (Value : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.Style.Environment_Key.Key (Value, Limit);
   end Key;

end Aclida.Style.Environment_Key_Test_Seam;
