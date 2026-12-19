-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The length bound of a store is its type invariant: every operation below
--  keeps it, and the proof is local to this unit (O-U5b-23).

package body Aclida.CLI.Bounded_Stored_Text
  with SPARK_Mode => On
is

   function Failure_Value (Item : Failure_Store) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Text));

   function To_Failure_Store (Item : Aclida.UTF_8.UTF_8_String) return Failure_Store is
      Stored : constant Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Item);
   begin
      return (Text => Stored);
   end To_Failure_Store;

   procedure Append_Failure (Target : in out Failure_Store; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Aclida.UTF_8_Storage.Append (Target.Text, Item);
   end Append_Failure;

   function Key_Value (Item : Key_Store) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Text));

   function To_Key_Store (Item : Aclida.UTF_8.UTF_8_String) return Key_Store is
      Stored : constant Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Item);
   begin
      return (Text => Stored);
   end To_Key_Store;

   procedure Append_Key (Target : in out Key_Store; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Aclida.UTF_8_Storage.Append (Target.Text, Item);
   end Append_Key;

end Aclida.CLI.Bounded_Stored_Text;
