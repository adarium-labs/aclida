-------------------------------------------------------------------------------
--  Translator Failure Example - Handler (spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

--  The root handler of the example: it does nothing, so every outcome of a
--  scenario comes from the parser, the help and the translation callback.

package Translator_Failure_Handler is

   package Ctx renames Aclida.CLI.Context;

   procedure Handle (Context : in out Ctx.Execution_Context);

end Translator_Failure_Handler;
