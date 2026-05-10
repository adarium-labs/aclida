-------------------------------------------------------------------------------
--  Hello World Handler - Command Handler for Hello World Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the hello_world example,
--  demonstrating the minimal API pattern for CLI applications.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

package Hello_World_Handler is

   package Ctx renames Aclida.CLI.Context;

   --  Handler for the root command
   --  Reads the optional "name" argument and prints a greeting
   procedure Handle_Greet (Context : in out Ctx.Execution_Context);

end Hello_World_Handler;
