-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.String_Type_Text;
with Aclida.Errors;

package body Aclida.CLI.Ingress
  with SPARK_Mode
is

   function Length_OK (Length : Natural; Limit : Natural) return Boolean is
   begin
      return Length <= Limit;
   end Length_OK;

   function First_Oversized (Lengths : Length_Array; Limit : Natural) return Natural is
   begin
      for I in Lengths'Range loop
         pragma Loop_Invariant (for all J in Lengths'First .. I - 1 => Lengths (J) <= Limit);
         if Lengths (I) > Limit then
            return I;
         end if;
      end loop;
      return 0;
   end First_Oversized;

   function Cursor_Value (Value : String_Type; Limit : Natural) return Aclida.Conversion.Integer_Results.Result is
   begin
      if Length_OK (Length (Value), Limit) then
         return Aclida.Conversion.To_Integer (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Value));
      end if;
      return Aclida.Conversion.Integer_Results.Failure (Aclida.Errors.Make_Error (Oversized_Message));
   end Cursor_Value;

end Aclida.CLI.Ingress;
