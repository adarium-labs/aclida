-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Handler Spec
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Constrained_Strings_Demo_Handler
--
--  Purpose:
--    Command handlers for the constrained strings demo.  Each handler reads
--    typed string values exclusively through the captured Argument_Access
--    handles declared in Constrained_Strings_Demo_Types — no
--    Execution_Context name/index lookup is used (FUNC-CS-010).
--
--  Responsibilities:
--    * Handle_Register: demonstrates Get_Value / Has_Value on username,
--      email, and format handles
--    * Handle_Tag: demonstrates Get_Value on tag name and output handles
--
--  External Effects: Ada.Text_IO output
--  Thread Safety:    Not thread-safe
--  SPARK Status:     Not Applicable (example code)

with Aclida.CLI.Context;

package Constrained_Strings_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;

   --  Handler for the "register" subcommand.
   --
   --  Reads username, email, and format through captured handles and prints
   --  a registration summary.  Demonstrates Get_Value and Has_Value
   --  (FUNC-CS-004) on String_Argument and String_Option handles.
   procedure Handle_Register (Context : in out Ctx.Execution_Context);

   --  Handler for the "tag" subcommand.
   --
   --  Reads tag name and output path through captured handles and prints
   --  the effective tag configuration.
   procedure Handle_Tag (Context : in out Ctx.Execution_Context);

end Constrained_Strings_Demo_Handler;
