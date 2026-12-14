-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_16_Walk.Model;
with Aclida.UTF_8_Prefix_Lemmas;

package body Aclida.UTF_16_Walk
  with SPARK_Mode
is
   --  The loops keep their invariants and the helper below its contract; all of
   --  it is proved and none of it is evaluated. The invariants call ghost
   --  functions (Raw_From, Is_Well_Formed_Prefix), which the Ghost policy
   --  removes from the program, so an enabled invariant would not compile; and
   --  an evaluated Is_Well_Formed_Prefix would walk the whole prefix at each
   --  step (a quadratic Text).
   pragma
     Assertion_Policy
       (Ghost => Ignore,
        Pre => Ignore,
        Post => Ignore,
        Assert => Ignore,
        Loop_Invariant => Ignore,
        Loop_Variant => Ignore);

   pragma Unevaluated_Use_Of_Old (Allow);

   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_16_Walk.Model;
   use Aclida.UTF_8_Prefix_Lemmas;

   function Units_Of_Step (Units : Wide_String; Index : Natural) return Positive is
   begin
      if Is_Pair (Units, Index) then
         return 2;
      else
         return 1;
      end if;
   end Units_Of_Step;

   -----------------------------
   -- Lemma_Scalar_Octets --
   -----------------------------

   procedure Lemma_Scalar_Octets (Units : Wide_String; Index : Natural) is null;

   ------------------
   -- Scalar_Count --
   ------------------

   function Scalar_Count (Units : Wide_String) return Natural is
      Index : Natural := 0;
      Count : Natural := 0;
   begin
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Count <= Index);
         pragma Loop_Variant (Increases => Index);
         declare
            Step : constant Positive := Units_Of_Step (Units, Index);
         begin
            Index := Index + Step;
            Count := Count + 1;
         end;
      end loop;
      return Count;
   end Scalar_Count;

   ----------------
   -- Raw_Length --
   ----------------

   function Raw_Length (Units : Wide_String) return Natural
   is (Raw_From (Units, 0));

   --  The walk of the model and the walk of the encoder agree from every step.
   procedure Lemma_Same_Octets (Units : Wide_String; Index : Natural)
   with
     Ghost,
     Global             => null,
     Pre                => Units'Length <= MAX_UNITS and then Index <= Units'Length,
     Post               => Raw_From (Units, Index) = Aclida.UTF_8_WTF8_Encode.Octets_From (Units, Index),
     Subprogram_Variant => (Decreases => Units'Length - Index);

   procedure Lemma_Same_Octets (Units : Wide_String; Index : Natural) is
   begin
      if Index < Units'Length then
         Lemma_Unfold (Units, Index);
         Aclida.UTF_8_WTF8_Encode.Lemma_Unfold (Units, Index);
         Lemma_Scalar_Octets (Units, Index);
         pragma Assert (Is_Pair (Units, Index) = Aclida.UTF_8_WTF8_Encode.Is_Pair (Units, Index));
         pragma Assert ((Units_Of_Step (Units, Index) = 2) = Is_Pair (Units, Index));
         pragma Assert (Units_Of_Step (Units, Index) = Aclida.UTF_8_WTF8_Encode.Units_Of (Units, Index));
         if Is_Pair (Units, Index) then
            pragma Assert (Octets_Of_Step (Units, Index) = 4);
            pragma Assert (Aclida.UTF_8_WTF8_Encode.Value_Of (Units, Index) = Scalar_Of_Step (Units, Index));
         elsif Unit_At (Units, Index) in 16#D800# .. 16#DFFF# then
            pragma Assert (Octets_Of_Step (Units, Index) = 3);
            pragma Assert (Aclida.UTF_8_WTF8_Encode.Value_Of (Units, Index) = Unit_At (Units, Index));
         else
            pragma Assert (Aclida.UTF_8_WTF8_Encode.Value_Of (Units, Index) = Unit_At (Units, Index));
         end if;
         pragma Assert (Octets_Of_Step (Units, Index) = Aclida.UTF_8_WTF8_Encode.Octets_Of (Units, Index));
         Lemma_Same_Octets (Units, Index + Units_Of_Step (Units, Index));
      end if;
   end Lemma_Same_Octets;

   procedure Lemma_Raw_Length_Is_Encoded (Units : Wide_String) is
   begin
      Lemma_Same_Octets (Units, 0);
   end Lemma_Raw_Length_Is_Encoded;

   --------------------
   -- Octets_Before --
   --------------------

   function Octets_Before (Units : Wide_String; Scalars : Natural) return Natural is
      Index  : Natural := 0;
      Octets : Natural := 0;
      Done   : Natural := 0;
   begin
      while Done < Scalars and then Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Octets + Raw_From (Units, Index) = Raw_From (Units, 0));
         pragma Loop_Variant (Increases => Index);
         Lemma_Unfold (Units, Index);
         Octets := Octets + Octets_Of_Step (Units, Index);
         Index := Index + Units_Of_Step (Units, Index);
         Done := Done + 1;
      end loop;
      return Octets;
   end Octets_Before;

   -------------------
   -- Append_Scalar --
   -------------------

   --  The step of Units at Index writes the octets of its scalar after the
   --  Written octets of Result, whose room is what the walk from Index measured,
   --  and Index moves to the next step. The loop of Text sees this contract only.
   procedure Append_Scalar
     (Units : Wide_String; Index : in out Natural; Result : in out String; Written : in out Natural)
   with
     Global => null,
     Pre    =>
       Units'Length <= MAX_UNITS
       and then Index < Units'Length
       and then Result'First = 1
       and then Written <= Result'Length
       and then Raw_From (Units, Index) = Result'Length - Written
       and then Is_Well_Formed_Prefix (Result, Written),
     Post   =>
       Result'First = 1
       and then Result'Last = Result'Last'Old
       and then Index > Index'Old
       and then Index <= Units'Length
       and then Written <= Result'Length
       and then Raw_From (Units, Index) = Result'Length - Written
       and then Is_Well_Formed_Prefix (Result, Written);

   procedure Append_Scalar
     (Units : Wide_String; Index : in out Natural; Result : in out String; Written : in out Natural)
   is
      Before : constant String := Result
      with Ghost;
      Kept   : constant Natural := Written
      with Ghost;
      Value  : constant Natural := Scalar_Of_Step (Units, Index);
   begin
      Lemma_Unfold (Units, Index);
      Lemma_Scalar_Octets (Units, Index);
      Put (Value, Result, Written);
      Lemma_Append (Before, Result, Kept, Written, Value);
      Index := Index + Units_Of_Step (Units, Index);
   end Append_Scalar;

   ----------
   -- Text --
   ----------

   function Text (Units : Wide_String) return Aclida.UTF_8.UTF_8_String is
      Total : Natural := 0;
      Index : Natural := 0;
   begin
      --  Measure: the raw octets of the whole walk.
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Total + Raw_From (Units, Index) = Raw_From (Units, 0));
         pragma Loop_Variant (Increases => Index);
         Lemma_Unfold (Units, Index);
         Total := Total + Octets_Of_Step (Units, Index);
         Index := Index + Units_Of_Step (Units, Index);
      end loop;

      declare
         Measured : constant Natural := Total;
         Result   : String (1 .. Measured) := [others => Character'First];
         Written  : Natural := 0;
      begin
         Lemma_Empty (Result);

         --  Fill: one scalar per step, each written in as many octets as it measured.
         Index := 0;
         while Index < Units'Length loop
            pragma Loop_Invariant (Index <= Units'Length);
            pragma Loop_Invariant (Written <= Measured);
            pragma Loop_Invariant (Raw_From (Units, Index) = Measured - Written);
            pragma Loop_Invariant (Is_Well_Formed_Prefix (Result, Written));
            pragma Loop_Variant (Increases => Index);
            Append_Scalar (Units, Index, Result, Written);
         end loop;
         Lemma_Full (Result);
         return Result;
      end;
   end Text;

end Aclida.UTF_16_Walk;
