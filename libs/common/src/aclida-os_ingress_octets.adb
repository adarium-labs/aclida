-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress_Decoding;

package body Aclida.OS_Ingress_Octets
  with SPARK_Mode
is
   pragma Assertion_Policy (Loop_Invariant => Ignore);

   function Count (Octets : Octet_Vector) return Natural is (Natural (Octet_Vectors.Last_Index (Octets)));

   function Octet (Octets : Octet_Vector; Index : Positive) return Character
   is (Octet_Vectors.Element (Octets, Index));

   function Empty return Octet_Vector is (Octet_Vectors.Empty_Vector);

   function To_String (Octets : Octet_Vector) return String is
      Last   : constant Natural := Count (Octets);
      Result : String (1 .. Last) := [others => ASCII.NUL];
   begin
      for I in 1 .. Last loop
         pragma Loop_Invariant (for all J in 1 .. I - 1 => Result (J) = Octet (Octets, J));
         Result (I) := Octet (Octets, I);
      end loop;
      return Result;
   end To_String;

   function Scalar_Count (Octets : Octet_Vector) return Natural is
      Raw : constant String := To_String (Octets);
   begin
      return Aclida.OS_Ingress_Decoding.Scalar_Count (Raw);
   end Scalar_Count;

   function Text (Octets : Octet_Vector) return Aclida.UTF_8.UTF_8_String is
      Raw : constant String := To_String (Octets);
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Raw);
   end Text;

   function Octets_Before (Octets : Octet_Vector; Scalars : Natural) return Natural is
      Raw : constant String := To_String (Octets);
   begin
      return Aclida.OS_Ingress_Decoding.Octets_Before (Raw, Scalars);
   end Octets_Before;

   function From_String (Raw : String) return Octet_Vector is
      Result : Octet_Vector := Empty;
   begin
      for K in 1 .. Raw'Length loop
         pragma Loop_Invariant (Count (Result) = K - 1);
         pragma
           Loop_Invariant
             (for all Index in 1 .. K - 1 => Octet (Result, Index) = Raw (Raw'First + (Index - 1)));
         Append_Octet (Result, Raw (Raw'First + (K - 1)));
      end loop;
      return Result;
   end From_String;

   procedure Append_Octet (Octets : in out Octet_Vector; Item : Character) is
   begin
      Octet_Vectors.Append (Octets, Item);
   end Append_Octet;

end Aclida.OS_Ingress_Octets;
