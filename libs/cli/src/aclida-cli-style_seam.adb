-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Style_Seam
  with SPARK_Mode => On
is
   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : String_Types.String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities)
      return String_Types.String_Type is
         Background : Aclida.Style.Background_Mode;
   begin
      --  Side-effect call in an assignment: the only SPARK position for it.
      Background := Aclida.Style.Resolve_Background_Mode (Style_Value, Capabilities);
      return
        String_Types.To_String_Type
          (Aclida.Style.Render (Style_Value, Aclida.CLI.Terminal_Seam.To_Text (Text), Capabilities, Background));
   end Render;

   function Strip_Ansi (Input_Text : String_Types.String_Type) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Aclida.Style.Strip_Ansi (Aclida.CLI.Terminal_Seam.To_Text (Input_Text)));
   end Strip_Ansi;

   function Visible_Width
     (Input_Text : String_Types.String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural is
   begin
      return Aclida.Style.Visible_Width (Aclida.CLI.Terminal_Seam.To_Text (Input_Text), Width_Config);
   end Visible_Width;

end Aclida.CLI.Style_Seam;
