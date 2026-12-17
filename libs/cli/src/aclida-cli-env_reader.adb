-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Env_Read_Seam;
with Aclida.OS_Ingress_Value;

package body Aclida.CLI.Env_Reader
  with SPARK_Mode
is

   function Raw_Of_Outcome (Outcome : Aclida.CLI.Env_Text.Outcomes.Result; Limit : Natural) return Raw_Reading is
      Unset_Reading : constant Aclida.CLI.Environment.Env_Reading :=
        (Source => Aclida.CLI.Environment.Unset, Value => String_Types.Empty_String);
   begin
      if Aclida.CLI.Env_Text.Outcomes.Is_Failure (Outcome) then
         return
           (Failed => True, Length => 0, Text_Length => 0, Code => Aclida.CLI.Env_Text.Outcomes.Get_Error (Outcome));
      end if;

      declare
         Item : constant Aclida.OS_Ingress_Value.Environment_Value := Aclida.CLI.Env_Text.Item_Of (Outcome);
      begin
         case Aclida.CLI.Env_Text.Classify_Item (Item, Limit) is
            when Aclida.CLI.Env_Text.Unset     =>
               return (Failed => False, Length => 0, Text_Length => 0, Reading => Unset_Reading, Raw => "", Text => "");

            when Aclida.CLI.Env_Text.Empty     =>
               return
                 (Failed      => False,
                  Length      => 0,
                  Text_Length => 0,
                  Reading     => (Source => Aclida.CLI.Environment.Empty, Value => String_Types.Empty_String),
                  Raw         => "",
                  Text        => "");

            when Aclida.CLI.Env_Text.Oversized =>
               return
                 (Failed      => False,
                  Length      => 0,
                  Text_Length => 0,
                  Reading     => (Source => Aclida.CLI.Environment.Oversized, Value => String_Types.Empty_String),
                  Raw         => "",
                  Text        => "");

            when Aclida.CLI.Env_Text.Present   =>
               declare
                  Octets : constant String := Aclida.OS_Ingress_Value.Raw (Item);
                  Text   : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Env_Text.Value_Item (Item, Limit);
               begin
                  return
                    (Failed      => False,
                     Length      => Octets'Length,
                     Text_Length => Text'Length,
                     Reading     =>
                       (Source => Aclida.CLI.Environment.Present, Value => String_Types.To_String_Type (Text)),
                     Raw         => Octets,
                     Text        => Text);
               end;
         end case;
      end;
   end Raw_Of_Outcome;

   function Read_Raw (Name : String_Types.String_Type; Limit : Natural) return Raw_Reading is
      Key     : constant String := String_Types.To_UTF_8 (Name);
      Outcome : constant Aclida.OS_Ingress.Environment_Results.Result := Aclida.CLI.Env_Read_Seam.Read (Key);
   begin
      --  One OS read; the class, the text and the raw octets come from that snapshot only. A failure of
      --  the read (Windows only; POSIX cannot fail) is not a class: the lookup carries its code (A-U3w-11).
      return Raw_Of_Outcome (Outcome, Limit);
   end Read_Raw;

   function Read_With_Limit (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading
   is
   begin
      --  The public reading has no failure case: a failed read is projected on Unset here, the only place
      --  that does it (A-U3w-11).
      declare
         Lookup : constant Raw_Reading := Read_Raw (Name, Limit);
      begin
         return Reading_Of (Lookup);
      end;
   end Read_With_Limit;

end Aclida.CLI.Env_Reader;
