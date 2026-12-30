-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Test_Style
  with SPARK_Mode => On
is
   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Aclida.UTF_8.UTF_8_String
   is
      Background : Aclida.Style.Background_Mode;
   begin
      Background := Aclida.Style.Resolve_Background_Mode (Style_Value, Capabilities);
      return Aclida.Style.Render (Style_Value, Text, Capabilities, Background);
   end Render;

   function Strip_Ansi (Input_Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.Style.Strip_Ansi (Input_Text);
   end Strip_Ansi;

   function Visible_Width
     (Input_Text : Aclida.UTF_8.UTF_8_String; Width_Config : Umwi.Configuration := Umwi.Default) return Natural is
   begin
      return Aclida.Style.Visible_Width (Input_Text, Width_Config);
   end Visible_Width;

end Aclida_Test_Style;
