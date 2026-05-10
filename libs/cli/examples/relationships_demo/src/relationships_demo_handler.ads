-------------------------------------------------------------------------------
--  Relationships Demo Handler - Command Handler Specification
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the relationships_demo example,
--  demonstrating how to access validated options after relationship
--  constraints have been verified.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Relationships_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Handler for the root command
   --  Displays the configuration after all relationship validations pass
   procedure Handle_Command (Context : in out Ctx.Execution_Context);

end Relationships_Demo_Handler;
