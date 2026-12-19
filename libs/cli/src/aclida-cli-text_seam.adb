-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;

with Aclida.UTF_8_Storage;

package body Aclida.CLI.Text_Seam
  with SPARK_Mode
is

   function To_UTF_8_Text (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Ada.Strings.Unbounded.To_String (Item));
   end To_UTF_8_Text;

   function Element_Text (Container : Aclida.Containers.String_Vectors.Vector; Index : Positive) return String_Type is
   begin
      return To_String_Type (Aclida.Containers.String_Vectors.Element (Container, Index));
   end Element_Text;

   function Error_Text (Error : Aclida.Errors.String_Error) return String_Type is
   begin
      return To_String_Type (Aclida.Errors.Get_Message (Error));
   end Error_Text;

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

   function Message_Text_Of (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
      Text : constant Aclida.UTF_8.UTF_8_String :=
        Message_Text (Ada.Strings.Unbounded.To_String (Item), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   begin
      --  The storage returns its octets with lower bound 1 (Message_Text keeps the bounds of its argument).
      return Aclida.UTF_8_Storage.Value (Aclida.UTF_8_Storage.To_Stored (Text));
   end Message_Text_Of;

   function Make_Error (Message : String_Type) return Aclida.Errors.String_Error is
   begin
      return
        Aclida.Errors.Make_Error
          (Message_Text (Ada.Strings.Unbounded.To_String (Message), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH));
   end Make_Error;

end Aclida.CLI.Text_Seam;
