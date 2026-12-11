-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types;

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Types.Numeric_Conversions is

   ---------------------------------------------------------------------------
   --  Image
   ---------------------------------------------------------------------------

   function Image (V : T) return Aclida.UTF_8.UTF_8_String is
      Img     : constant Wide_Wide_String := Image_Of (V);
      Trimmed : constant Wide_Wide_String :=
        (if Img'Length > 0 and then Img (Img'First) = ' ' then Img (Img'First + 1 .. Img'Last) else Img);
      Text    : constant String_Types.String_Type := String_Types.From_Wide_Wide_String (Trimmed);
   begin
      --  An image is ASCII and at most T'Width long: Message_Text returns it unchanged (never above the limit).
      return
        Aclida.CLI.Text_Seam.Message_Text (String_Types.To_UTF_8 (Text), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   end Image;

end Aclida.CLI.Types.Numeric_Conversions;
