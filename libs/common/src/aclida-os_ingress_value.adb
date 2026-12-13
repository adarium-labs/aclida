-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Value
  with SPARK_Mode
is

   function Raw (Item : Environment_Value) return String is (Aclida.OS_Ingress_Octets.To_String (Item.Octets));

   function Of_Octets (Present : Boolean; Raw : String) return Environment_Value is
     (Present => Present, Octets => Aclida.OS_Ingress_Octets.From_String (Raw));

   function Scalar_Count (Item : Environment_Value) return Natural is
     (Aclida.OS_Ingress_Octets.Scalar_Count (Item.Octets));

   function Text (Item : Environment_Value) return Aclida.UTF_8.UTF_8_String is
     (Aclida.OS_Ingress_Octets.Text (Item.Octets));

   function Octets_Before (Item : Environment_Value; Scalars : Natural) return Natural is
     (Aclida.OS_Ingress_Octets.Octets_Before (Item.Octets, Scalars));

end Aclida.OS_Ingress_Value;
