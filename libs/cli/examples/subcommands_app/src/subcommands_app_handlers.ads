-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package provides library-level handler procedures for the
--  subcommands_app example. Handler procedures must be at library level
--  to be compatible with Command_Handler access type.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

package Subcommands_App_Handlers is

   package Ctx renames Aclida.CLI.Context;

   --  Handler for "get <key>"
   procedure Handle_Get (Context : in out Ctx.Execution_Context);

   --  Handler for "set <key> <value>"
   procedure Handle_Set (Context : in out Ctx.Execution_Context);

   --  Handler for "list [--all]"
   procedure Handle_List (Context : in out Ctx.Execution_Context);

end Subcommands_App_Handlers;
