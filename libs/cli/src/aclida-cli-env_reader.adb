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

   function Read_Raw (Name : String_Types.String_Type; Limit : Natural) return Raw_Reading is
      Key     : constant String := String_Types.To_UTF_8 (Name);
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
      Item    : Aclida.OS_Ingress_Value.Environment_Value;
   begin
      --  One OS read; the class, the text and the raw octets come from that snapshot only.
      --  An OS failure of the read (Windows only; POSIX cannot fail) is read as Unset for now: Env_Source has
      --  no failure case, and a diagnostic needs a public change that is a pending question (A-U3w-10).
      Aclida.OS_Ingress.Read_Environment (Key, Outcome);
      Item := Aclida.CLI.Env_Text.Item_Of (Outcome);
      case Aclida.CLI.Env_Text.Classify_Item (Item, Limit) is
         when Aclida.CLI.Env_Text.Unset     =>
            return
              (Length  => 0,
               Reading => (Source => Aclida.CLI.Environment.Unset, Value => String_Types.Empty_String),
               Raw     => "");

         when Aclida.CLI.Env_Text.Empty     =>
            return
              (Length  => 0,
               Reading => (Source => Aclida.CLI.Environment.Empty, Value => String_Types.Empty_String),
               Raw     => "");

         when Aclida.CLI.Env_Text.Oversized =>
            return
              (Length  => 0,
               Reading => (Source => Aclida.CLI.Environment.Oversized, Value => String_Types.Empty_String),
               Raw     => "");

         when Aclida.CLI.Env_Text.Present   =>
            declare
               Octets : constant String := Aclida.OS_Ingress_Value.Raw (Item);
            begin
               return
                 (Length  => Octets'Length,
                  Reading =>
                    (Source => Aclida.CLI.Environment.Present,
                     Value  => String_Types.To_String_Type (Aclida.CLI.Env_Text.Value_Item (Item, Limit))),
                  Raw     => Octets);
            end;
      end case;
   end Read_Raw;

   function Read_With_Limit (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading
   is
   begin
      return Read_Raw (Name, Limit).Reading;
   end Read_With_Limit;

end Aclida.CLI.Env_Reader;
