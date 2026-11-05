-------------------------------------------------------------------------------
--  Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks - Legacy post-run hook dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Hook : Legacy_Post_Run_Hook) return Legacy_Post_Hook_Handle.Handle is
   begin
      return Legacy_Post_Hook_Handle.Handle (Hook);
   end To_Handle;

   procedure Run (Item : Legacy_Post_Hook_Handle.Handle; Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Item.all (Context);
   end Run;

end Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;
