-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Case_Mapping;

package body Aclida.CLI.Metadata_Table
  with SPARK_Mode => On
is

   --  Expression functions: their definitions are visible to the proof of this unit (the public
   --  contracts do not repeat them).
   function Count (Item : Table) return Natural
   is (Item.Used);

   function Empty return Table
   is ((Used => 0, Entries => [others => (Key => <>, Value => <>)]));

   function Equal_Case_Insensitive (Left, Right : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Left = Right
       or else Aclida.UTF_8.Case_Mapping.Simple_Lower (Left) = Aclida.UTF_8.Case_Mapping.Simple_Lower (Right));

   function Find (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      for I in 1 .. Item.Used loop
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 =>
                not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (J).Key), Key));
         if Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (I).Key), Key) then
            return I;
         end if;
         --  Ground fact of this iteration: the invariant holds for the next one.
         pragma Assert (not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (I).Key), Key));
      end loop;

      return 0;
   end Find;

   function Has (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Find (Item, Key) > 0);

   --  Empty unless an entry matches (the default of the storage is the empty text)
   function Value_Of (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (if Find (Item, Key) = 0 then "" else Aclida.UTF_8_Storage.Value (Item.Entries (Find (Item, Key)).Value));

   procedure Set (Item : in out Table; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) is
      Index : constant Natural := Find (Item, Key);
   begin
      if Index > 0 then
         --  The key exists: its entry takes the value, the count is unchanged. The entry keeps its key, so it
         --  still matches (ground instance for the proof of the lookup after the call).
         Item.Entries (Index).Value := Aclida.UTF_8_Storage.To_Stored (Value);
         pragma Assert (Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (Index).Key), Key));
         pragma
           Assert
             (for all J in 1 .. Index - 1 =>
                not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (J).Key), Key));
         pragma Assert (Find (Item, Key) = Index);
      else
         --  No entry has the key, so the precondition gives room for a new one.
         Item.Used := Item.Used + 1;
         Item.Entries (Item.Used) :=
           (Key => Aclida.UTF_8_Storage.To_Stored (Key), Value => Aclida.UTF_8_Storage.To_Stored (Value));
         pragma
           Assert
             (for all J in 1 .. Item.Used - 1 =>
                not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (J).Key), Key));
         pragma Assert (Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (Item.Used).Key), Key));
         pragma Assert (Find (Item, Key) = Item.Used);
      end if;
   end Set;

end Aclida.CLI.Metadata_Table;
