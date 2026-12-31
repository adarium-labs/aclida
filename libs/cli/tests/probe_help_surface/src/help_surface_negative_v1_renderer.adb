-------------------------------------------------------------------------------
--  Help_Surface_Negative_V1_Renderer - Must NOT compile (ADR-0036)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: a renderer with the v2 parameter
--  profile but a result that is raw text no longer matches Renderer_Func,
--  so the compiler must refuse it (llr_12_help.21, llr_12_help.28).

with Aclida.UTF_8;
with Aclida.CLI.Help;
with Aclida.CLI.Commands.Root_Command;

procedure Help_Surface_Negative_V1_Renderer is
   package Root renames Aclida.CLI.Commands.Root_Command;

   App : constant Root.Root_Command_Access := Root.New_Root_Command ("negative_v1");

   function Old
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida.UTF_8.UTF_8_String;

   function Old
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Document, Section);
   begin
      return "";
   end Old;
begin
   --@covers llr_12_help.21 llr_12_help.28
   Root.Set_Section_Renderer (App, Aclida.CLI.Help.Section_Usage, Old'Access);
end Help_Surface_Negative_V1_Renderer;
