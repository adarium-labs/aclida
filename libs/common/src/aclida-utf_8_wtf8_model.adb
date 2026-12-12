-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.UTF_8_Width_Lemmas;

package body Aclida.UTF_8_WTF8_Model
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_8_Width_Lemmas;

   ----------------
   -- Count_From --
   ----------------

   function Count_From (S : String; Offset : Natural) return Natural
   is (if Offset >= S'Length then 0 else Step_Units (S, Offset) + Count_From (S, Offset + Step_Width (S, Offset)));

   ---------------
   -- Unit_From --
   ---------------

   function Unit_From (S : String; Offset, Index : Natural) return Natural
   is (if Offset >= S'Length
       then 0
       elsif Index < Step_Units (S, Offset)
       then Step_Unit (S, Offset, Index)
       else Unit_From (S, Offset + Step_Width (S, Offset), Index - Step_Units (S, Offset)));

   ----------------
   -- Walk_Valid --
   ----------------

   function Walk_Valid (S : String; Offset : Natural) return Boolean
   is (Offset = S'Length or else (Width (S, Offset) > 0 and then Walk_Valid (S, Offset + Step_Width (S, Offset))));

   ------------------
   -- Lemma_Unfold --
   ------------------

   procedure Lemma_Unfold (S : String; Offset : Natural) is null;

   ----------------
   -- Is_Aligned --
   ----------------

   function Is_Aligned (S : String; Offset, Done : Natural) return Boolean
   is (Done <= Count_From (S, 0)
       and then Count_From (S, Offset) = Count_From (S, 0) - Done
       and then (for all Index in 0 .. Count_From (S, Offset) - 1 =>
                   Unit_From (S, 0, Done + Index) = Unit_From (S, Offset, Index)));

   -------------------------
   -- Lemma_Aligned_Start --
   -------------------------

   procedure Lemma_Aligned_Start (S : String) is null;

   ------------------------
   -- Lemma_Aligned_Step --
   ------------------------

   procedure Lemma_Aligned_Step (S : String; Offset, Done : Natural) is
      Next  : constant Natural := Offset + Step_Width (S, Offset);
      Units : constant Positive := Step_Units (S, Offset);
   begin
      Lemma_Unfold (S, Offset);
      for Index in 0 .. Count_From (S, Next) - 1 loop
         pragma
           Loop_Invariant
             (for all Rank in 0 .. Index - 1 => Unit_From (S, 0, Done + Units + Rank) = Unit_From (S, Next, Rank));
         pragma Assert (Unit_From (S, 0, Done + (Units + Index)) = Unit_From (S, Offset, Units + Index));
         pragma Assert (Unit_From (S, Offset, Units + Index) = Unit_From (S, Next, Index));
      end loop;
   end Lemma_Aligned_Step;

   -----------------------
   -- Lemma_Aligned_End --
   -----------------------

   procedure Lemma_Aligned_End (S : String; Done : Natural) is null;

   -------------------
   -- Written_Match --
   -------------------

   function Written_Match (S : String; Units : Wide_String; Done : Natural) return Boolean
   is (Done <= Units'Length
       and then (for all Index in 0 .. Done - 1 => Wide_Character'Pos (Units (Index + 1)) = Unit_From (S, 0, Index)));

   -------------------------
   -- Lemma_Written_Empty --
   -------------------------

   procedure Lemma_Written_Empty (S : String; Units : Wide_String) is null;

   --  The element of rank Index of a match.
   procedure Lemma_Written_Get (S : String; Units : Wide_String; Done, Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Units'First = 1 and then Written_Match (S, Units, Done) and then Index < Done,
     Post   => Wide_Character'Pos (Units (Index + 1)) = Unit_From (S, 0, Index);

   procedure Lemma_Written_Get (S : String; Units : Wide_String; Done, Index : Natural) is null;

   --------------------------
   -- Lemma_Written_Extend --
   --------------------------

   procedure Lemma_Written_Extend (S : String; Old_Units, New_Units : Wide_String; Offset, Done : Natural) is
   begin
      Lemma_Aligned_Step (S, Offset, Done);
      for Index in 0 .. Done + Step_Units (S, Offset) - 1 loop
         if Index < Done then
            Lemma_Written_Get (S, Old_Units, Done, Index);
         else
            declare
               Rank : constant Natural := Index - Done;
            begin
               pragma Assert (Rank < Step_Units (S, Offset));
               pragma Assert (Done + Rank = Index);
               pragma Assert (Wide_Character'Pos (New_Units (Done + Rank + 1)) = Step_Unit (S, Offset, Rank));
               pragma Assert (Unit_From (S, 0, Done + Rank) = Step_Unit (S, Offset, Rank));
            end;
         end if;
         pragma
           Loop_Invariant
             (for all Rank in 0 .. Index => Wide_Character'Pos (New_Units (Rank + 1)) = Unit_From (S, 0, Rank));
      end loop;
   end Lemma_Written_Extend;

   ------------------------
   -- Lemma_Written_Full --
   ------------------------

   procedure Lemma_Written_Full (S : String; Units : Wide_String) is null;

   ------------------
   -- Prefix_Valid --
   ------------------

   function Prefix_Valid (S : String; Length : Natural) return Boolean
   is (Walk_Valid (S (S'First .. S'First + (Length - 1)), 0));

   --------------------
   -- Prefix_Decodes --
   --------------------

   function Prefix_Decodes (S : String; Length : Natural; Units : Wide_String; Count : Natural) return Boolean
   is (Count_From (S (S'First .. S'First + (Length - 1)), 0) = Count
       and then (for all Rank in 0 .. Count - 1 =>
                   Wide_Character'Pos (Units (Units'First + Rank))
                   = Unit_From (S (S'First .. S'First + (Length - 1)), 0, Rank)));

   ------------------------
   -- Lemma_Prefix_Empty --
   ------------------------

   procedure Lemma_Prefix_Empty (S : String; Units : Wide_String) is null;

   --  The walk of Old_Part from Offset, then the step of New_Part at the end of
   --  Old_Part (the atom): the walk of New_Part from Offset is the two, one
   --  after the other.
   procedure Lemma_Extend_At (Old_Part, New_Part : String; Offset : Natural)
   with
     Ghost,
     Global             => null,
     Pre                =>
       Offset <= Old_Part'Length
       and then Old_Part'Length < New_Part'Length
       and then (for all Index in 0 .. Old_Part'Length - 1 => Octet_At (Old_Part, Index) = Octet_At (New_Part, Index))
       and then Walk_Valid (Old_Part, Offset)
       and then Width (New_Part, Old_Part'Length) = New_Part'Length - Old_Part'Length,
     Post               =>
       Count_From (New_Part, Offset) = Count_From (Old_Part, Offset) + Step_Units (New_Part, Old_Part'Length)
       and then (for all Rank in 0 .. Count_From (Old_Part, Offset) - 1 =>
                   Unit_From (New_Part, Offset, Rank) = Unit_From (Old_Part, Offset, Rank))
       and then (for all Rank in 0 .. Step_Units (New_Part, Old_Part'Length) - 1 =>
                   Unit_From (New_Part, Offset, Count_From (Old_Part, Offset) + Rank)
                   = Step_Unit (New_Part, Old_Part'Length, Rank))
       and then Walk_Valid (New_Part, Offset),
     Subprogram_Variant => (Decreases => Old_Part'Length - Offset);

   procedure Lemma_Extend_At (Old_Part, New_Part : String; Offset : Natural) is
      Kept : constant Natural := Old_Part'Length;
   begin
      Lemma_Unfold (New_Part, Offset);
      if Offset < Kept then
         Lemma_Unfold (Old_Part, Offset);
         Lemma_Step_Local (Old_Part, Offset, New_Part, Offset);
         Lemma_Extend_At (Old_Part, New_Part, Offset + Step_Width (Old_Part, Offset));
      end if;
   end Lemma_Extend_At;

   -------------------------
   -- Lemma_Prefix_Extend --
   -------------------------

   procedure Lemma_Prefix_Extend
     (Old_Buffer, New_Buffer : String; Kept, Written, Value : Natural; Units : Wide_String; Count : Natural)
   is
      Old_Part : constant String := Old_Buffer (Old_Buffer'First .. Old_Buffer'First + (Kept - 1));
      New_Part : constant String := New_Buffer (New_Buffer'First .. New_Buffer'First + (Written - 1));
      Octets   : constant String := Atom (Value);
   begin
      pragma Assert (Wide_Character'Pos (Units (Units'First + Count)) = Scalar_Unit (Value, 0));
      pragma
        Assert
          (if Scalar_Units (Value) = 2
             then Wide_Character'Pos (Units (Units'First + Count + 1)) = Scalar_Unit (Value, 1));
      Lemma_Atom (Value);
      pragma Assert (for all Index in 0 .. Kept - 1 => Octet_At (Old_Part, Index) = Octet_At (New_Part, Index));
      pragma
        Assert
          (for all Index in 0 .. Written - Kept - 1 => Octet_At (New_Part, Kept + Index) = Octet_At (Octets, Index));
      Lemma_Step_Local (Octets, 0, New_Part, Kept);
      Lemma_Extend_At (Old_Part, New_Part, 0);
      pragma Assert (Step_Width (New_Part, Kept) = Written - Kept);
      pragma Assert (Step_Units (New_Part, Kept) = Scalar_Units (Value));
      for Rank in 0 .. Count + Scalar_Units (Value) - 1 loop
         if Rank < Count then
            pragma Assert (Wide_Character'Pos (Units (Units'First + Rank)) = Unit_From (Old_Part, 0, Rank));
            pragma Assert (Unit_From (New_Part, 0, Rank) = Unit_From (Old_Part, 0, Rank));
         else
            declare
               Index : constant Natural := Rank - Count;
            begin
               pragma Assert (Index < Scalar_Units (Value));
               pragma Assert (Count + Index = Rank);
               pragma Assert (Step_Unit (New_Part, Kept, Index) = Scalar_Unit (Value, Index));
               pragma Assert (Count_From (Old_Part, 0) = Count);
               pragma
                 Assert (Unit_From (New_Part, 0, Count_From (Old_Part, 0) + Index) = Step_Unit (New_Part, Kept, Index));
               if Index = 0 then
                  pragma Assert (Wide_Character'Pos (Units (Units'First + Rank)) = Scalar_Unit (Value, 0));
               else
                  pragma Assert (Index = 1 and then Scalar_Units (Value) = 2);
                  pragma Assert (Wide_Character'Pos (Units (Units'First + Rank)) = Scalar_Unit (Value, 1));
               end if;
               pragma Assert (Wide_Character'Pos (Units (Units'First + Rank)) = Unit_From (New_Part, 0, Rank));
            end;
         end if;
         pragma
           Loop_Invariant
             (for all Index in 0 .. Rank =>
                Wide_Character'Pos (Units (Units'First + Index)) = Unit_From (New_Part, 0, Index));
      end loop;
   end Lemma_Prefix_Extend;

   -----------------------
   -- Lemma_Prefix_Full --
   -----------------------

   procedure Lemma_Prefix_Full (S : String; Units : Wide_String) is
      pragma Unreferenced (Units);
   begin
      pragma Assert (S (S'First .. S'First + (S'Length - 1)) = S);
   end Lemma_Prefix_Full;

   -------------------------
   -- Lemma_Decodes_Equal --
   -------------------------

   procedure Lemma_Decodes_Equal (S : String; Left, Right : Wide_String) is
      pragma Unreferenced (S);
   begin
      pragma Assert (Left'Length = Right'Length);
      pragma
        Assert
          (for all Index in 0 .. Left'Length - 1 =>
             Wide_Character'Pos (Left (Left'First + Index)) = Wide_Character'Pos (Right (Right'First + Index)));
      pragma Assert (for all Index in 0 .. Left'Length - 1 => Left (Left'First + Index) = Right (Right'First + Index));
   end Lemma_Decodes_Equal;

   ----------------------------
   -- Lemma_Decodes_Of_Equal --
   ----------------------------

   procedure Lemma_Decodes_Of_Equal (S : String; Left, Right : Wide_String) is
   begin
      pragma Assert (Left'Length = Right'Length);
      for Index in 0 .. Left'Length - 1 loop
         pragma Assert (Left (Left'First + Index) = Right (Right'First + Index));
         pragma
           Loop_Invariant
             (for all Rank in 0 .. Index => Wide_Character'Pos (Right (Right'First + Rank)) = Unit_From (S, 0, Rank));
      end loop;
   end Lemma_Decodes_Of_Equal;

end Aclida.UTF_8_WTF8_Model;
