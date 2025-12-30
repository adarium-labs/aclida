-------------------------------------------------------------------------------
--  Flags Demo Handler - Command Handler for Flags Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package provides the handler for the flags_demo example,
--  demonstrating flag access patterns in command handlers.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

package Flags_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;

   --  Handler for the root command
   --  Displays the state of various flags based on command-line input
   procedure Handle_Flags (Context : in Out Ctx.Execution_Context);

end Flags_Demo_Handler;
