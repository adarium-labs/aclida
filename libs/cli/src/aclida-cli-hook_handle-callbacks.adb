-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Handle.Callbacks - Named hook registration and dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

package body Aclida.CLI.Hook_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Hook : Hook_Procedure) return Hook_Handle.Handle is
   begin
      return Hook_Handle.Handle (Hook);
   end To_Handle;

   procedure Invoke
     (Item              : Hook_Handle.Handle;
      Context           : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx          : in out Aclida.CLI.Hook_Types.Hook_Context;
      Result            : out Aclida.CLI.Hook_Types.Hook_Result;
      Status            : out Invocation_Status;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;

      Item.all (Context, Hook_Ctx, Result);
      Status := Returned;
   exception
      --  Boundary B-CB-1: the hook is user code. Any exception it propagates
      --  is reported as Raised with its name and message; the registry turns
      --  it into the callback-error internal error, not a hook rejection
      --  (ADR-0042, § 3).
      when Error : others =>
         Result := Aclida.CLI.Hook_Types.Hook_Error;
         Status := Raised;
         Exception_Name := String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error));
   end Invoke;

end Aclida.CLI.Hook_Handle.Callbacks;
