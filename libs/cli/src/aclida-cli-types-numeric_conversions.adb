-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Numeric_Conversions is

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

end Aclida.CLI.Types.Numeric_Conversions;
