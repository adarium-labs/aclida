-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Text
  with SPARK_Mode
is

   function Classify_Item (Item : Aclida.OS_Ingress_Value.Environment_Value; Limit : Natural) return Env_Class is
      Length : constant Natural := Aclida.OS_Ingress_Value.Length (Item);
   begin
      if not Aclida.OS_Ingress_Value.Is_Present (Item) then
         return Unset;
      elsif not Aclida.CLI.Ingress.Length_OK (Length, Limit) then
         return Oversized;
      elsif Length = 0 then
         return Empty;
      else
         return Present;
      end if;
   end Classify_Item;

   function Value_Item
     (Item : Aclida.OS_Ingress_Value.Environment_Value; Limit : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      if Classify_Item (Item, Limit) = Present then
         return Aclida.OS_Ingress_Value.Text (Item);
      end if;
      return "";
   end Value_Item;

   function Equals_Item
     (Item : Aclida.OS_Ingress_Value.Environment_Value; Expected : Aclida.UTF_8.UTF_8_String; Limit : Natural)
      return Boolean
   is
      Class : constant Env_Class := Classify_Item (Item, Limit);
   begin
      return (Class = Empty or else Class = Present) and then Value_Item (Item, Limit) = Expected;
   end Equals_Item;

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
