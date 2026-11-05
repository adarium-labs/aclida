-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Handle.Callbacks - Named hook registration and dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Hook_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Hook : Hook_Procedure) return Hook_Handle.Handle is
   begin
      return Hook_Handle.Handle (Hook);
   end To_Handle;

   procedure Invoke
     (Item     : Hook_Handle.Handle;
      Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
      Result   : out Aclida.CLI.Hook_Types.Hook_Result) is
   begin
      Item.all (Context, Hook_Ctx, Result);
   end Invoke;

end Aclida.CLI.Hook_Handle.Callbacks;
