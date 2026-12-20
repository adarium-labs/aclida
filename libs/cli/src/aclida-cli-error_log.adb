-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Storage;

package body Aclida.CLI.Error_Log
  with SPARK_Mode => On
is

   function Empty return Log
   is ((Used => 0, Truncated => False, Entries => [others => <>]));

   function Message (Item : Log; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Bounded_Stored_Text.Failure_Value (Item.Entries (Index)));

   procedure Lemma_Cut_Statement (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String) is
   begin
      Aclida.CLI.Failure_Cut.Lemma_Cut_Prescribed (Text, TRUNCATION_MARKER, Result, MAX_MESSAGE_OCTETS);
   end Lemma_Cut_Statement;

   procedure Lemma_Same_Prefix (New_Log : Log; Old_Log : Log; Index : Positive) is null;

   procedure Add_Cut (Item : in out Log; Text : Aclida.UTF_8.UTF_8_String) is
      Kept : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Failure_Cut.Cut (Text, TRUNCATION_MARKER, MAX_MESSAGE_OCTETS);
   begin
      Item.Used := Item.Used + 1;
      Item.Entries (Item.Used) := Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (Kept);
   end Add_Cut;

   procedure Mark_Dropped (Item : in out Log) is
   begin
      Item.Truncated := True;
   end Mark_Dropped;

   function Join (Entries : Entry_Array; Used : Natural) return Aclida.UTF_8.UTF_8_String is
      Separator : constant Aclida.UTF_8.UTF_8_String := [1 => ASCII.LF];
      Whole     : Aclida.UTF_8_Storage.Stored_String;
   begin
      for I in 1 .. Used loop
         pragma Loop_Invariant (Aclida.UTF_8_Storage.Length (Whole) <= (I - 1) * (MAX_MESSAGE_OCTETS + 1));
         if I > 1 then
            Aclida.UTF_8_Storage.Append (Whole, Separator);
         end if;
         Aclida.UTF_8_Storage.Append (Whole, Aclida.CLI.Bounded_Stored_Text.Failure_Value (Entries (I)));
      end loop;
      return Aclida.UTF_8_Storage.Value (Whole);
   end Join;

end Aclida.CLI.Error_Log;
