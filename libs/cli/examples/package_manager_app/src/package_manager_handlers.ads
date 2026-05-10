-------------------------------------------------------------------------------
--  Package Manager Handlers - Command Handlers for Package Manager CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Package_Manager_Handlers is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Install (Context : in out Ctx.Execution_Context);
   procedure Handle_Remove (Context : in out Ctx.Execution_Context);
   procedure Handle_Search (Context : in out Ctx.Execution_Context);
   procedure Handle_List (Context : in out Ctx.Execution_Context);
   procedure Handle_Info (Context : in out Ctx.Execution_Context);
   procedure Handle_Update (Context : in out Ctx.Execution_Context);

end Package_Manager_Handlers;
