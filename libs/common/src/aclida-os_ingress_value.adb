-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Value
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore, Type_Invariant => Ignore);

   function Raw (Item : Environment_Value) return String is
   begin
      if Item.Origin = WTF_8_Origin then
         return Aclida.OS_Ingress_Wire.Raw (Item.Units);
      else
         return Aclida.OS_Ingress_Octets.To_String (Item.Octets);
      end if;
   end Raw;

   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value
   is (Present => Present,
       Origin  => Octets_Origin,
       Octets  => Aclida.OS_Ingress_Octets.From_String (Raw),
       Units   => Aclida.OS_Ingress_Units.Empty);

   function Of_UTF_16 (Present : Boolean; Units : Wide_String) return Environment_Value
   is (Present => Present,
       Origin  => WTF_8_Origin,
       Octets  => Aclida.OS_Ingress_Octets.Empty,
       Units   => Aclida.OS_Ingress_Units.From_Wide_String (Units));

   function Scalar_Count (Item : Environment_Value) return Natural is
   begin
      if Item.Origin = WTF_8_Origin then
         return Aclida.OS_Ingress_Wire.Scalar_Count (Item.Units);
      else
         return Aclida.OS_Ingress_Octets.Scalar_Count (Item.Octets);
      end if;
   end Scalar_Count;

   function Text (Item : Environment_Value) return Aclida.UTF_8.UTF_8_String is
   begin
      if Item.Origin = WTF_8_Origin then
         return Aclida.OS_Ingress_Wire.Text (Item.Units);
      else
         return Aclida.OS_Ingress_Octets.Text (Item.Octets);
      end if;
   end Text;

   function Octets_Before (Item : Environment_Value; Scalars : Natural) return Natural is
   begin
      if Item.Origin = WTF_8_Origin then
         return Aclida.OS_Ingress_Wire.Octets_Before (Item.Units, Scalars);
      else
         return Aclida.OS_Ingress_Octets.Octets_Before (Item.Octets, Scalars);
      end if;
   end Octets_Before;

end Aclida.OS_Ingress_Value;
