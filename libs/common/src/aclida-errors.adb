-------------------------------------------------------------------------------
--  Aclida.Errors - Error Types for Aclida Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Errors
  with SPARK_Mode
is

   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return String_Error is
   begin
      return (Text => Aclida.UTF_8_Storage.To_Stored (Message));
   end Make_Error;

   function Message (Error : String_Error) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Error.Text);
   end Message;

   function Get_Message (Error : String_Error) return Aclida.UTF_8.UTF_8_String is
   begin
      return Message (Error);
   end Get_Message;

   function With_Context (Error : String_Error; Context : Aclida.UTF_8.UTF_8_String) return String_Error is
      Previous : constant Aclida.UTF_8.UTF_8_String := Message (Error);
   begin
      --  Each concatenation is well formed: its ghost lemma states it before
      --  the constant that carries the predicate is elaborated.
      Aclida.UTF_8.Lemma_Concatenation (Context, ": ");
      declare
         Head : constant Aclida.UTF_8.UTF_8_String := Context & ": ";
      begin
         Aclida.UTF_8.Lemma_Concatenation (Head, Previous);
         return (Text => Aclida.UTF_8_Storage.To_Stored (Head & Previous));
      end;
   end With_Context;

end Aclida.Errors;
