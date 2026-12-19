-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The metadata store of a run: a bounded table of key-value UTF-8 texts
--  (private, SPARK, ADR-0045, human decision A-U5b-41).
--
--  @description
--  The table is kept out of Aclida.CLI.Context so that the proof of its
--  operations runs in a small context. A key matches an entry whose key has the
--  same simple (Unicode) lower case (O-U5b-22). The first matching entry wins.
--  An existing key keeps its key text and takes the new value; a new key is
--  appended while the table has room.
--
--  The unit is private to Aclida.CLI; Aclida.CLI.Context delegates its metadata
--  operations to it.

with Aclida.UTF_8;
with Aclida_Cli_Config;
private with Aclida.UTF_8_Storage;

private package Aclida.CLI.Metadata_Table
  with SPARK_Mode => On, Always_Terminates
is

   --  Maximum number of entries
   Max_Entries : constant := Aclida_Cli_Config.Max_Metadata;

   type Table is private;

   --  Number of entries.
   function Count (Item : Table) return Natural
   with Global => null, Post => Count'Result <= Max_Entries;

   --  The table without entry.
   function Empty return Table
   with Global => null, Post => Count (Empty'Result) = 0;

   --  True when an entry matches Key.
   function Has (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Boolean
   with Global => null;

   --  The value of the first entry matching Key, the empty text when none matches.
   function Value_Of (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  An existing key (matching as Has) takes the value and keeps its key text; a new key is appended.
   procedure Set (Item : in out Table; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Has (Item, Key) or else Count (Item) < Max_Entries,
     Post   =>
       Count (Item) = (if Has (Item'Old, Key) then Count (Item'Old) else Count (Item'Old) + 1)
       and then Has (Item, Key)
       and then Value_Of (Item, Key) = Value;

private

   --  One entry: its key and its value, UTF-8 text in private storage.
   type Metadata_Entry is record
      Key   : Aclida.UTF_8_Storage.Stored_String;
      Value : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The first Count elements are the stored entries, in order. A plain array keeps the proof of the
   --  table on its own, not on a container model.
   subtype Slot_Count is Natural range 0 .. Max_Entries;
   type Entry_Array is array (Positive range 1 .. Max_Entries) of Metadata_Entry;

   --  No entry is stored past Count: every slot holds the empty texts (default initialisation of the storage).
   type Table is record
      Used    : Slot_Count := 0;
      Entries : Entry_Array;
   end record;

   --  Key equality: the simple (Unicode) lower case of both. The first disjunct gives the match of a key
   --  with itself directly, whatever the bounds of the texts; it does not change the relation.
   function Equal_Case_Insensitive (Left, Right : Aclida.UTF_8.UTF_8_String) return Boolean
   with Global => null;

   --  Position of the first entry matching Key, 0 when no entry matches. A positive result is a matching
   --  entry and no entry before it matches.
   function Find (Item : Table; Key : Aclida.UTF_8.UTF_8_String) return Natural
   with
     Global => null,
     Post   =>
       Find'Result <= Item.Used
       and then (if Find'Result = 0
                 then
                   (for all I in 1 .. Item.Used =>
                      not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (I).Key), Key))
                 else
                   Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (Find'Result).Key), Key)
                   and then (for all J in 1 .. Find'Result - 1 =>
                               not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Item.Entries (J).Key), Key)));

end Aclida.CLI.Metadata_Table;
