-------------------------------------------------------------------------------
--  Flags Demo Handler - Command Handler for Flags Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the flags_demo example,
--  demonstrating flag access patterns in command handlers.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Flags_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Handler for the root command
   --  Displays the state of various flags based on command-line input
   procedure Handle_Flags (Context : in out Ctx.Execution_Context);

end Flags_Demo_Handler;
