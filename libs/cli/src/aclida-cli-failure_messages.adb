-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The invariant of Message_Data is the only proof obligation of the key: each
--  operation below establishes it at its end, from the invariant on entry.

with Aclida.CLI.Failure_Cut;
with Aclida.UTF_8_Storage;

package body Aclida.CLI.Failure_Messages
  with SPARK_Mode => On
is

   --  Separator between two later texts, as in the joined message.
   Separator : constant Aclida.UTF_8.UTF_8_String := "; ";

   --  The NUL character that delimits a dedupe entry.
   Mark : constant Aclida.UTF_8.UTF_8_String := [1 => Character'Val (0)];

   function Empty return Message_Data
   is (First_Text => Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (""),
       Later_Text => Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (""),
       Later_Full => False,
       Dedupe     => Aclida.CLI.Bounded_Stored_Text.To_Key_Store (""));

   function First_Length (Item : Message_Data) return Natural
   is (Aclida.CLI.Bounded_Stored_Text.Failure_Length (Item.First_Text));

   function First_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Bounded_Stored_Text.Failure_Value (Item.First_Text));

   function Later_Length (Item : Message_Data) return Natural
   is (Aclida.CLI.Bounded_Stored_Text.Failure_Length (Item.Later_Text));

   function Later_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Bounded_Stored_Text.Failure_Value (Item.Later_Text));

   function Is_Full (Item : Message_Data) return Boolean
   is (Item.Later_Full);

   function Key_Length (Item : Message_Data) return Natural
   is (Aclida.CLI.Bounded_Stored_Text.Key_Length (Item.Dedupe));

   function Key_Value (Item : Message_Data) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Bounded_Stored_Text.Key_Value (Item.Dedupe));

   function Key_Entry (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Entry_Text : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Mark);
   begin
      Aclida.UTF_8_Storage.Append (Entry_Text, Text);
      Aclida.UTF_8_Storage.Append (Entry_Text, Mark);
      return Aclida.UTF_8_Storage.Value (Entry_Text);
   end Key_Entry;

   function Join
     (Left : Aclida.UTF_8.UTF_8_String; Middle : Aclida.UTF_8.UTF_8_String; Right : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   is
      Joined : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Left);
   begin
      Aclida.UTF_8_Storage.Append (Joined, Middle);
      Aclida.UTF_8_Storage.Append (Joined, Right);
      return Aclida.UTF_8_Storage.Value (Joined);
   end Join;

   procedure Set_First (Item : in out Message_Data; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.First_Text := Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (Text);
   end Set_First;

   procedure Add_Text
     (Item    : in out Message_Data;
      Text    : Aclida.UTF_8.UTF_8_String;
      Was_Cut : Boolean;
      Marker  : Aclida.UTF_8.UTF_8_String;
      Keyed   : Boolean)
   is
      --  The lengths and the later texts on entry: the invariant relates them to the key.
      First_Len  : constant Natural := First_Length (Item);
      Later_Old  : constant Aclida.UTF_8.UTF_8_String := Later_Value (Item);
      Entry_Text : constant Aclida.UTF_8.UTF_8_String := Key_Entry (Text);
   begin
      --  The key is appended first: on entry the record is not full, so by the invariant its key is at
      --  most 2 * 65 536 + 4 octets, and one entry is at most 65 538 octets: the append fits.
      if Keyed then
         Aclida.CLI.Bounded_Stored_Text.Append_Key (Item.Dedupe, Entry_Text);
      end if;

      if First_Len = 0 then
         Item.First_Text := Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (Text);
      else
         declare
            Middle   : constant Aclida.UTF_8.UTF_8_String := (if Later_Old'Length = 0 then "" else Separator);
            Full     : constant Aclida.UTF_8.UTF_8_String := Join (Later_Old, Middle, Text);
            Cut_Text : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Failure_Cut.Cut (Full, Marker, Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS);
         begin
            --  The joined text is kept whole while it fits; otherwise its longest prefix that fits with
            --  the marker is kept, and the record is full.
            Item.Later_Text := Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (Cut_Text);
            Item.Later_Full := Was_Cut or else Full'Length > Aclida.CLI.Bounded_Stored_Text.MAX_STORED_FAILURE_OCTETS;
         end;
      end if;
   end Add_Text;

end Aclida.CLI.Failure_Messages;
