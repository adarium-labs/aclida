-------------------------------------------------------------------------------
--  Aclida.CLI.Handler_Handle.Callbacks - Command handler dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Handler_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Handler : Handler_Callback) return Handler_Handle.Handle is
   begin
      return Handler_Handle.Handle (Handler);
   end To_Handle;

   procedure Invoke (Item : Handler_Handle.Handle; Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      --  Boundary B-CB-1: the handler is user code. An exception it propagates
      --  is not caught here (see the package note).
      Item.all (Context);
   end Invoke;

end Aclida.CLI.Handler_Handle.Callbacks;
