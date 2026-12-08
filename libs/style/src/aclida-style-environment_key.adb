-------------------------------------------------------------------------------
--  Aclida.Style.Environment_Key - Detection-cache key of an environment value
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Style.Environment_Key
  with SPARK_Mode => Off
is

   function Key (Value : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value'Length <= Limit then
         return Aclida.UTF_8.Substitution.To_Well_Formed (Value);
      end if;
      return "";
   end Key;

end Aclida.Style.Environment_Key;
