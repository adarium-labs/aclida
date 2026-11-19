-------------------------------------------------------------------------------
--  Conversion_Seam_Support - Library-level no-op handler (KI-046 seam gates)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  A command handler must denote a library-level procedure (the root command
--  stores it as an access-to-subprogram value), so it cannot be a nested
--  procedure of the gate main.

with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;

package Conversion_Seam_Support is

   --  The typed string factory of the gate's options.  Instantiated at library
   --  level: a nested instance raises Program_Error at run time (GNAT warning).
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   procedure Handle (Context : in out Aclida.CLI.Context.Execution_Context);

end Conversion_Seam_Support;
