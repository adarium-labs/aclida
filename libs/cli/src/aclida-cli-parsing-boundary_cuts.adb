-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;
with Aclida.UTF_8_Steps;

package body Aclida.CLI.Parsing.Boundary_Cuts
  with SPARK_Mode => On
is
   use Aclida.UTF_8;

   --  The step of S at Start does not run past the boundary Bound: the octet
   --  at Bound would be a continuation octet, and a boundary starts a
   --  sequence.
   procedure Lemma_Width_Stops (S : UTF_8_String; Start, Bound : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Start < Bound
       and then Bound <= S'Length
       and then Sequence_Width_At (S, Start) > 0
       and then Is_Boundary (S, Bound),
     Post   => Sequence_Width_At (S, Start) <= Bound - Start;

   procedure Lemma_Width_Stops (S : UTF_8_String; Start, Bound : Natural) is
   begin
      if Sequence_Width_At (S, Start) > Bound - Start then
         Aclida.UTF_8_Steps.Lemma_Step_Definition (S, Start);
         Aclida.UTF_8_Steps.Lemma_Interior (S, Start, Bound - Start);
         pragma Assert (Octet_At (S, Bound) in 16#80# .. 16#BF#);
         pragma Assert (Sequence_Width_At (S, Bound) = 0);
      end if;
   end Lemma_Width_Stops;

   --  The sequence that starts at Start, inside the cut Low + 1 .. High,
   --  keeps its width in the cut.
   procedure Lemma_Width_In_Cut (S : UTF_8_String; Low, High, Start : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Low <= Start
       and then Start < High
       and then High <= S'Length
       and then Is_Boundary (S, High)
       and then Sequence_Width_At (S, Start) > 0,
     Post   =>
       Sequence_Width_At (S (S'First + Low .. S'First + (High - 1)), Start - Low) = Sequence_Width_At (S, Start);

   procedure Lemma_Width_In_Cut (S : UTF_8_String; Low, High, Start : Natural) is
   begin
      Lemma_Width_Stops (S, Start, High);
      Aclida.UTF_8_Lemmas.Lemma_Same_Width (S, Start, S (S'First + Low .. S'First + (High - 1)), Start - Low);
   end Lemma_Width_In_Cut;

   --  A sequence that starts Back octets before Offset, of width above Back,
   --  covers Offset. T is a String: the lemma reads octets only.
   procedure Lemma_Covered_By (T : String; Offset, Back : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Offset < T'Length
       and then Back >= 1
       and then Back <= Natural'Min (3, Offset)
       and then Sequence_Width_At (T, Offset - Back) > Back,
     Post   => Is_Covered (T, Offset);

   procedure Lemma_Covered_By (T : String; Offset, Back : Natural) is
   begin
      null;
   end Lemma_Covered_By;

   --  An offset of the cut that a sequence starting Back octets before it
   --  covers is covered in the cut.
   procedure Lemma_Back_Covered (S : UTF_8_String; Low, High, Position, Back : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Low < High
       and then High <= S'Length
       and then Is_Boundary (S, Low)
       and then Is_Boundary (S, High)
       and then Position < High - Low
       and then Back in 1 .. 3
       and then Back <= Low + Position
       and then Sequence_Width_At (S, Low + Position - Back) > Back,
     Post   => Is_Covered (S (S'First + Low .. S'First + (High - 1)), Position);

   procedure Lemma_Back_Covered (S : UTF_8_String; Low, High, Position, Back : Natural) is
      Start : constant Natural := Low + Position - Back;
   begin
      if Position < Back then
         --  The sequence starts before the cut and runs past its lower
         --  boundary: impossible.
         Lemma_Width_Stops (S, Start, Low);
         pragma Assert (False);
      else
         Lemma_Width_In_Cut (S, Low, High, Start);
         pragma Assert (Sequence_Width_At (S (S'First + Low .. S'First + (High - 1)), Position - Back) > Back);
         Lemma_Covered_By (S (S'First + Low .. S'First + (High - 1)), Position, Back);
      end if;
   end Lemma_Back_Covered;

   --  Every offset of the cut is covered.
   procedure Lemma_Covered (S : UTF_8_String; Low, High, Position : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Low < High
       and then High <= S'Length
       and then Is_Boundary (S, Low)
       and then Is_Boundary (S, High)
       and then Position < High - Low,
     Post   => Is_Covered (S (S'First + Low .. S'First + (High - 1)), Position);

   procedure Lemma_Covered (S : UTF_8_String; Low, High, Position : Natural) is
      Offset : constant Natural := Low + Position;
   begin
      if Sequence_Width_At (S, Offset) > 0 then
         Lemma_Width_In_Cut (S, Low, High, Offset);
      else
         pragma Assert (Is_Covered (S, Offset));
         if Offset >= 1 and then Sequence_Width_At (S, Offset - 1) > 1 then
            Lemma_Back_Covered (S, Low, High, Position, 1);
         elsif Offset >= 2 and then Sequence_Width_At (S, Offset - 2) > 2 then
            Lemma_Back_Covered (S, Low, High, Position, 2);
         elsif Offset >= 3 and then Sequence_Width_At (S, Offset - 3) > 3 then
            Lemma_Back_Covered (S, Low, High, Position, 3);
         end if;
      end if;
   end Lemma_Covered;

   --  The cut of a well-formed text at two boundaries is well formed.
   procedure Lemma_Cut_Well_Formed (S : UTF_8_String; Low, High : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Low < High and then High <= S'Length and then Is_Boundary (S, Low) and then Is_Boundary (S, High),
     Post   => Is_Well_Formed (S (S'First + Low .. S'First + (High - 1)));

   procedure Lemma_Cut_Well_Formed (S : UTF_8_String; Low, High : Natural) is
   begin
      for Position in 0 .. High - Low - 1 loop
         pragma
           Loop_Invariant (for all K in 0 .. Position - 1 => Is_Covered (S (S'First + Low .. S'First + (High - 1)), K));
         Lemma_Covered (S, Low, High, Position);
      end loop;
   end Lemma_Cut_Well_Formed;

   ----------------------------------
   -- Lemma_Boundary_After_ASCII --
   ----------------------------------

   procedure Lemma_Boundary_After_ASCII (S : UTF_8_String; Offset : Natural) is
   begin
      if Offset + 1 < S'Length then
         Aclida.UTF_8_Lemmas.Lemma_Next_Sequence (S, Offset);
      end if;
   end Lemma_Boundary_After_ASCII;

   ------------------
   -- Lemma_Append --
   ------------------

   procedure Lemma_Append (Left, Right : UTF_8_String; Joined : String) is
   begin
      for K in 0 .. Joined'Length - 1 loop
         pragma Loop_Invariant (for all J in 0 .. K - 1 => Is_Covered (Joined, J));
         if K < Left'Length then
            pragma Assert (Is_Covered (Left, K));
            Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Left, Joined, 0, K);
         else
            pragma Assert (Is_Covered (Right, K - Left'Length));
            Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Right, Joined, Left'Length, K - Left'Length);
         end if;
      end loop;
   end Lemma_Append;

   ---------------------------
   -- Lemma_Boundary_At_Start --
   ---------------------------

   procedure Lemma_Boundary_At_Start (S : UTF_8_String) is
   begin
      if S'Length > 0 then
         pragma Assert (Is_Covered (S, 0));
      end if;
   end Lemma_Boundary_At_Start;

   ----------------------
   -- Lemma_Same_Content --
   ----------------------

   procedure Lemma_Same_Content (Left, Right : String) is
   begin
      Aclida.UTF_8.Lemma_Equal_Content (Left, Right);
   end Lemma_Same_Content;

   --------------------------
   -- Lemma_ASCII_Octet --
   --------------------------

   procedure Lemma_ASCII_Octet (Text : String) is
   begin
      Aclida.UTF_8_Lemmas.Lemma_Single_Sequence (Text);
   end Lemma_ASCII_Octet;

   ---------
   -- Cut --
   ---------

   function Cut (S : UTF_8_String; Low, High : Natural) return UTF_8_String is
   begin
      Lemma_Cut_Well_Formed (S, Low, High);
      return S (S'First + Low .. S'First + (High - 1));
   end Cut;

end Aclida.CLI.Parsing.Boundary_Cuts;
