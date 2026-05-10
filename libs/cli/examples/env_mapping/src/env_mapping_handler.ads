-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Env_Mapping_Handler
--
--  Purpose: Handler for the env_mapping example, demonstrating FUNC-SHELL-002
--           environment variable backing API.
--
--  Responsibilities:
--    * Print resolved option values and their sources to stdout.
--    * Show that sensitive values are redacted in error output.
--
--  External Effects: Writes to Ada.Text_IO standard output.
--  Thread Safety: Not applicable (single-threaded CLI example).
--  SPARK Status: Not Applicable.

with Aclida.CLI.Context;

package Env_Mapping_Handler is

   package Ctx renames Aclida.CLI.Context;

   --  Handle the root command: print resolved option values and value sources.
   --  @relation(FUNC-SHELL-002)
   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context);

end Env_Mapping_Handler;
