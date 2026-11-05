-------------------------------------------------------------------------------
--  Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks - Legacy post-run hook dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

package body Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Hook : Legacy_Post_Run_Hook) return Legacy_Post_Hook_Handle.Handle is
   begin
      return Legacy_Post_Hook_Handle.Handle (Hook);
   end To_Handle;

   procedure Run
     (Item              : Legacy_Post_Hook_Handle.Handle;
      Context           : in out Aclida.CLI.Context.Execution_Context;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;

      Item.all (Context);
      Raised := False;
   exception
      --  Boundary B-CB-1: the legacy hook is user code (ADR-0042).
      when Error : others =>
         Raised := True;
         Exception_Name := String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error));
   end Run;

end Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;
