-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Bounds
  with SPARK_Mode
is
   ----------------
   -- Is_Bounded --
   ----------------

   function Is_Bounded (Starts, Lengths : Natural_Array; Limit : Natural) return Boolean
   is (for all K in Starts'Range =>
         K in Lengths'Range and then Lengths (K) <= Limit and then Starts (K) <= Limit - Lengths (K));

   ------------
   -- Within --
   ------------

   function Within (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural) return Boolean
   is (for all K in 1 .. Count => Lengths (K) <= Limit and then Starts (K) <= Limit - Lengths (K));

   -------------------
   -- Open_Argument --
   -------------------

   procedure Open_Argument (Starts, Lengths : in out Natural_Array; Count : Natural; Start : Natural) is
   begin
      Starts (Count + 1) := Start;
      Lengths (Count + 1) := 0;
   end Open_Argument;

   --------------------
   -- Close_Argument --
   --------------------

   procedure Close_Argument (Starts : Natural_Array; Lengths : in out Natural_Array; Count : Natural; Stop : Natural) is
   begin
      Lengths (Count) := Stop - Starts (Count);
   end Close_Argument;

   -------------------
   -- Trim_Argument --
   -------------------

   procedure Trim_Argument
     (Units : Wide_String; Starts, Lengths : in out Natural_Array; Count : Natural; Limit : Natural) is
   begin
      if Lengths (Count) >= 2
        and then Units (Starts (Count) + 1) = '''
        and then Units (Starts (Count) + Lengths (Count)) = '''
      then
         Starts (Count) := Starts (Count) + 1;
         Lengths (Count) := Lengths (Count) - 2;
      end if;
      pragma Assert (Within (Starts, Lengths, Count, Limit));
   end Trim_Argument;

   --  The lemmas are proved and never compiled.
   pragma Assertion_Policy (Ghost => Ignore);

   ----------------------
   -- Lemma_Bounded_At --
   ----------------------

   procedure Lemma_Bounded_At (Starts, Lengths : Natural_Array; Limit : Natural; K : Positive) is null;

   -----------------
   -- Lemma_Empty --
   -----------------

   procedure Lemma_Empty (Starts, Lengths : Natural_Array; Limit : Natural) is null;

   ----------------
   -- Lemma_Grow --
   ----------------

   procedure Lemma_Grow (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural; Larger : Natural) is null;

   ---------------
   -- Lemma_All --
   ---------------

   procedure Lemma_All (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural) is null;

end Aclida.OS_Ingress_Bounds;
