-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The steps of the walk of UTF-16 code units that From_UTF_16 turns into
--  WTF-8 octets, and the octets of the walk from a step to the end (private,
--  SPARK, lot utf8-u3w W1).
--
--  @description
--  A step of the walk takes a valid surrogate pair (a high surrogate followed
--  by a low one: two code units, the scalar they stand for, four octets) or
--  one code unit (itself, one to three octets: an unpaired surrogate keeps
--  its value and takes its three-octet surrogate triplet). Octets_From is the
--  number of octets of the whole walk from a step to the end; its definition
--  is in the body only, and a client reaches one step of it through
--  Lemma_Unfold. The room that the loop of From_UTF_16 needs for each step is
--  then what is left of the measure of the whole walk.

with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_WTF8_Encode
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The longest run of code units: three times it is a Natural.
   MAX_UNITS : constant Natural := Natural'Last / 3;

   --  The code unit at zero-based Index.
   function Unit_At (Units : Wide_String; Index : Natural) return Natural
   is (Wide_Character'Pos (Units (Units'First + Index)))
   with Global => null, Pre => Index < Units'Length;

   --  A valid surrogate pair starts at Index.
   function Is_Pair (Units : Wide_String; Index : Natural) return Boolean
   is (Index < Units'Length - 1
       and then Unit_At (Units, Index) in 16#D800# .. 16#DBFF#
       and then Unit_At (Units, Index + 1) in 16#DC00# .. 16#DFFF#)
   with Global => null, Pre => Index < Units'Length;

   --  The number of code units of the step at Index (one or two).
   function Units_Of (Units : Wide_String; Index : Natural) return Positive
   is (if Is_Pair (Units, Index) then 2 else 1)
   with
     Global => null,
     Pre    => Index < Units'Length,
     Post   => Index + Units_Of'Result <= Units'Length;

   --  The scalar value of the step at Index: a pair's code point, else the code
   --  unit itself (a surrogate stays a surrogate).
   function Value_Of (Units : Wide_String; Index : Natural) return Natural
   is (if Is_Pair (Units, Index)
       then 16#1_0000# + (Unit_At (Units, Index) - 16#D800#) * 1024 + (Unit_At (Units, Index + 1) - 16#DC00#)
       else Unit_At (Units, Index))
   with Global => null, Pre => Index < Units'Length, Post => Value_Of'Result <= 16#10_FFFF#;

   --  The number of octets of the step at Index.
   function Octets_Of (Units : Wide_String; Index : Natural) return Positive
   is (Aclida.UTF_8_WTF8_Steps.Encoded_Length (Value_Of (Units, Index)))
   with Global => null, Pre => Index < Units'Length, Post => Octets_Of'Result <= 3 * Units_Of (Units, Index);

   --  The number of octets of the walk of Units from the step at Index.
   function Octets_From (Units : Wide_String; Index : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Units'Length <= MAX_UNITS and then Index <= Units'Length,
     Post               => Octets_From'Result <= 3 * (Units'Length - Index),
     Subprogram_Variant => (Decreases => Units'Length - Index);

   --  One step of Octets_From.
   procedure Lemma_Unfold (Units : Wide_String; Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Units'Length <= MAX_UNITS and then Index < Units'Length,
     Post   =>
       Octets_From (Units, Index)
       = Octets_Of (Units, Index) + Octets_From (Units, Index + Units_Of (Units, Index));

end Aclida.UTF_8_WTF8_Encode;
