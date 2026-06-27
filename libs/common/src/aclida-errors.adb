-------------------------------------------------------------------------------
--  Aclida.Errors - Error Types for Aclida Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Errors
  with SPARK_Mode
is

   function Make_Error (Message : String_Type) return String_Error is
   begin
      return (Message => Message);
   end Make_Error;

   function Get_Message (Error : String_Error) return String_Type is
   begin
      return Error.Message;
   end Get_Message;

   function With_Context
     (Error : String_Error; Context : String_Type) return String_Error
   is
      Prefixed : constant String_Type :=
        Context & To_String_Type (": ") & Error.Message;
   begin
      return (Message => Prefixed);
   end With_Context;

end Aclida.Errors;
