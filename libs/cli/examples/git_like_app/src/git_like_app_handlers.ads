-------------------------------------------------------------------------------
--  Git-Like App Handlers - Command Handlers for Git-Like CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates nested subcommand handlers:
--    mygit remote add <name> <url>   -> Handle_Remote_Add
--    mygit remote remove <name>      -> Handle_Remote_Remove
--    mygit remote list               -> Handle_Remote_List
--    mygit stash push                -> Handle_Stash_Push
--    mygit stash pop                 -> Handle_Stash_Pop
--    mygit stash list                -> Handle_Stash_List
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Git_Like_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Root command handler (when no subcommand is given)
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  Top-level subcommand handlers
   procedure Handle_Status (Context : in out Ctx.Execution_Context);
   procedure Handle_Commit (Context : in out Ctx.Execution_Context);
   procedure Handle_Branch (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Remote subcommand handlers (nested under "remote")
   ---------------------------------------------------------------------------

   --  mygit remote (no subcommand) - lists remotes
   procedure Handle_Remote (Context : in out Ctx.Execution_Context);

   --  mygit remote add <name> <url>
   procedure Handle_Remote_Add (Context : in out Ctx.Execution_Context);

   --  mygit remote remove <name>
   procedure Handle_Remote_Remove (Context : in out Ctx.Execution_Context);

   --  mygit remote list
   procedure Handle_Remote_List (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Stash subcommand handlers (nested under "stash")
   ---------------------------------------------------------------------------

   --  mygit stash (no subcommand) - lists stashes
   procedure Handle_Stash (Context : in out Ctx.Execution_Context);

   --  mygit stash push [-m <message>]
   procedure Handle_Stash_Push (Context : in out Ctx.Execution_Context);

   --  mygit stash pop
   procedure Handle_Stash_Pop (Context : in out Ctx.Execution_Context);

   --  mygit stash list
   procedure Handle_Stash_List (Context : in out Ctx.Execution_Context);

end Git_Like_App_Handlers;
