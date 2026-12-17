-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Value_Slices.Lemmas
  with SPARK_Mode => On
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   ----------------------
   -- Lemma_Back_Bound --
   ----------------------

   procedure Lemma_Back_Bound (S : UTF_8_String; Position, Back : Natural) is
   begin
      Lemma_Boundary_Back (S, Position, Back);
      Lemma_Step_Definition (S, Position - Back);
   end Lemma_Back_Bound;

   ----------------------------
   -- Lemma_Boundary_Start --
   ----------------------------

   procedure Lemma_Boundary_Start (S : UTF_8_String; Position : Natural) is
   begin
      if Position < S'Length then
         if Position >= 1 then
            Lemma_Back_Bound (S, Position, 1);
         end if;
         if Position >= 2 then
            Lemma_Back_Bound (S, Position, 2);
         end if;
         if Position >= 3 then
            Lemma_Back_Bound (S, Position, 3);
         end if;
         pragma Assert (Is_Covered (S, Position));
      end if;
   end Lemma_Boundary_Start;

   --------------------
   -- Lemma_Straddle --
   --------------------

   procedure Lemma_Straddle (S : UTF_8_String; Start, Bound : Natural) is
   begin
      if Bound < S'Length and then Step_Width (S, Start) > Bound - Start then
         --  The octet at Bound is interior to the step at Start: it is a
         --  continuation octet, but a boundary starts with a lead octet.
         Lemma_Interior (S, Start, Bound - Start);
      end if;
   end Lemma_Straddle;

   ----------------------------
   -- Lemma_Model_Boundary --
   ----------------------------

   procedure Lemma_Model_Boundary (S : UTF_8_String; Scalars : Natural) is
   begin
      if Scalars = 0 then
         Lemma_Ends (S);
      else
         Lemma_Model_Boundary (S, Scalars - 1);
         if Boundary_After (S, Scalars - 1) < S'Length then
            Lemma_Next_Boundary (S, Boundary_After (S, Scalars - 1));
         else
            Lemma_Ends (S);
         end if;
      end if;
   end Lemma_Model_Boundary;

   ------------------------
   -- Lemma_Model_Bound --
   ------------------------

   procedure Lemma_Model_Bound (S : UTF_8_String; Scalars : Natural) is
   begin
      if Scalars > 0 then
         Lemma_Model_Bound (S, Scalars - 1);
      end if;
   end Lemma_Model_Bound;

   -----------------
   -- Lemma_Stall --
   -----------------

   procedure Lemma_Stall (S : UTF_8_String; Count, Scalars : Natural) is
   begin
      if Count < Scalars then
         Lemma_Stall (S, Count, Scalars - 1);
      end if;
   end Lemma_Stall;

   ---------------------
   -- Lemma_Monotone --
   ---------------------

   procedure Lemma_Monotone (S : UTF_8_String; Before, Through : Natural) is
   begin
      if Before < Through then
         Lemma_Monotone (S, Before, Through - 1);
         pragma Assert (Boundary_After (S, Through) >= Boundary_After (S, Through - 1));
      end if;
   end Lemma_Monotone;

   -------------------
   -- Lemma_Covered --
   -------------------

   procedure Lemma_Covered (S : UTF_8_String; Low, High, Position : Natural) is
      Offset : constant Natural := Low + Position;
   begin
      if Sequence_Width_At (S, Offset) > 0 then
         Lemma_Straddle (S, Offset, High);
         Lemma_Step_Definition (S, Offset);
         Lemma_Step_Local (S, Offset, S (Low + 1 .. High), Position);
         Lemma_Step_Definition (S (Low + 1 .. High), Position);
      else
         pragma Assert (Is_Covered (S, Offset));
         if Low + Position >= 1 and then Sequence_Width_At (S, Offset - 1) > 1 then
            Lemma_Back_Covered (S, Low, High, Position, 1);
         elsif Low + Position >= 2 and then Sequence_Width_At (S, Offset - 2) > 2 then
            Lemma_Back_Covered (S, Low, High, Position, 2);
         elsif Low + Position >= 3 and then Sequence_Width_At (S, Offset - 3) > 3 then
            Lemma_Back_Covered (S, Low, High, Position, 3);
         end if;
      end if;
   end Lemma_Covered;

   ------------------------
   -- Lemma_Back_Covered --
   ------------------------

   procedure Lemma_Back_Covered (S : UTF_8_String; Low, High, Position, Back : Natural) is
      Offset : constant Natural := Low + Position - Back;
   begin
      if Position < Back then
         --  The sequence starts before the cut and runs past its lower
         --  boundary: impossible.
         Lemma_Straddle (S, Offset, Low);
         Lemma_Step_Definition (S, Offset);
         pragma Assert (False);
      else
         Lemma_Straddle (S, Offset, High);
         Lemma_Step_Definition (S, Offset);
         Lemma_Step_Local (S, Offset, S (Low + 1 .. High), Position - Back);
         Lemma_Step_Definition (S (Low + 1 .. High), Position - Back);
         pragma Assert (Sequence_Width_At (S (Low + 1 .. High), Position - Back) > Back);
      end if;
   end Lemma_Back_Covered;

   ---------------------------
   -- Lemma_Slice_Well_Formed --
   ---------------------------

   procedure Lemma_Slice_Well_Formed (S : UTF_8_String; Low, High : Natural) is
   begin
      for Position in 0 .. High - Low - 1 loop
         pragma Loop_Invariant (for all K in 0 .. Position - 1 => Is_Covered (S (Low + 1 .. High), K));
         Lemma_Covered (S, Low, High, Position);
      end loop;
   end Lemma_Slice_Well_Formed;

end Aclida.CLI.Value_Slices.Lemmas;
