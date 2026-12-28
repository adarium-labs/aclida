-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8_Storage;

package body Aclida.CLI.String_Type_Text
  with SPARK_Mode
is

   function To_UTF_8_Text (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Ada.Strings.Unbounded.To_String (Item));
   end To_UTF_8_Text;

   function Message_Text_Of (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
      Text : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Text_Seam.Message_Text
          (Ada.Strings.Unbounded.To_String (Item), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   begin
      --  The storage returns its octets with lower bound 1 (Message_Text keeps the bounds of its argument).
      return Aclida.UTF_8_Storage.Value (Aclida.UTF_8_Storage.To_Stored (Text));
   end Message_Text_Of;

   function Make_Error (Message : String_Type) return Aclida.Errors.String_Error is
   begin
      return Aclida.Errors.Make_Error (Message_Text_Of (Message));
   end Make_Error;

end Aclida.CLI.String_Type_Text;
