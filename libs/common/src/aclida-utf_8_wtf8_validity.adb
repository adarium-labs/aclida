-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.UTF_8_Width_Lemmas;
with Aclida.UTF_8_WTF8_Predicate;

package body Aclida.UTF_8_WTF8_Validity
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_8_Width_Lemmas;
   use Aclida.UTF_8_WTF8_Predicate;

   ---------------------
   -- Is_WTF_8_Prefix --
   ---------------------

   function Is_WTF_8_Prefix (Buffer : String; Length : Natural) return Boolean
   is (Satisfies (Buffer (Buffer'First .. Buffer'First + (Length - 1))));

   --------------------
   -- Ends_With_High --
   --------------------

   function Ends_With_High (Buffer : String; Length : Natural) return Boolean
   is (Length >= 3 and then Is_High_Triplet (Buffer (Buffer'First .. Buffer'First + (Length - 1)), Length - 3));

   -----------------
   -- Lemma_Empty --
   -----------------

   procedure Lemma_Empty (Buffer : String) is null;

   --  The octets of Old_Part are the first octets of New_Part.
   function Is_Prefix_Of (Old_Part, New_Part : String) return Boolean
   is (Old_Part'Length <= New_Part'Length
       and then (for all Index in 0 .. Old_Part'Length - 1 => Octet_At (Old_Part, Index) = Octet_At (New_Part, Index)))
   with Ghost, Global => null;

   --  The octets of New_Part from Kept on are those of the atom of Value.
   function Ends_With_Atom (New_Part : String; Kept, Value : Natural) return Boolean
   is (Value <= 16#10_FFFF#
       and then Kept <= New_Part'Length
       and then New_Part'Length - Kept = Encoded_Length (Value)
       and then (for all Index in 0 .. New_Part'Length - Kept - 1 =>
                   Octet_At (New_Part, Kept + Index) = Octet_At (Atom (Value), Index)))
   with Ghost, Global => null;

   --  An offset that Old_Part accounts for is accounted for by the longer string.
   procedure Lemma_Old_Accounted (Old_Part, New_Part : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Is_Prefix_Of (Old_Part, New_Part)
       and then Offset < Old_Part'Length
       and then Is_Accounted (Old_Part, Offset),
     Post   => Is_Accounted (New_Part, Offset);

   procedure Lemma_Old_Accounted (Old_Part, New_Part : String; Offset : Natural) is
   begin
      Lemma_Covered_Cases (Old_Part, Offset);
      Lemma_Covered_Cases (New_Part, Offset);
      if Sequence_Width_At (Old_Part, Offset) > 0 then
         Lemma_Sequence_Local (Old_Part, Offset, New_Part, Offset);
      end if;
      if Offset >= 1 and then Sequence_Width_At (Old_Part, Offset - 1) > 1 then
         Lemma_Sequence_Local (Old_Part, Offset - 1, New_Part, Offset - 1);
      end if;
      if Offset >= 2 and then Sequence_Width_At (Old_Part, Offset - 2) > 2 then
         Lemma_Sequence_Local (Old_Part, Offset - 2, New_Part, Offset - 2);
      end if;
      if Offset >= 3 and then Sequence_Width_At (Old_Part, Offset - 3) > 3 then
         Lemma_Sequence_Local (Old_Part, Offset - 3, New_Part, Offset - 3);
      end if;
   end Lemma_Old_Accounted;

   --  An offset of the atom is accounted for: the atom covers its own octets.
   procedure Lemma_Atom_Accounted (New_Part : String; Kept, Value, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Ends_With_Atom (New_Part, Kept, Value)
       and then Offset >= Kept
       and then Offset < New_Part'Length,
     Post   => Is_Accounted (New_Part, Offset);

   procedure Lemma_Atom_Accounted (New_Part : String; Kept, Value, Offset : Natural) is
   begin
      Lemma_Atom (Value);
      if Value not in 16#D800# .. 16#DFFF# then
         Lemma_Atom_Well_Formed (Value);
         Lemma_Sequence_Local (Atom (Value), 0, New_Part, Kept);
         Lemma_Covered_Cases (New_Part, Offset);
      end if;
   end Lemma_Atom_Accounted;

   --  No pair of triplets starts at Offset of New_Part.
   procedure Lemma_No_Pair (Old_Part, New_Part : String; Kept, Value, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Is_Prefix_Of (Old_Part, New_Part)
       and then Old_Part'Length = Kept
       and then Ends_With_Atom (New_Part, Kept, Value)
       and then (for all Index in 0 .. Kept - 1 => not Is_Joined_Pair (Old_Part, Index))
       and then (if Kept >= 3 and then Is_High_Triplet (Old_Part, Kept - 3) then Value not in 16#DC00# .. 16#DFFF#)
       and then Offset < New_Part'Length,
     Post   => not Is_Joined_Pair (New_Part, Offset);

   procedure Lemma_No_Pair (Old_Part, New_Part : String; Kept, Value, Offset : Natural) is
      pragma Unreferenced (Old_Part, New_Part, Kept, Offset);
   begin
      Lemma_Atom (Value);
      Lemma_Atom_Bytes (Value);
   end Lemma_No_Pair;

   --  The new prefix ends with a high-surrogate triplet exactly when the atom is one.
   procedure Lemma_Ends (New_Part : String; Kept, Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    => New_Part'First = 1 and then Ends_With_Atom (New_Part, Kept, Value),
     Post   => Ends_With_High (New_Part, New_Part'Length) = (Value in 16#D800# .. 16#DBFF#);

   procedure Lemma_Ends (New_Part : String; Kept, Value : Natural) is
      pragma Unreferenced (New_Part, Kept);
   begin
      Lemma_Atom (Value);
      Lemma_Atom_Bytes (Value);
   end Lemma_Ends;

   ------------------
   -- Lemma_Append --
   ------------------

   procedure Lemma_Append (Before, After : String; Kept, Written, Value : Natural) is
      Old_Part : constant String := Before (Before'First .. Before'First + (Kept - 1));
      New_Part : constant String := After (After'First .. After'First + (Written - 1));
   begin
      pragma Assert (Is_Prefix_Of (Old_Part, New_Part));
      pragma Assert (Ends_With_Atom (New_Part, Kept, Value));
      for Offset in 0 .. Written - 1 loop
         pragma Loop_Invariant (for all Index in 0 .. Offset - 1 => Is_Accounted (New_Part, Index));
         pragma Loop_Invariant (for all Index in 0 .. Offset - 1 => not Is_Joined_Pair (New_Part, Index));
         if Offset < Kept then
            Lemma_Old_Accounted (Old_Part, New_Part, Offset);
         else
            Lemma_Atom_Accounted (New_Part, Kept, Value, Offset);
         end if;
         Lemma_No_Pair (Old_Part, New_Part, Kept, Value, Offset);
      end loop;
      Lemma_Ends (New_Part, Kept, Value);
      pragma Assert (Satisfies (New_Part));
   end Lemma_Append;

   ----------------
   -- Lemma_Full --
   ----------------

   procedure Lemma_Full (Buffer : String) is
   begin
      pragma Assert (Buffer (Buffer'First .. Buffer'First + (Buffer'Length - 1)) = Buffer);
      Lemma_Satisfies (Buffer);
   end Lemma_Full;

end Aclida.UTF_8_WTF8_Validity;
