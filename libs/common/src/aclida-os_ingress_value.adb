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

   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value is
   begin
      return (Present => Present, Raw => Ada.Strings.Unbounded.To_Unbounded_String (Raw));
   end Of_Octets;

   function Is_Present (Item : Environment_Value) return Boolean is
   begin
      return Item.Present;
   end Is_Present;

   function Raw (Item : Environment_Value) return String is
   begin
      return Ada.Strings.Unbounded.To_String (Item.Raw);
   end Raw;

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
