-------------------------------------------------------------------------------
--  Translator Failure Example - Handler (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Translator_Failure_Handler is

   procedure Handle (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end Handle;

end Translator_Failure_Handler;
