-------------------------------------------------------------------------------
--  Validation App Handler - Command Handler for Validation Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Validation_App_Handler is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Handler that demonstrates typed option access with validation
   procedure Handle_Registration (Context : in out Ctx.Execution_Context);

end Validation_App_Handler;
