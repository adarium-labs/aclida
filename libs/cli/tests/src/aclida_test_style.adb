-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
with Aclida_Test_Terminal;

package body Aclida_Test_Style
  with SPARK_Mode => On
is
   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : String_Types.String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities)
      return String_Types.String_Type is
         Background : constant Aclida.Style.Background_Mode :=
           Aclida.Style.Resolve_Background_Mode (Style_Value, Capabilities);
   begin
      return
        String_Types.To_String_Type
          (Aclida.Style.Render (Style_Value, Aclida_Test_Terminal.To_Text (Text), Capabilities, Background));
   end Render;

   function Strip_Ansi (Input_Text : String_Types.String_Type) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Style.Strip_Ansi (Aclida_Test_Terminal.To_Text (Input_Text)));
   end Strip_Ansi;

   function Visible_Width
     (Input_Text : String_Types.String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural is
   begin
      return Aclida.Style.Visible_Width (Aclida_Test_Terminal.To_Text (Input_Text), Width_Config);
   end Visible_Width;

end Aclida_Test_Style;
