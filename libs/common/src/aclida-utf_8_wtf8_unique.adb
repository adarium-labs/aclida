-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_WTF8_Predicate;
with Aclida.UTF_8_WTF8_Steps;
with Aclida.UTF_8_Width_Lemmas;
with Aclida.UTF_8_WTF8_Valid;

package body Aclida.UTF_8_WTF8_Unique
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_WTF8_Model;
   use Aclida.UTF_8_WTF8_Predicate;
   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_8_Width_Lemmas;

   --  A step that gives a high surrogate alone is not followed by a step that
   --  gives a low surrogate alone.
   procedure Lemma_High_Then_Not_Low (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Width (S, Offset) > 0
       and then Step_Units (S, Offset) = 1
       and then Step_Unit (S, Offset, 0) in 16#D800# .. 16#DBFF#
       and then not Is_Joined_Pair (S, Offset)
       and then Offset + Step_Width (S, Offset) < S'Length
       and then Width (S, Offset + Step_Width (S, Offset)) > 0,
     Post   => Step_Unit (S, Offset + Step_Width (S, Offset), 0) not in 16#DC00# .. 16#DFFF#;

   procedure Lemma_High_Then_Not_Low (S : String; Offset : Natural) is null;

   --  One side gives a high surrogate alone and the other gives the pair: the
   --  string with the pair is not followed...: impossible.
   procedure Lemma_Not_Mixed (Four, Three : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < Four'Length
       and then Offset < Three'Length
       and then Walk_Valid (Four, Offset)
       and then Walk_Valid (Three, Offset)
       and then not Is_Joined_Pair (Three, Offset)
       and then Count_From (Four, Offset) = Count_From (Three, Offset)
       and then (for all Rank in 0 .. Count_From (Four, Offset) - 1 =>
                   Unit_From (Four, Offset, Rank) = Unit_From (Three, Offset, Rank))
       and then Step_Units (Four, Offset) = 2
       and then Step_Units (Three, Offset) = 1,
     Post   => False;

   procedure Lemma_Not_Mixed (Four, Three : String; Offset : Natural) is
      Next : constant Natural := Offset + Step_Width (Three, Offset);
   begin
      Lemma_Unfold (Four, Offset);
      Lemma_Unfold (Three, Offset);
      pragma Assert (Count_From (Three, Offset) >= 2);
      pragma Assert (Next < Three'Length);
      Lemma_Unfold (Three, Next);
      Lemma_High_Then_Not_Low (Three, Offset);
   end Lemma_Not_Mixed;

   --  Two valid steps with the same code units have the same width and octets.
   procedure Lemma_Same_Step (Left, Right : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < Left'Length
       and then Offset < Right'Length
       and then Width (Left, Offset) > 0
       and then Width (Right, Offset) > 0
       and then Step_Units (Left, Offset) = Step_Units (Right, Offset)
       and then (for all Rank in 0 .. Step_Units (Left, Offset) - 1 =>
                   Step_Unit (Left, Offset, Rank) = Step_Unit (Right, Offset, Rank)),
     Post   =>
       Width (Left, Offset) = Width (Right, Offset)
       and then (for all Index in 0 .. Width (Left, Offset) - 1 =>
                   Octet_At (Left, Offset + Index) = Octet_At (Right, Offset + Index));

   procedure Lemma_Same_Step (Left, Right : String; Offset : Natural) is
   begin
      Lemma_Step_Is_Atom (Left, Offset);
      Lemma_Step_Is_Atom (Right, Offset);
      if Step_Units (Left, Offset) = 1 then
         pragma Assert (Step_Unit (Left, Offset, 0) = Step_Unit (Right, Offset, 0));
         pragma Assert (Code_Point (Left, Offset) = Code_Point (Right, Offset));
      else
         pragma Assert (Step_Unit (Left, Offset, 0) = Step_Unit (Right, Offset, 0));
         pragma Assert (Step_Unit (Left, Offset, 1) = Step_Unit (Right, Offset, 1));
         pragma Assert (Code_Point (Left, Offset) = Code_Point (Right, Offset));
      end if;
   end Lemma_Same_Step;

   --  The code unit of rank Index + Step_Units of the walk is the rank Index of
   --  the walk after the step.
   procedure Lemma_Tail (S : String; Offset, Rank : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Rank < Count_From (S, Offset + Step_Width (S, Offset)),
     Post   =>
       Unit_From (S, Offset + Step_Width (S, Offset), Rank) = Unit_From (S, Offset, Rank + Step_Units (S, Offset));

   procedure Lemma_Tail (S : String; Offset, Rank : Natural) is
      pragma Unreferenced (Rank);
   begin
      Lemma_Unfold (S, Offset);
   end Lemma_Tail;

   --  Two walks that give the same code units from Offset are the same octets.
   procedure Lemma_Same_From (Left, Right : String; Offset : Natural)
   with
     Ghost,
     Global             => null,
     Pre                =>
       Offset <= Left'Length
       and then Offset <= Right'Length
       and then Walk_Valid (Left, Offset)
       and then Walk_Valid (Right, Offset)
       and then (for all Index in 0 .. Left'Length - 1 => not Is_Joined_Pair (Left, Index))
       and then (for all Index in 0 .. Right'Length - 1 => not Is_Joined_Pair (Right, Index))
       and then Count_From (Left, Offset) = Count_From (Right, Offset)
       and then (for all Rank in 0 .. Count_From (Left, Offset) - 1 =>
                   Unit_From (Left, Offset, Rank) = Unit_From (Right, Offset, Rank)),
     Post               =>
       Left'Length = Right'Length
       and then (for all Index in Offset .. Left'Length - 1 => Octet_At (Left, Index) = Octet_At (Right, Index)),
     Subprogram_Variant => (Decreases => Left'Length - Offset);

   procedure Lemma_Same_From (Left, Right : String; Offset : Natural) is
   begin
      if Count_From (Left, Offset) = 0 then
         if Offset < Left'Length then
            Lemma_Unfold (Left, Offset);
         end if;
         if Offset < Right'Length then
            Lemma_Unfold (Right, Offset);
         end if;
      else
         Lemma_Unfold (Left, Offset);
         Lemma_Unfold (Right, Offset);
         pragma Assert (Offset < Left'Length and then Offset < Right'Length);
         pragma Assert (Step_Unit (Left, Offset, 0) = Step_Unit (Right, Offset, 0));
         if Step_Units (Left, Offset) /= Step_Units (Right, Offset) then
            if Step_Units (Left, Offset) = 2 then
               Lemma_Not_Mixed (Left, Right, Offset);
            else
               Lemma_Not_Mixed (Right, Left, Offset);
            end if;
         end if;
         declare
            Units : constant Positive := Step_Units (Left, Offset);
            Wide  : constant Positive := Step_Width (Left, Offset);
         begin
            pragma Assert (Step_Units (Right, Offset) = Units);
            pragma
              Assert
                (for all Rank in 0 .. Units - 1 => Step_Unit (Left, Offset, Rank) = Step_Unit (Right, Offset, Rank));
            Lemma_Same_Step (Left, Right, Offset);
            pragma Assert (Step_Width (Right, Offset) = Wide);
            for Rank in 0 .. Count_From (Left, Offset + Wide) - 1 loop
               Lemma_Tail (Left, Offset, Rank);
               Lemma_Tail (Right, Offset, Rank);
               pragma
                 Loop_Invariant
                   (for all Index in 0 .. Rank =>
                      Unit_From (Left, Offset + Wide, Index) = Unit_From (Right, Offset + Wide, Index));
            end loop;
            Lemma_Same_From (Left, Right, Offset + Wide);
            for Index in Offset .. Left'Length - 1 loop
               if Index < Offset + Wide then
                  pragma Assert (Index - Offset < Width (Left, Offset));
               end if;
               pragma
                 Loop_Invariant (for all Step in Offset .. Index => Octet_At (Left, Step) = Octet_At (Right, Step));
            end loop;
         end;
      end if;
   end Lemma_Same_From;

   --  Two strings of equal length with the same octet at every offset are equal.
   procedure Lemma_Equal_Octets (Left, Right : String)
   with
     Ghost,
     Global => null,
     Pre    =>
       Left'Length = Right'Length
       and then (for all Index in 0 .. Left'Length - 1 => Octet_At (Left, Index) = Octet_At (Right, Index)),
     Post   => Left = Right;

   procedure Lemma_Equal_Octets (Left, Right : String) is
   begin
      for Index in 0 .. Left'Length - 1 loop
         pragma Assert (Left (Left'First + Index) = Right (Right'First + Index));
         pragma Loop_Invariant (for all Step in 0 .. Index => Left (Left'First + Step) = Right (Right'First + Step));
      end loop;
      pragma Assert (for all Index in 0 .. Left'Length - 1 => Left (Left'First + Index) = Right (Right'First + Index));
   end Lemma_Equal_Octets;

   -------------------
   -- Lemma_Unique --
   -------------------

   procedure Lemma_Unique (Left, Right : String; Units : Wide_String) is
      pragma Unreferenced (Units);
   begin
      Lemma_Of_Is_WTF_8 (Left);
      Lemma_Of_Is_WTF_8 (Right);
      Aclida.UTF_8_WTF8_Valid.Lemma_Walk_Valid (Left);
      Aclida.UTF_8_WTF8_Valid.Lemma_Walk_Valid (Right);
      Lemma_Same_From (Left, Right, 0);
      Lemma_Equal_Octets (Left, Right);
   end Lemma_Unique;

end Aclida.UTF_8_WTF8_Unique;
