-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;

package body Aclida.CLI.Env_Reader
  with SPARK_Mode
is

   function Read_With_Limit (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading
   is
      Key  : constant String := String_Types.To_UTF_8 (Name);
      Item : Aclida.OS_Ingress_Value.Environment_Value;
   begin
      --  One OS read; the class and the text come from that snapshot only.
      Aclida.OS_Ingress.Read_Environment (Key, Item);
      case Aclida.CLI.Env_Text.Classify_Item (Item, Limit) is
         when Aclida.CLI.Env_Text.Unset     =>
            return (Source => Aclida.CLI.Environment.Unset, Value => String_Types.Empty_String);

         when Aclida.CLI.Env_Text.Empty     =>
            return (Source => Aclida.CLI.Environment.Empty, Value => String_Types.Empty_String);

         when Aclida.CLI.Env_Text.Oversized =>
            return (Source => Aclida.CLI.Environment.Oversized, Value => String_Types.Empty_String);

         when Aclida.CLI.Env_Text.Present   =>
            return
              (Source => Aclida.CLI.Environment.Present,
               Value  => String_Types.To_String_Type (Aclida.CLI.Env_Text.Value_Item (Item, Limit)));
      end case;
   end Read_With_Limit;

end Aclida.CLI.Env_Reader;
