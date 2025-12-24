-------------------------------------------------------------------------------
--  Aclida.Errors - Error Types for Aclida Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

package body Aclida.Errors with SPARK_Mode is

   function Make_Error (Message : String) return String_Error is
   begin
      return (Message => Ops.To_Unbounded_String (Message));
   end Make_Error;

   function Make_Error (Message : Ops.Unbounded_String) return String_Error is
   begin
      return (Message => Message);
   end Make_Error;

   function Get_Message (Error : String_Error) return String is
   begin
      return Ops.To_String (Error.Message);
   end Get_Message;

   function Get_Message_Unbounded
     (Error : String_Error) return Ops.Unbounded_String is
   begin
      return Error.Message;
   end Get_Message_Unbounded;

   function With_Context
     (Error   : String_Error;
      Context : String) return String_Error
   is
      Context_With_Separator : constant Ops.Unbounded_String :=
        Ops.Concat_Strings
          (Ops.To_Unbounded_String (Context & ": "),
           Error.Message);
   begin
      return (Message => Context_With_Separator);
   end With_Context;

end Aclida.Errors;
