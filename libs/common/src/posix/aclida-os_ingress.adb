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

end Aclida.OS_Ingress;
