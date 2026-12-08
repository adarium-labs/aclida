-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Terminal_Text_Test_Seam;

package body Aclida_Test_Terminal
  with SPARK_Mode => On
is

   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Terminal_Text_Test_Seam.To_Text (Item);
   end To_Text;

   function Plain (Item : String_Types.String_Type) return Terminal_Buffer is
   begin
      return Aclida.Terminal.Plain (To_Text (Item));
   end Plain;

   function Styled (Style : Aclida.Style.Style_Type; Item : String_Types.String_Type) return Terminal_Buffer is
   begin
      return Aclida.Terminal.Styled (Style, To_Text (Item));
   end Styled;

   function Display_Width (Item : String_Types.String_Type) return Natural is
   begin
      return Aclida.Terminal.Display_Width (To_Text (Item));
   end Display_Width;

   function Text (Buffer : Terminal_Buffer) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Terminal.Text (Buffer));
   end Text;

   --  Side-effect call as an extended-return object initialisation (SPARK
   --  allows it there, not in a plain return expression).
   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal is
   begin
      return Handle : Terminal := Aclida.Terminal.Open (Kind, Color);
   end Open;

   function Captured (T : Terminal) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Terminal.Captured (T));
   end Captured;

   procedure New_Line (T : in out Terminal; Count : Positive := 1) is
   begin
      Aclida.Terminal.New_Line (T, Count);
   end New_Line;

   function Render_To_String_Type
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Terminal.Render_To_Text (B, Caps, Background));
   end Render_To_String_Type;

end Aclida_Test_Terminal;
