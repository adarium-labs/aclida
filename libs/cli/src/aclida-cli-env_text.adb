-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Text
  with SPARK_Mode
is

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

   function Value (Name : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.OS_Ingress.Environment_Present (Name)
        and then Aclida.CLI.Ingress.Length_OK (Aclida.OS_Ingress.Environment_Length (Name), Limit)
        and then Aclida.OS_Ingress.Environment_Length (Name) > 0
      then
         return Aclida.OS_Ingress.Environment_Text (Name);
      end if;
      return "";
   end Value;

   function Is_Set (Name : String) return Boolean is
   begin
      return Aclida.OS_Ingress.Environment_Present (Name);
   end Is_Set;

   function Equals (Name : String; Expected : Aclida.UTF_8.UTF_8_String; Limit : Natural) return Boolean is
      Class : constant Env_Class := Classify (Name, Limit);
   begin
      return (Class = Empty or else Class = Present) and then Value (Name, Limit) = Expected;
   end Equals;

   function First_Non_Empty (First, Second, Third : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if First'Length > 0 then
         return First;
      elsif Second'Length > 0 then
         return Second;
      end if;
      return Third;
   end First_Non_Empty;

end Aclida.CLI.Env_Text;
