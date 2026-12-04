-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress;

package body Aclida.CLI.Env_Text
  with SPARK_Mode => Off
is

   use type String_Types.String_Type;

   function Classify (Name : String; Limit : Natural) return Env_Class is
   begin
      if not Aclida.OS_Ingress.Environment_Present (Name) then
         return Unset;
      end if;

      declare
         Length : constant Natural := Aclida.OS_Ingress.Environment_Length (Name);
      begin
         if not Aclida.CLI.Ingress.Length_OK (Length, Limit) then
            return Oversized;
         elsif Length = 0 then
            return Empty;
         else
            return Present;
         end if;
      end;
   end Classify;

   function Value (Name : String; Limit : Natural) return String_Types.String_Type is
   begin
      if Classify (Name, Limit) = Present then
         return String_Types.To_String_Type (Aclida.OS_Ingress.Environment_Text (Name));
      end if;
      return String_Types.Empty_String;
   end Value;

   function Is_Set (Name : String) return Boolean is
   begin
      return Aclida.OS_Ingress.Environment_Present (Name);
   end Is_Set;

   function Equals (Name : String; Expected : String_Types.String_Type; Limit : Natural) return Boolean is
      Class : constant Env_Class := Classify (Name, Limit);
   begin
      return (Class = Empty or else Class = Present) and then Value (Name, Limit) = Expected;
   end Equals;

   function First_Non_Empty (First, Second, Third : String_Types.String_Type) return String_Types.String_Type is
   begin
      if String_Types.Length (First) > 0 then
         return First;
      elsif String_Types.Length (Second) > 0 then
         return Second;
      end if;
      return Third;
   end First_Non_Empty;

end Aclida.CLI.Env_Text;
