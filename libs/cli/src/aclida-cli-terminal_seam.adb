-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Terminal_Seam
  with SPARK_Mode => On
is

   --  Total: Message_Text has no precondition on the length of Item (O-U4-7).
   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return
        Aclida.CLI.Text_Seam.Message_Text (String_Types.To_UTF_8 (Item), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
   end To_Text;

   function Plain (Item : String_Types.String_Type) return Terminal_Buffer is
   begin
      return Aclida.Terminal.Plain (To_Text (Item));
   end Plain;

   function Styled (Style : Aclida.Style.Style_Type; Item : String_Types.String_Type) return Terminal_Buffer is
   begin
      return Aclida.Terminal.Styled (Style, To_Text (Item));
   end Styled;

   --  Side-effect call as an extended-return object initialisation (SPARK
   --  allows it there, not in a plain return expression).
   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal is
   begin
      return Handle : Terminal := Aclida.Terminal.Open (Kind, Color);
   end Open;

   function Render_To_String_Type
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Terminal.Render_To_Text (B, Caps, Background));
   end Render_To_String_Type;

end Aclida.CLI.Terminal_Seam;
