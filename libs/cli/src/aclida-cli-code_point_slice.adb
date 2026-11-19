-------------------------------------------------------------------------------
--  Aclida.CLI.Code_Point_Slice - Code-point slice of an argv token (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Conversion_Boundary;

package body Aclida.CLI.Code_Point_Slice
  with SPARK_Mode => Off
is

   function Slice (Whole : String_Type; First, Last : Natural) return String_Type is
      WW : constant Wide_Wide_String := Aclida.CLI.Conversion_Boundary.To_Wide (Whole);
   begin
      if First = 0 or else First > WW'Length then
         return Whole;
      end if;
      --  The indexes of WW start at WW'First (1 for every back end, kept general).
      declare
         Lo : constant Natural := WW'First + (First - 1);
         Hi : constant Natural := WW'First - 1 + Natural'Min (Last, WW'Length);
      begin
         return From_Wide_Wide_String (WW (Lo .. Hi));
      end;
   end Slice;

end Aclida.CLI.Code_Point_Slice;
