-------------------------------------------------------------------------------
--  Help_Surface_Negative_V1_Renderer - Must NOT compile (ADR-0036)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: a renderer with the v2 parameter
--  profile but the v1 String_Type result no longer matches Renderer_Func
--  (llr_12_help.21, llr_12_help.28).

with String_Types; use String_Types;
with Aclida.CLI.Help;
with Aclida.CLI.Commands.Root_Command;

procedure Help_Surface_Negative_V1_Renderer is
   package Root renames Aclida.CLI.Commands.Root_Command;

   App : constant Root.Root_Command_Access := Root.New_Root_Command (To_String_Type ("negative_v1"), Empty_String);

   function Old (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return String_Type;

   function Old (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return String_Type
   is
      pragma Unreferenced (Document, Section);
   begin
      return Empty_String;
   end Old;
begin
   --@covers llr_12_help.21 llr_12_help.28
   Root.Set_Section_Renderer (App, Aclida.CLI.Help.Section_Usage, Old'Access);
end Help_Surface_Negative_V1_Renderer;
