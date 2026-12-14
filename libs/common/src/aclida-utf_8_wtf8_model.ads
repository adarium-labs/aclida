-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The ghost model of the UTF-16 code units that a WTF-8 string stands for
--  (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  The walk of a WTF-8 string takes one step per octet sequence: a well-formed
--  UTF-8 sequence or a surrogate triplet, else one octet. A step of four
--  octets gives a high and a low surrogate code unit, any other step one code
--  unit (a surrogate triplet gives the surrogate it holds). Count_From and
--  Unit_From are the number of the code units of the walk from a step to the
--  end, and the code unit of a given rank; Decodes states that a Wide_String
--  is the sequence of all of them. Their definitions are in the body only; a
--  client reaches one step of them through Lemma_Unfold, so that no proof of
--  a loop carries a recursive definition.
--
--  This is the specification of Aclida.UTF_8.WTF_8.To_UTF_16. The child
--  Aclida.UTF_8_WTF8_Model.Prefix has the lemmas that From_UTF_16 needs to
--  reach it.

with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_WTF8_Model
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The number of code units of the step at Offset: two for four octets.
   function Step_Units (S : String; Offset : Natural) return Positive
   is (if Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset) = 4 then 2 else 1)
   with Ghost, Global => null, Pre => Offset < S'Length;

   --  The code unit of rank Index (zero-based) of the step at Offset.
   function Step_Unit (S : String; Offset, Index : Natural) return Natural
   is (if Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset) = 4
       then
         (if Index = 0
          then 16#D800# + (Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset) - 16#1_0000#) / 1024
          else 16#DC00# + (Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset) - 16#1_0000#) mod 1024)
       else Aclida.UTF_8_WTF8_Steps.Code_Point (S, Offset))
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Index < Step_Units (S, Offset),
     Post   => Step_Unit'Result <= 16#FFFF#;

   --  The number of code units of the walk of S from the step at Offset.
   function Count_From (S : String; Offset : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Offset <= S'Length,
     Post               =>
       Count_From'Result <= S'Length - Offset and then (if Offset = S'Length then Count_From'Result = 0),
     Subprogram_Variant => (Decreases => S'Length - Offset);

   --  The code unit of rank Index of the walk of S from the step at Offset.
   function Unit_From (S : String; Offset, Index : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Offset <= S'Length,
     Post               => Unit_From'Result <= 16#FFFF#,
     Subprogram_Variant => (Decreases => S'Length - Offset);

   --  Every step of the walk of S from Offset is a well-formed sequence or a
   --  surrogate triplet.
   function Walk_Valid (S : String; Offset : Natural) return Boolean
   with
     Ghost,
     Global             => null,
     Pre                => Offset <= S'Length,
     Post               => (if Offset = S'Length then Walk_Valid'Result),
     Subprogram_Variant => (Decreases => S'Length - Offset);

   --  One step of Count_From, Unit_From and Walk_Valid: the step at Offset, then
   --  the walk from the next one.
   procedure Lemma_Unfold (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length,
     Post   =>
       Count_From (S, Offset)
       = Step_Units (S, Offset) + Count_From (S, Offset + Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset))
       and then Walk_Valid (S, Offset)
                = (Aclida.UTF_8_WTF8_Steps.Width (S, Offset) > 0
                   and then Walk_Valid (S, Offset + Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset)))
       and then (for all Index in 0 .. Count_From (S, Offset) - 1 =>
                   Unit_From (S, Offset, Index)
                   = (if Index < Step_Units (S, Offset)
                      then Step_Unit (S, Offset, Index)
                      else
                        Unit_From
                          (S,
                           Offset + Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset),
                           Index - Step_Units (S, Offset))));

   --  The code units of Units are exactly those of the walk of S.
   function Decodes (S : String; Units : Wide_String) return Boolean
   is (Units'Length = Count_From (S, 0)
       and then (for all Index in 0 .. Units'Length - 1 =>
                   Wide_Character'Pos (Units (Units'First + Index)) = Unit_From (S, 0, Index)))
   with Ghost, Global => null;

   --  The loop of To_UTF_16 has walked S from 0 to Offset and written Done code
   --  units, which are the first of the walk: the walk from Offset is the rest.
   function Is_Aligned (S : String; Offset, Done : Natural) return Boolean
   with Ghost, Global => null, Pre => Offset <= S'Length;

   --  Nothing walked, nothing written.
   procedure Lemma_Aligned_Start (S : String)
   with Ghost, Global => null, Post => Is_Aligned (S, 0, 0);

   --  The step at Offset writes its code units next.
   procedure Lemma_Aligned_Step (S : String; Offset, Done : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Is_Aligned (S, Offset, Done),
     Post   =>
       Is_Aligned (S, Offset + Aclida.UTF_8_WTF8_Steps.Step_Width (S, Offset), Done + Step_Units (S, Offset))
       and then Done + Step_Units (S, Offset) <= Count_From (S, 0)
       and then (for all Index in 0 .. Step_Units (S, Offset) - 1 =>
                   Unit_From (S, 0, Done + Index) = Step_Unit (S, Offset, Index));

   --  Everything walked: the code units written are all of the walk.
   procedure Lemma_Aligned_End (S : String; Done : Natural)
   with Ghost, Global => null, Pre => Is_Aligned (S, S'Length, Done), Post => Done = Count_From (S, 0);

   --  The first Done code units of Units (which starts at 1) are the first Done
   --  of the walk of S.
   function Written_Match (S : String; Units : Wide_String; Done : Natural) return Boolean
   with Ghost, Global => null, Pre => Units'First = 1;

   --  No code unit written is a match.
   procedure Lemma_Written_Empty (S : String; Units : Wide_String)
   with Ghost, Global => null, Pre => Units'First = 1, Post => Written_Match (S, Units, 0);

   --  The code units of the step at Offset, written after the Done first ones,
   --  keep the match.
   procedure Lemma_Written_Extend (S : String; Old_Units, New_Units : Wide_String; Offset, Done : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Old_Units'First = 1
       and then New_Units'First = 1
       and then Old_Units'Length = New_Units'Length
       and then Is_Aligned (S, Offset, Done)
       and then Written_Match (S, Old_Units, Done)
       and then Done + Step_Units (S, Offset) <= New_Units'Length
       and then (for all Index in 1 .. Done => New_Units (Index) = Old_Units (Index))
       and then (for all Index in 0 .. Step_Units (S, Offset) - 1 =>
                   Wide_Character'Pos (New_Units (Done + Index + 1)) = Step_Unit (S, Offset, Index)),
     Post   => Written_Match (S, New_Units, Done + Step_Units (S, Offset));

   --  Every code unit of the walk written: Units is its decoding.
   procedure Lemma_Written_Full (S : String; Units : Wide_String)
   with
     Ghost,
     Global => null,
     Pre    =>
       Units'First = 1 and then Units'Length = Count_From (S, 0) and then Written_Match (S, Units, Units'Length),
     Post   => Decodes (S, Units);

   --  The code units of the scalar Value: two for a code point above U+FFFF.
   function Scalar_Units (Value : Natural) return Positive
   is (if Value >= 16#1_0000# then 2 else 1)
   with Ghost;

   --  The code unit of rank Index of the scalar Value.
   function Scalar_Unit (Value, Index : Natural) return Natural
   is (if Value >= 16#1_0000#
       then (if Index = 0 then 16#D800# + (Value - 16#1_0000#) / 1024 else 16#DC00# + (Value - 16#1_0000#) mod 1024)
       else Value)
   with Ghost, Pre => Index < Scalar_Units (Value);

   --  The first Length octets of S (which starts at 1) are a walk of valid steps.
   function Prefix_Valid (S : String; Length : Natural) return Boolean
   with Ghost, Global => null, Pre => S'First = 1 and then Length <= S'Length;

   --  The walk of the first Length octets of S has Count code units, which are
   --  the first Count of Units.
   function Prefix_Decodes (S : String; Length : Natural; Units : Wide_String; Count : Natural) return Boolean
   with Ghost, Global => null, Pre => S'First = 1 and then Length <= S'Length and then Count <= Units'Length;

   --  No octet written, no code unit consumed.
   procedure Lemma_Prefix_Empty (S : String; Units : Wide_String)
   with Ghost, Global => null, Pre => S'First = 1, Post => Prefix_Valid (S, 0) and then Prefix_Decodes (S, 0, Units, 0);

   --  The octets of the atom of Value, written after the Kept first octets of
   --  Old_Buffer, are one step more of the walk, which has the code units of
   --  Value.
   procedure Lemma_Prefix_Extend
     (Old_Buffer, New_Buffer : String; Kept, Written, Value : Natural; Units : Wide_String; Count : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Old_Buffer'First = 1
       and then New_Buffer'First = 1
       and then Kept <= Old_Buffer'Length
       and then Written <= New_Buffer'Length
       and then Value <= 16#10_FFFF#
       and then Written - Kept = Aclida.UTF_8_WTF8_Steps.Encoded_Length (Value)
       and then (for all Index in 1 .. Kept => New_Buffer (Index) = Old_Buffer (Index))
       and then (for all Index in 1 .. Written - Kept =>
                   New_Buffer (Kept + Index) = Aclida.UTF_8_WTF8_Steps.Atom (Value) (Index))
       and then Count <= Units'Length
       and then Scalar_Units (Value) <= Units'Length - Count
       and then Prefix_Valid (Old_Buffer, Kept)
       and then Prefix_Decodes (Old_Buffer, Kept, Units, Count)
       and then (for all Rank in 0 .. Scalar_Units (Value) - 1 =>
                   Wide_Character'Pos (Units (Units'First + Count + Rank)) = Scalar_Unit (Value, Rank)),
     Post   =>
       Prefix_Valid (New_Buffer, Written)
       and then Prefix_Decodes (New_Buffer, Written, Units, Count + Scalar_Units (Value));

   --  The whole buffer decodes into the code units consumed.
   procedure Lemma_Prefix_Full (S : String; Units : Wide_String)
   with
     Ghost,
     Global => null,
     Pre    => S'First = 1 and then Prefix_Decodes (S, S'Length, Units, Units'Length),
     Post   => Decodes (S, Units);

   --  A walk has one decoding.
   procedure Lemma_Decodes_Equal (S : String; Left, Right : Wide_String)
   with Ghost, Global => null, Pre => Decodes (S, Left) and then Decodes (S, Right), Post => Left = Right;

   --  A decoding that is equal to a Wide_String decodes the same walk.
   procedure Lemma_Decodes_Of_Equal (S : String; Left, Right : Wide_String)
   with Ghost, Global => null, Pre => Decodes (S, Left) and then Left = Right, Post => Decodes (S, Right);

end Aclida.UTF_8_WTF8_Model;
