-------------------------------------------------------------------------------
--  Git-Like App Handlers - Command Handlers for Git-Like CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

package Git_Like_App_Handlers is

   package Ctx renames Aclida.CLI.Context;

   --  Root command handler (when no subcommand is given)
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  Top-level subcommand handlers
   procedure Handle_Status (Context : in out Ctx.Execution_Context);
   procedure Handle_Commit (Context : in out Ctx.Execution_Context);
   procedure Handle_Branch (Context : in out Ctx.Execution_Context);

   --  Remote handler - parses action (add/remove/list) from positional args
   procedure Handle_Remote (Context : in out Ctx.Execution_Context);

   --  Stash handler - parses action (push/pop/list) from positional args
   procedure Handle_Stash (Context : in out Ctx.Execution_Context);

end Git_Like_App_Handlers;
