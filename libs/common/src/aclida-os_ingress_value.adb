-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress_Decoding;

package body Aclida.OS_Ingress_Value
  with SPARK_Mode
is

   function Is_Present (Item : Environment_Value) return Boolean is
   begin
      return Item.Present;
   end Is_Present;

   function Length (Item : Environment_Value) return Natural is
   begin
      return Natural (Octet_Vectors.Length (Item.Octets));
   end Length;

   function Raw (Item : Environment_Value) return String is
      Count  : constant Natural := Length (Item);
      Result : String (1 .. Count) := [others => ASCII.NUL];
   begin
      for I in 1 .. Count loop
         Result (I) := Octet_Vectors.Element (Item.Octets, I);
      end loop;
      return Result;
   end Raw;

   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value is
      Result : Environment_Value := (Present => Present, Octets => Octet_Vectors.Empty_Vector);
      Count  : Natural := 0;
   begin
      for J in Raw'Range loop
         Octet_Vectors.Append (Result.Octets, Raw (J));
         Count := Count + 1;
         pragma Loop_Invariant (Natural (Octet_Vectors.Length (Result.Octets)) = Count);
         pragma Loop_Invariant (Count <= Raw'Length);
      end loop;
      return Result;
   end Of_Octets;

   function Scalar_Count (Item : Environment_Value) return Natural is
      --  One object for the raw octets: every bound below refers to the same value.
      Octets : constant String := Raw (Item);
   begin
      return Aclida.OS_Ingress_Decoding.Scalar_Count (Octets);
   end Scalar_Count;

   function Text (Item : Environment_Value) return Aclida.UTF_8.UTF_8_String is
      Octets : constant String := Raw (Item);
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Octets);
   end Text;

   function Octets_Before (Item : Environment_Value; Scalars : Natural) return Natural is
      Octets : constant String := Raw (Item);
   begin
      return Aclida.OS_Ingress_Decoding.Octets_Before (Octets, Scalars);
   end Octets_Before;

end Aclida.OS_Ingress_Value;
