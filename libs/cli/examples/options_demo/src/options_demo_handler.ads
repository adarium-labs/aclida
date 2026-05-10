-------------------------------------------------------------------------------
--  Options Demo Handler - Command Handler for Options Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the options_demo example,
--  demonstrating typed option access in command handlers.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Options_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Handler for the root command
   --  Displays the values of typed options (integer port, enum format)
   procedure Handle_Options (Context : in out Ctx.Execution_Context);

end Options_Demo_Handler;
