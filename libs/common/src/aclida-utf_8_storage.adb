-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Storage
  with SPARK_Mode
is

   use Ada.Strings.Unbounded;

   -----------
   -- Value --
   -----------

   function Value (Item : Stored_String) return Aclida.UTF_8.UTF_8_String
   is (To_String (Item.Bytes));

   ---------------
   -- To_Stored --
   ---------------

   function To_Stored (Item : Aclida.UTF_8.UTF_8_String) return Stored_String is
      Result : constant Stored_String := (Bytes => To_Unbounded_String (Item));
   begin
      pragma Assert (To_String (Result.Bytes) = Item);
      Aclida.UTF_8.Lemma_Equal_Content (To_String (Result.Bytes), Item);
      pragma Assert (Aclida.UTF_8.Is_Well_Formed (To_String (Result.Bytes)));
      return Result;
   end To_Stored;

   --  Lemma as a ghost function: appending well-formed Item to well-formed
   --  Before gives a well-formed After, whatever the bounds of After.
   function Appended_Is_Well_Formed (Before, Item, After : String) return Boolean
   with
     Ghost,
     Global => null,
     Pre    =>
       Aclida.UTF_8.Is_Well_Formed (Before)
       and then Aclida.UTF_8.Is_Well_Formed (Item)
       and then (if Before'Length > 0 then Item'Length <= Positive'Last - Before'Last)
       and then After = Before & Item,
     Post   => Appended_Is_Well_Formed'Result and then Aclida.UTF_8.Is_Well_Formed (After);

   function Appended_Is_Well_Formed (Before, Item, After : String) return Boolean is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Before, Item);
      Aclida.UTF_8.Lemma_Equal_Content (After, Before & Item);
      return True;
   end Appended_Is_Well_Formed;

   --  RM 6.1.1 (27): the prefix of a potentially unevaluated 'Old must
   --  statically name an entity, unless Unevaluated_Use_Of_Old is Allow. The
   --  postcondition of Append_Bytes needs "and then" (-gnatyB) with
   --  To_String (Bytes)'Old in its right operand; under Allow that 'Old value
   --  is evaluated on entry, exactly as with the former "and", so the
   --  contract and its proof are unchanged.
   pragma Unevaluated_Use_Of_Old (Allow);

   --  Appends to the octets and states, in its postcondition, that the result
   --  is well formed. The other forms tried (a ghost expression function
   --  holding the conjunction, To_String (Bytes'Old)) leave checks of this
   --  unit at the step limit. The old value is named only through 'Old in
   --  that postcondition, never by a ghost constant in Append: GNAT 16.1.0
   --  stops with "GNAT BUG DETECTED ... decl.cc:489" on an unconstrained
   --  ghost constant in this body when it is compiled with -O2 and without
   --  -gnata (seen in the libs/cli build, reproduced with gcc -c -O2).
   procedure Append_Bytes (Bytes : in out Unbounded_String; Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Aclida.UTF_8.Is_Well_Formed (To_String (Bytes)) and then Item'Length <= Natural'Last - Length (Bytes),
     Post   =>
       To_String (Bytes) = To_String (Bytes)'Old & Item
       and then Appended_Is_Well_Formed (To_String (Bytes)'Old, Item, To_String (Bytes));

   procedure Append_Bytes (Bytes : in out Unbounded_String; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Append (Bytes, Item);
   end Append_Bytes;

   ------------
   -- Append --
   ------------

   procedure Append (Target : in out Stored_String; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      pragma Assert (Length (Target) = Length (Target.Bytes));
      Append_Bytes (Target.Bytes, Item);
      --  The invariant of Target, stated apart: proved inside the inlined
      --  invariant check, it reaches the step limit.
      pragma Assert (Aclida.UTF_8.Is_Well_Formed (To_String (Target.Bytes)));
   end Append;

   overriding
   function "=" (Left, Right : Stored_String) return Boolean
   is (Value (Left) = Value (Right));

end Aclida.UTF_8_Storage;
