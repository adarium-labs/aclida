-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

package body Aclida_UTF8_Test_Text is

   function To_Latin_1 (Text : Aclida.UTF_8.UTF_8_String) return String is
      Points : constant Wide_Wide_String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Text);
      Result : String (1 .. Points'Length);
   begin
      for I in Points'Range loop
         if Wide_Wide_Character'Pos (Points (I)) <= 16#FF# then
            Result (I - Points'First + 1) := Character'Val (Wide_Wide_Character'Pos (Points (I)));
         else
            Result (I - Points'First + 1) := '?';
         end if;
      end loop;
      return Result;
   end To_Latin_1;

end Aclida_UTF8_Test_Text;
