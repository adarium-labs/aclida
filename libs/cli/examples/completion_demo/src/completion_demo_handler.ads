-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handlers for Completion Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with Aclida.CLI.Completion;
with String_Types;

package Completion_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   package Completion renames Aclida.CLI.Completion;

   use String_Types;

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Generate (Context : in out Ctx.Execution_Context);
   procedure Handle_Inspect (Context : in out Ctx.Execution_Context);

   function Provide_Format_Completions (Incomplete : String_Type) return Completion.Completion_Result;

end Completion_Demo_Handler;
