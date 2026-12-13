-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The walk of a sequence of UTF-16 code units, one scalar at a time: the text
--  of the units, the number of scalars, and the raw WTF-8 octets before a
--  scalar boundary (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  A step of the walk consumes either a valid surrogate pair (a high surrogate
--  D800..DBFF followed by a low surrogate DC00..DFFF: two code units, one
--  scalar, four raw octets) or one other code unit (one scalar; a lone
--  surrogate is one scalar of three raw octets, its text is one U+FFFD of
--  three octets). The text of the units is the UTF-8 text of the scalars, and
--  its octets are the same count as the raw WTF-8 octets of each step: the
--  raw octets before the k-th scalar boundary are the text octets before it.
--
--  The ghost model of the raw octets from a step to the end is
--  Aclida.UTF_16_Walk.Model.Raw_From: the loops of the body keep it as an
--  invariant, and its Lemma_Unfold gives one step of it.

with Aclida.UTF_8;
with Aclida.UTF_8_WTF8_Encode;
with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_16_Walk
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   --  The longest run of code units: three times it is a Natural.
   MAX_UNITS : constant Natural := Natural'Last / 3;

   --  The code unit at zero-based Index.
   function Unit_At (Units : Wide_String; Index : Natural) return Natural
   is (Wide_Character'Pos (Units (Units'First + Index)))
   with Global => null, Pre => Index < Units'Length;

   --  The step at Index is a valid surrogate pair.
   function Is_Pair (Units : Wide_String; Index : Natural) return Boolean
   is (Index < Units'Length - 1
       and then Unit_At (Units, Index) in 16#D800# .. 16#DBFF#
       and then Unit_At (Units, Index + 1) in 16#DC00# .. 16#DFFF#)
   with Global => null, Pre => Index <= Units'Length;

   --  The number of code units the step at Index consumes (one or two).
   function Units_Of_Step (Units : Wide_String; Index : Natural) return Positive
   with
     Global => null,
     Pre    => Index < Units'Length,
     Post   =>
       Index + Units_Of_Step'Result <= Units'Length
       and then Units_Of_Step'Result <= 2
       and then (Units_Of_Step'Result = 2) = Is_Pair (Units, Index);

   --  The number of raw WTF-8 octets of the step at Index (at most four).
   function Octets_Of_Step (Units : Wide_String; Index : Natural) return Positive
   is (if Is_Pair (Units, Index)
       then 4
       elsif Unit_At (Units, Index) < 16#80#
       then 1
       elsif Unit_At (Units, Index) < 16#800#
       then 2
       else 3)
   with Global => null, Pre => Index < Units'Length, Post => Octets_Of_Step'Result <= 4;

   --  The scalar of the step at Index: a pair's code point, else the unit, with
   --  an unpaired surrogate replaced by U+FFFD.
   function Scalar_Of_Step (Units : Wide_String; Index : Natural) return Natural
   is (if Is_Pair (Units, Index)
       then 16#1_0000# + (Unit_At (Units, Index) - 16#D800#) * 1024 + (Unit_At (Units, Index + 1) - 16#DC00#)
       elsif Unit_At (Units, Index) in 16#D800# .. 16#DFFF#
       then 16#FFFD#
       else Unit_At (Units, Index))
   with
     Global => null,
     Pre    => Index < Units'Length,
     Post   => Scalar_Of_Step'Result <= 16#10_FFFF# and then Scalar_Of_Step'Result not in 16#D800# .. 16#DFFF#;

   --  The encoded length of the scalar of a step is the raw octets of the step.
   procedure Lemma_Scalar_Octets (Units : Wide_String; Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Index < Units'Length,
     Post   => Aclida.UTF_8_WTF8_Steps.Encoded_Length (Scalar_Of_Step (Units, Index)) = Octets_Of_Step (Units, Index);

   --  The number of scalars of the walk of Units (a pair counts once).
   function Scalar_Count (Units : Wide_String) return Natural
   with Global => null, Pre => Units'Length <= MAX_UNITS, Post => Scalar_Count'Result <= Units'Length;

   --  The number of raw WTF-8 octets of the whole walk of Units (at least one per code unit).
   function Raw_Length (Units : Wide_String) return Natural
   with
     Ghost,
     Global => null,
     Pre    => Units'Length <= MAX_UNITS,
     Post   => Raw_Length'Result <= 3 * Units'Length and then Raw_Length'Result >= Units'Length;

   --  The raw octets of the walk are the octets of the encoder of From_UTF_16: the two
   --  walks take the same steps (a pair, an unpaired surrogate, any other unit).
   procedure Lemma_Raw_Length_Is_Encoded (Units : Wide_String)
   with
     Ghost,
     Global => null,
     Pre    => Units'Length <= MAX_UNITS,
     Post   => Raw_Length (Units) = Aclida.UTF_8_WTF8_Encode.Octets_From (Units, 0);

   --  The number of raw WTF-8 octets consumed by the first Scalars scalars
   --  of Units. It is zero for no scalar, and the raw length of the units
   --  when Scalars is at least Scalar_Count (Units).
   function Octets_Before (Units : Wide_String; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => Units'Length <= MAX_UNITS,
     Post   =>
       Octets_Before'Result <= Raw_Length (Units)
       and then (if Scalars = 0 then Octets_Before'Result = 0);

   --  The UTF-8 text of Units: one scalar per walk step, an unpaired
   --  surrogate as U+FFFD. Its length is the raw length of Units.
   function Text (Units : Wide_String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Units'Length <= MAX_UNITS,
     Post   => Text'Result'First = 1 and then Text'Result'Length <= 3 * Units'Length;

end Aclida.UTF_16_Walk;
