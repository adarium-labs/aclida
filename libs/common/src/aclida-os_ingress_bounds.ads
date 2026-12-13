-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The tables of the arguments of the command-line splitter and the bounds of
--  their entries (private, SPARK, lot utf8-u3w W2).
--
--  @description
--  An argument is the slice of the units of the split that starts after
--  Starts (K) units and holds Lengths (K) units. Is_Bounded says that every
--  argument lies in the first Limit units; Within says it of the first Count
--  ones. Their definitions are in the body only: the loop of
--  Aclida.OS_Ingress_Splitting carries Within as one atom and reaches the
--  quantifier through the two writes and the lemmas below (the same structure
--  as Aclida.UTF_16_Walk.Model). The predicates are ordinary functions, the
--  lemmas are ghost and never compiled; the predicates run only when a
--  contract is enabled, and the tests call them on arrays that break each
--  clause.

private package Aclida.OS_Ingress_Bounds
  with SPARK_Mode, Always_Terminates
is
   type Natural_Array is array (Positive range <>) of Natural;

   --  Every argument of the tables lies in the first Limit units.
   function Is_Bounded (Starts, Lengths : Natural_Array; Limit : Natural) return Boolean
   with Global => null;

   --  The first Count entries of the two tables exist.
   function Fits (Starts, Lengths : Natural_Array; Count : Natural) return Boolean
   is (Starts'First = 1 and then Lengths'First = 1 and then Count <= Starts'Last and then Count <= Lengths'Last)
   with Global => null;

   --  Each of the first Count arguments lies in the first Limit units.
   function Within (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural) return Boolean
   with Global => null, Pre => Fits (Starts, Lengths, Count);

   --  Opens the argument after the first Count, at Start units, empty.
   procedure Open_Argument (Starts, Lengths : in out Natural_Array; Count : Natural; Start : Natural)
   with
     Global => null,
     Pre    =>
       Fits (Starts, Lengths, Count)
       and then Count < Starts'Last
       and then Count < Lengths'Last
       and then Within (Starts, Lengths, Count, Start),
     Post   => Fits (Starts, Lengths, Count + 1) and then Within (Starts, Lengths, Count + 1, Start);

   --  Closes the argument Count, which ends at Stop units.
   procedure Close_Argument (Starts : Natural_Array; Lengths : in out Natural_Array; Count : Natural; Stop : Natural)
   with
     Global => null,
     Pre    => Fits (Starts, Lengths, Count) and then Count >= 1 and then Within (Starts, Lengths, Count, Stop),
     Post   => Fits (Starts, Lengths, Count) and then Within (Starts, Lengths, Count, Stop);

   --  Drops the outer apostrophes of the argument Count, as GNAT 16 does
   --  (decision A-U3w-8): when the argument holds at least two units and its
   --  first and its last unit are apostrophes, its entry starts one unit later
   --  and is two units shorter; otherwise the tables are unchanged, and no
   --  other entry changes. The two units stay in Units, outside the argument
   --  Count. The postcondition states this exactly, on the values of the entry
   --  before the call. It does not say that the arguments do not overlap: Within
   --  bounds each entry by Limit, one at a time, and the order of the entries
   --  and the units between two of them are left to the tests of
   --  llr_8_parse.86 and llr_8_parse.87.
   procedure Trim_Argument
     (Units : Wide_String; Starts, Lengths : in out Natural_Array; Count : Natural; Limit : Natural)
   with
     Global => null,
     Pre    =>
       Units'First = 1
       and then Limit <= Units'Last
       and then Fits (Starts, Lengths, Count)
       and then Count >= 1
       and then Within (Starts, Lengths, Count, Limit),
     Post   =>
       Fits (Starts, Lengths, Count)
       and then Within (Starts, Lengths, Count, Limit)
       and then (if Lengths'Old (Count) >= 2
                   and then Units (Starts'Old (Count) + 1) = '''
                   and then Units (Starts'Old (Count) + Lengths'Old (Count)) = '''
                 then
                   Starts = (Starts'Old with delta Count => Starts'Old (Count) + 1)
                   and then Lengths = (Lengths'Old with delta Count => Lengths'Old (Count) - 2)
                 else Starts = Starts'Old and then Lengths = Lengths'Old);

   --  The lemmas are proved and never compiled.
   pragma Assertion_Policy (Ghost => Ignore);

   --  What Is_Bounded says of the argument K.
   procedure Lemma_Bounded_At (Starts, Lengths : Natural_Array; Limit : Natural; K : Positive)
   with
     Ghost,
     Global => null,
     Pre    => Is_Bounded (Starts, Lengths, Limit) and then K in Starts'Range,
     Post   => K in Lengths'Range and then Lengths (K) <= Limit and then Starts (K) <= Limit - Lengths (K);

   --  No argument lies in the first units of nothing.
   procedure Lemma_Empty (Starts, Lengths : Natural_Array; Limit : Natural)
   with Ghost, Global => null, Pre => Fits (Starts, Lengths, 0), Post => Within (Starts, Lengths, 0, Limit);

   --  A larger limit keeps the arguments within.
   procedure Lemma_Grow (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural; Larger : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Fits (Starts, Lengths, Count) and then Within (Starts, Lengths, Count, Limit) and then Limit <= Larger,
     Post   => Within (Starts, Lengths, Count, Larger);

   --  Every argument of the tables is within when the count reaches the last.
   procedure Lemma_All (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Fits (Starts, Lengths, Count)
       and then Starts'Last = Count
       and then Lengths'Last = Count
       and then Within (Starts, Lengths, Count, Limit),
     Post   => Is_Bounded (Starts, Lengths, Limit);

end Aclida.OS_Ingress_Bounds;
