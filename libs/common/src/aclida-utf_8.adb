-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8
  with SPARK_Mode
is

   --  The octet at Offset + D, with 1 <= D < Sequence_Width_At (S, Offset),
   --  is a continuation octet.
   procedure Lemma_Inside_Is_Continuation (S : String; Start : Natural; D : Positive)
   with
     Ghost,
     Global => null,
     Pre    => Start < S'Length and then D < Sequence_Width_At (S, Start),
     Post   => Octet_At (S, Start + D) in 16#80# .. 16#BF#;

   --  No well-formed sequence starts at a continuation octet.
   procedure Lemma_Continuation_Starts_Nothing (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Octet_At (S, Offset) in 16#80# .. 16#BF#,
     Post   => Sequence_Width_At (S, Offset) = 0;

   ----------------------------------
   -- Lemma_Inside_Is_Continuation --
   ----------------------------------

   procedure Lemma_Inside_Is_Continuation (S : String; Start : Natural; D : Positive) is null;

   ---------------------------------------
   -- Lemma_Continuation_Starts_Nothing --
   ---------------------------------------

   procedure Lemma_Continuation_Starts_Nothing (S : String; Offset : Natural) is null;

   ----------------------
   -- Lemma_Same_Width --
   ----------------------

   procedure Lemma_Same_Width (A : String; A_Offset : Natural; B : String; B_Offset : Natural) is null;

   --------------------------
   -- Lemma_Covered_Inside --
   --------------------------

   procedure Lemma_Covered_Inside (S : String; Start, Offset : Natural) is
   begin
      --  The witness Back of Is_Covered is Offset - Start, one of 0 .. 3.
      if Offset - Start = 1 then
         pragma Assert (Sequence_Width_At (S, Offset - 1) > 1);
      elsif Offset - Start = 2 then
         pragma Assert (Sequence_Width_At (S, Offset - 2) > 2);
      elsif Offset - Start = 3 then
         pragma Assert (Sequence_Width_At (S, Offset - 3) > 3);
      end if;
   end Lemma_Covered_Inside;

   ---------------------------
   -- Lemma_Single_Sequence --
   ---------------------------

   procedure Lemma_Single_Sequence (T : String) is
   begin
      for Inside in 0 .. T'Length - 1 loop
         Lemma_Covered_Inside (T, 0, Inside);
         pragma Loop_Invariant (for all O in 0 .. Inside => Is_Covered (T, O));
      end loop;
   end Lemma_Single_Sequence;

   ----------------------------
   -- Lemma_Covered_Transfer --
   ----------------------------

   procedure Lemma_Covered_Transfer (A : String; B : String; Shift : Natural; Offset : Natural) is
   begin
      if Sequence_Width_At (A, Offset) > 0 then
         Lemma_Same_Width (A, Offset, B, Shift + Offset);
      elsif Offset >= 1 and then Sequence_Width_At (A, Offset - 1) > 1 then
         Lemma_Same_Width (A, Offset - 1, B, Shift + Offset - 1);
         pragma Assert (Sequence_Width_At (B, (Shift + Offset) - 1) > 1);
      elsif Offset >= 2 and then Sequence_Width_At (A, Offset - 2) > 2 then
         Lemma_Same_Width (A, Offset - 2, B, Shift + Offset - 2);
         pragma Assert (Sequence_Width_At (B, (Shift + Offset) - 2) > 2);
      else
         pragma Assert (Offset >= 3 and then Sequence_Width_At (A, Offset - 3) > 3);
         Lemma_Same_Width (A, Offset - 3, B, Shift + Offset - 3);
         pragma Assert (Sequence_Width_At (B, (Shift + Offset) - 3) > 3);
      end if;
   end Lemma_Covered_Transfer;

   -------------------------
   -- Lemma_Next_Sequence --
   -------------------------

   procedure Lemma_Next_Sequence (S : String; Start : Natural) is
      Width : constant Positive := Sequence_Width_At (S, Start);
      Next  : constant Natural := Start + Width;
   begin
      if Sequence_Width_At (S, Next) = 0 then
         --  Next is covered from behind: by a sequence that starts at
         --  Next - Back, with Back in 1 .. 3. Each case contradicts the
         --  sequence that starts at Start and ends just before Next.
         for Back in 1 .. Natural'Min (3, Next) loop
            if Next - Back > Start then
               --  Next - Back lies inside the sequence at Start.
               Lemma_Inside_Is_Continuation (S, Start, Next - Back - Start);
               Lemma_Continuation_Starts_Nothing (S, Next - Back);
            elsif Next - Back < Start and then Sequence_Width_At (S, Next - Back) > Back then
               --  Start lies inside the sequence at Next - Back.
               Lemma_Inside_Is_Continuation (S, Next - Back, Start - (Next - Back));
               Lemma_Continuation_Starts_Nothing (S, Start);
            end if;
            pragma Loop_Invariant (for all B in 1 .. Back => not (Sequence_Width_At (S, Next - B) > B));
         end loop;
      end if;
   end Lemma_Next_Sequence;

   -------------------------
   -- Lemma_Concatenation --
   -------------------------

   procedure Lemma_Concatenation (Left, Right : UTF_8_String) is
      Result : constant String := Left & Right;
   begin
      pragma Assert (for all D in 0 .. Left'Length - 1 => Octet_At (Left, D) = Octet_At (Result, D));
      pragma Assert (for all D in 0 .. Right'Length - 1 => Octet_At (Right, D) = Octet_At (Result, Left'Length + D));

      for Offset in 0 .. Left'Length - 1 loop
         Lemma_Covered_Transfer (Left, Result, 0, Offset);
         pragma Loop_Invariant (for all O in 0 .. Offset => Is_Covered (Result, O));
      end loop;

      for Offset in 0 .. Right'Length - 1 loop
         Lemma_Covered_Transfer (Right, Result, Left'Length, Offset);
         pragma Loop_Invariant (for all O in 0 .. Left'Length + Offset => Is_Covered (Result, O));
      end loop;

      pragma Assert (Is_Well_Formed (Result));
   end Lemma_Concatenation;

   -------------------------
   -- Lemma_Equal_Content --
   -------------------------

   procedure Lemma_Equal_Content (Left, Right : String) is
   begin
      pragma Assert (for all D in 0 .. Left'Length - 1 => Octet_At (Left, D) = Octet_At (Right, D));
      pragma Assert (for all D in 0 .. Right'Length - 1 => Octet_At (Right, D) = Octet_At (Left, D));

      for Offset in 0 .. Left'Length - 1 loop
         if Is_Covered (Left, Offset) then
            Lemma_Covered_Transfer (Left, Right, 0, Offset);
         end if;
         if Is_Covered (Right, Offset) then
            Lemma_Covered_Transfer (Right, Left, 0, Offset);
         end if;
         pragma Loop_Invariant (for all O in 0 .. Offset => Is_Covered (Left, O) = Is_Covered (Right, O));
      end loop;
   end Lemma_Equal_Content;

end Aclida.UTF_8;
