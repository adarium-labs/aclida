-------------------------------------------------------------------------------
--  Aclida.CLI.Predicate_Handle.Callbacks - Predicate registration and dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;
with Aclida.CLI.Context;

package body Aclida.CLI.Predicate_Handle.Callbacks
  with SPARK_Mode => Off
is

   function To_Handle (Predicate : Predicate_Function) return Predicate_Handle.Handle is
   begin
      return Predicate_Handle.Handle (Predicate);
   end To_Handle;

   procedure Evaluate
     (Item              : Predicate_Handle.Handle;
      Context           : Aclida.CLI.Context.Execution_Context;
      Status            : out Predicate_Status;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;

      if Item.all (Context) then
         Status := Holds;
      else
         Status := Not_Holds;
      end if;
   exception
      --  Boundary B-CB-1: the predicate is user code. Any exception it
      --  propagates is reported as Raised with its name and message; the
      --  prerequisite layer turns it into an internal error, not a failed
      --  prerequisite (ADR-0042).
      when Error : others =>
         Status := Raised;
         Exception_Name := String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error));
   end Evaluate;

end Aclida.CLI.Predicate_Handle.Callbacks;
