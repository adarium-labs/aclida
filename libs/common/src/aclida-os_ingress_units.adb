-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Units
  with SPARK_Mode
is
   pragma Assertion_Policy (Loop_Invariant => Ignore);

   function Count (Units : Unit_Vector) return Natural is (Natural (Unit_Vectors.Last_Index (Units)));

   function Unit (Units : Unit_Vector; Index : Positive) return Wide_Character
   is (Unit_Vectors.Element (Units, Index));

   function Empty return Unit_Vector is (Unit_Vectors.Empty_Vector);

   function To_Wide_String (Units : Unit_Vector) return Wide_String is
      Last   : constant Natural := Count (Units);
      Result : Wide_String (1 .. Last) := [others => Wide_Character'First];
   begin
      for I in 1 .. Last loop
         pragma Loop_Invariant (for all J in 1 .. I - 1 => Result (J) = Unit (Units, J));
         Result (I) := Unit (Units, I);
      end loop;
      return Result;
   end To_Wide_String;

   function From_Wide_String (Units : Wide_String) return Unit_Vector is
      Result : Unit_Vector := Empty;
   begin
      for K in 1 .. Units'Length loop
         pragma Loop_Invariant (Count (Result) = K - 1);
         pragma
           Loop_Invariant
             (for all Index in 1 .. K - 1 => Unit (Result, Index) = Units (Units'First + (Index - 1)));
         Append_Unit (Result, Units (Units'First + (K - 1)));
      end loop;
      return Result;
   end From_Wide_String;

   procedure Append_Unit (Units : in out Unit_Vector; Item : Wide_Character) is
   begin
      Unit_Vectors.Append (Units, Item);
   end Append_Unit;

end Aclida.OS_Ingress_Units;
