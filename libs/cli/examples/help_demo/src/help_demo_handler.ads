-------------------------------------------------------------------------------
--  Help Demo Handler - Command Handler for Help System Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Help;
with String_Types;

package Help_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hlp renames Aclida.CLI.Help;
   use String_Types;

   --  Handler that demonstrates help customization
   procedure Handle_Demo (Context : in out Ctx.Execution_Context);

   --  Determine help format from string value
   function Get_Help_Format (S : String) return Hlp.Help_Format;

   --  Generate custom help with examples and see_also references
   function Generate_Custom_Help
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Format : Hlp.Help_Format) return String;

end Help_Demo_Handler;
