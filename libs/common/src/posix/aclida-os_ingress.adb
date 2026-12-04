-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  POSIX body of Aclida.OS_Ingress (selected by the project file on every
--  POSIX host). The bindings are thin: Ada.Command_Line and
--  Ada.Environment_Variables return the octets of the process unchanged, which
--  is the raw value the specification promises.

with Ada.Command_Line;
with Ada.Environment_Variables;
with Aclida.OS_Ingress_Decoding;

package body Aclida.OS_Ingress
  with SPARK_Mode => Off
is

   function Argument_Count return Natural is
   begin
      return Ada.Command_Line.Argument_Count;
   end Argument_Count;

   function Argument_Raw (Index : Positive) return String is
   begin
      return Ada.Command_Line.Argument (Index);
   end Argument_Raw;

   function Environment_Present (Name : String) return Boolean is
   begin
      return Ada.Environment_Variables.Exists (Name);
   end Environment_Present;

   function Environment_Raw (Name : String) return String is
   begin
      return Ada.Environment_Variables.Value (Name);
   end Environment_Raw;

   function Argument_Length (Index : Positive) return Natural is
   begin
      return Argument_Raw (Index)'Length;
   end Argument_Length;

   function Environment_Length (Name : String) return Natural is
   begin
      return Environment_Raw (Name)'Length;
   end Environment_Length;

   function Argument_Text (Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Argument_Raw (Index));
   end Argument_Text;

   function Environment_Text (Name : String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Environment_Raw (Name));
   end Environment_Text;

   function Argument_Scalar_Count (Index : Positive) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Scalar_Count (Argument_Raw (Index));
   end Argument_Scalar_Count;

   function Environment_Scalar_Count (Name : String) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Scalar_Count (Environment_Raw (Name));
   end Environment_Scalar_Count;

   function Argument_Octets_Before (Index : Positive; Scalars : Natural) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Octets_Before (Argument_Raw (Index), Scalars);
   end Argument_Octets_Before;

   function Environment_Octets_Before (Name : String; Scalars : Natural) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Octets_Before (Environment_Raw (Name), Scalars);
   end Environment_Octets_Before;

end Aclida.OS_Ingress;
