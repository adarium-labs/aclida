-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_WTF8_Encode;
with Aclida.UTF_8_WTF8_Model;
with Aclida.UTF_8_WTF8_Steps;
with Aclida.UTF_8_WTF8_Unique;
with Aclida.UTF_8_WTF8_Validity;

package body Aclida.UTF_8.WTF_8
  with SPARK_Mode
is
   --  The loops keep their invariants and the lemmas state facts about ghost
   --  models: all of it is proved, none of it is evaluated, which keeps the
   --  models out of the execution cost (a loop invariant over the octets written
   --  so far would make each conversion quadratic).
   pragma
     Assertion_Policy
       (Ghost => Ignore,
        Pre => Ignore,
        Post => Ignore,
        Refined_Post => Ignore,
        Assert => Ignore,
        Loop_Invariant => Ignore,
        Loop_Variant => Ignore);
   pragma Unevaluated_Use_Of_Old (Allow);

   use Aclida.UTF_8_WTF8_Encode;
   use Aclida.UTF_8_WTF8_Model;
   use Aclida.UTF_8_WTF8_Steps;
   use Aclida.UTF_8_WTF8_Validity;

   ------------------------------------------------------------------------
   --  To_UTF_16
   ------------------------------------------------------------------------

   --  The step of Raw at Offset writes its code units after the Done first
   --  ones of Result, and Offset moves to the next step. The loop of To_UTF_16
   --  sees this contract only.
   procedure Append_Step (Raw : String; Offset : in out Natural; Result : in out Wide_String; Done : in out Natural)
   with
     Global => null,
     Pre    =>
       Offset < Raw'Length
       and then Result'First = 1
       and then Result'Length = Count_From (Raw, 0)
       and then Is_Aligned (Raw, Offset, Done)
       and then Written_Match (Raw, Result, Done),
     Post   =>
       Result'First = 1
       and then Result'Last = Result'Last'Old
       and then Offset = Offset'Old + Step_Width (Raw, Offset'Old)
       and then Is_Aligned (Raw, Offset, Done)
       and then Written_Match (Raw, Result, Done);

   procedure Append_Step (Raw : String; Offset : in out Natural; Result : in out Wide_String; Done : in out Natural) is
      Before : constant Wide_String := Result
      with Ghost;
      Kept   : constant Natural := Done
      with Ghost;
      Width  : constant Positive := Step_Width (Raw, Offset);
      Value  : constant Natural := Code_Point (Raw, Offset);
   begin
      Lemma_Aligned_Step (Raw, Offset, Done);
      if Width = 4 then
         Result (Done + 1) := Wide_Character'Val (16#D800# + (Value - 16#1_0000#) / 1024);
         Result (Done + 2) := Wide_Character'Val (16#DC00# + (Value - 16#1_0000#) mod 1024);
         Done := Done + 2;
      else
         Result (Done + 1) := Wide_Character'Val (Value);
         Done := Done + 1;
      end if;
      Lemma_Written_Extend (Raw, Before, Result, Offset, Kept);
      Offset := Offset + Width;
   end Append_Step;

   function To_UTF_16 (Raw : String) return Wide_String
   with
     Refined_Post =>
       To_UTF_16'Result'First = 1
       and then To_UTF_16'Result'Length <= Raw'Length
       and then Decodes (Raw, To_UTF_16'Result)
   is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      --  Count the code units: a four-octet step gives two, the others one.
      while Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Count <= Count_From (Raw, 0));
         pragma Loop_Invariant (Count_From (Raw, Offset) = Count_From (Raw, 0) - Count);
         pragma Loop_Variant (Increases => Offset);
         Lemma_Unfold (Raw, Offset);
         declare
            Width : constant Positive := Step_Width (Raw, Offset);
         begin
            Count := Count + (if Width = 4 then 2 else 1);
            Offset := Offset + Width;
         end;
      end loop;

      declare
         Measured : constant Natural := Count;
         Result   : Wide_String (1 .. Measured) := [others => Wide_Character'First];
         Done     : Natural := 0;
      begin
         Offset := 0;
         Lemma_Aligned_Start (Raw);
         Lemma_Written_Empty (Raw, Result);
         while Offset < Raw'Length loop
            pragma Loop_Invariant (Offset <= Raw'Length);
            pragma Loop_Invariant (Result'Length = Count_From (Raw, 0));
            pragma Loop_Invariant (Is_Aligned (Raw, Offset, Done));
            pragma Loop_Invariant (Written_Match (Raw, Result, Done));
            pragma Loop_Variant (Increases => Offset);
            Append_Step (Raw, Offset, Result, Done);
         end loop;
         Lemma_Aligned_End (Raw, Done);
         Lemma_Written_Full (Raw, Result);
         return Result;
      end;
   end To_UTF_16;

   ------------------------------------------------------------------------
   --  From_UTF_16
   ------------------------------------------------------------------------

   --  The step of Units at Index writes the octets of its scalar after the
   --  Written first octets of Result, whose room is what the walk from Index
   --  measured, and Index moves to the next step. What the octets written so far
   --  are is kept in three facts: the walk of the octets decodes into the code
   --  units consumed, the octets satisfy Is_WTF_8, and when they end with a
   --  high-surrogate triplet the next code unit is not a low surrogate (it would
   --  have been paired). The loop of From_UTF_16 sees this contract only.
   procedure Append_Unit (Units : Wide_String; Index : in out Natural; Result : in out String; Written : in out Natural)
   with
     Global => null,
     Pre    =>
       Units'Length <= MAX_UNITS
       and then Index < Units'Length
       and then Result'First = 1
       and then Written <= Result'Length
       and then Octets_From (Units, Index) = Result'Length - Written
       and then Prefix_Valid (Result, Written)
       and then Prefix_Decodes (Result, Written, Units, Index)
       and then Is_WTF_8_Prefix (Result, Written)
       and then (if Ends_With_High (Result, Written) then Unit_At (Units, Index) not in 16#DC00# .. 16#DFFF#),
     Post   =>
       Result'First = 1
       and then Result'Last = Result'Last'Old
       and then Index > Index'Old
       and then Index <= Units'Length
       and then Written <= Result'Length
       and then Octets_From (Units, Index) = Result'Length - Written
       and then Prefix_Valid (Result, Written)
       and then Prefix_Decodes (Result, Written, Units, Index)
       and then Is_WTF_8_Prefix (Result, Written)
       and then (if Ends_With_High (Result, Written) and then Index < Units'Length
                 then Unit_At (Units, Index) not in 16#DC00# .. 16#DFFF#);

   procedure Append_Unit (Units : Wide_String; Index : in out Natural; Result : in out String; Written : in out Natural)
   is
      Before : constant String := Result
      with Ghost;
      Kept   : constant Natural := Written
      with Ghost;
      Start  : constant Natural := Index
      with Ghost;
      Value  : constant Natural := Value_Of (Units, Index);
   begin
      Aclida.UTF_8_WTF8_Encode.Lemma_Unfold (Units, Index);
      pragma Assert (Scalar_Units (Value) = Units_Of (Units, Start));
      pragma
        Assert
          (for all Rank in 0 .. Scalar_Units (Value) - 1 =>
             Wide_Character'Pos (Units (Units'First + Start + Rank)) = Scalar_Unit (Value, Rank));
      Put (Value, Result, Written);
      Lemma_Prefix_Extend (Before, Result, Kept, Written, Value, Units, Start);
      Lemma_Append (Before, Result, Kept, Written, Value);
      Index := Index + Units_Of (Units, Index);
   end Append_Unit;

   function From_UTF_16 (Units : Wide_String) return String is
      Index : Natural := 0;
      Total : Natural := 0;
   begin
      --  Measure the octets: a valid pair is four, any other unit at most three.
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Total <= Octets_From (Units, 0));
         pragma Loop_Invariant (Octets_From (Units, Index) = Octets_From (Units, 0) - Total);
         pragma Loop_Variant (Increases => Index);
         Aclida.UTF_8_WTF8_Encode.Lemma_Unfold (Units, Index);
         Total := Total + Octets_Of (Units, Index);
         Index := Index + Units_Of (Units, Index);
      end loop;

      declare
         Measured : constant Natural := Total;
         Result   : String (1 .. Measured) := [others => Character'First];
         Written  : Natural := 0;
      begin
         Lemma_Prefix_Empty (Result, Units);
         Lemma_Empty (Result);
         Index := 0;
         while Index < Units'Length loop
            pragma Loop_Invariant (Index <= Units'Length);
            pragma Loop_Invariant (Written <= Measured);
            pragma Loop_Invariant (Octets_From (Units, Index) = Measured - Written);
            pragma Loop_Invariant (Prefix_Valid (Result, Written));
            pragma Loop_Invariant (Prefix_Decodes (Result, Written, Units, Index));
            pragma Loop_Invariant (Is_WTF_8_Prefix (Result, Written));
            pragma
              Loop_Invariant
                (if Ends_With_High (Result, Written) and then Index < Units'Length
                   then Unit_At (Units, Index) not in 16#DC00# .. 16#DFFF#);
            pragma Loop_Variant (Increases => Index);
            Append_Unit (Units, Index, Result, Written);
         end loop;
         Lemma_Prefix_Full (Result, Units);
         Lemma_Full (Result);
         declare
            Back : constant Wide_String := To_UTF_16 (Result)
            with Ghost;
         begin
            Lemma_Decodes_Equal (Result, Back, Units);
         end;
         return Result;
      end;
   end From_UTF_16;

   ------------------------------------------------------------------------
   --  The round trip from the octets
   ------------------------------------------------------------------------

   --  The WTF-8 form of the code units of Raw is Raw (llr_8_parse.75): the code
   --  units of Raw decode the walk of Raw and of From_UTF_16's result, and two
   --  WTF-8 strings that decode the same code units are the same string. The
   --  bound is the precondition of From_UTF_16, which To_UTF_16 meets since it
   --  gives at most one code unit per octet. Private: not a public postcondition
   --  (it would make the contracts of the two functions depend on each other).
   procedure Lemma_Round_Trip (Raw : String)
   with
     Ghost,
     Global => null,
     Pre    => Is_WTF_8 (Raw) and then Raw'Length <= Natural'Last / 3,
     Post   => From_UTF_16 (To_UTF_16 (Raw)) = Raw;

   pragma Unreferenced (Lemma_Round_Trip);

   procedure Lemma_Round_Trip (Raw : String) is
      Units : constant Wide_String := To_UTF_16 (Raw);
      Back  : constant String := From_UTF_16 (Units);
      Again : constant Wide_String := To_UTF_16 (Back);
   begin
      Lemma_Decodes_Of_Equal (Back, Again, Units);
      Aclida.UTF_8_WTF8_Unique.Lemma_Unique (Raw, Back, Units);
   end Lemma_Round_Trip;

end Aclida.UTF_8.WTF_8;
