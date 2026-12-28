-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Types.Numeric_Conversions
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Image
   ---------------------------------------------------------------------------

   function Image (V : T) return Aclida.UTF_8.UTF_8_String is
      Img     : constant Wide_Wide_String := Image_Of (V);
      --  A lone blank is trimmed to the empty text before Img'First + 1 is formed: with Img'First = Positive'Last that
      --  successor does not exist. Otherwise Img has a successor of Img'First within Img'Last.
      Trimmed : constant Wide_Wide_String :=
        (if Img'Length > 1 and then Img (Img'First) = ' '
         then Img (Img'First + 1 .. Img'Last)
         elsif Img'Length = 1 and then Img (Img'First) = ' '
         then ""
         else Img);
      Text    : constant String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Trimmed);
   begin
      --  An image is ASCII and at most T'Width long: Message_Text returns it unchanged (never above the limit).
      return Aclida.CLI.Text_Seam.Message_Text (Text, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   end Image;

end Aclida.CLI.Types.Numeric_Conversions;
