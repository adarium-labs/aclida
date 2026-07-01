-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Numeric_Conversions is

   ---------------------------------------------------------------------------
   --  Value
   ---------------------------------------------------------------------------

   function Value (S : String_Type) return T is
   begin
      return Value_Of (To_Wide_Wide_String (S));
   end Value;

   ---------------------------------------------------------------------------
   --  Image
   ---------------------------------------------------------------------------

   function Image (V : T) return String_Type is
      Img : constant Wide_Wide_String := Image_Of (V);
   begin
      if Img'Length > 0 and then Img (Img'First) = ' ' then
         return From_Wide_Wide_String (Img (Img'First + 1 .. Img'Last));
      else
         return From_Wide_Wide_String (Img);
      end if;
   end Image;

   ---------------------------------------------------------------------------
   --  Try_Value
   ---------------------------------------------------------------------------

   function Try_Value (S : String_Type; Result : out T) return Boolean is
   begin
      Result := Value_Of (To_Wide_Wide_String (S));
      return True;
   exception
      when Constraint_Error =>
         return False;
   end Try_Value;

end Aclida.CLI.Types.Numeric_Conversions;
