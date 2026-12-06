-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;

package body Aclida.UTF_8_Boundaries
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8;

   -----------------
   -- Is_Boundary --
   -----------------

   function Is_Boundary (S : String; Offset : Natural) return Boolean
   is (for all Back in 1 .. Natural'Min (3, Offset) => Step_Width (S, Offset - Back) <= Back);

   -------------------------
   -- Lemma_Boundary_Back --
   -------------------------

   procedure Lemma_Boundary_Back (S : String; Offset, Back : Natural) is null;

   --  An offset that holds a lead octet (not a continuation octet) is a
   --  boundary: a step that covered it would have it as a continuation.
   procedure Lemma_Lead_Boundary (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Octet_At (S, Offset) not in 16#80# .. 16#BF#,
     Post   => Is_Boundary (S, Offset);

   procedure Lemma_Lead_Boundary (S : String; Offset : Natural) is
   begin
      for Back in 1 .. Natural'Min (3, Offset) loop
         if Step_Width (S, Offset - Back) > Back then
            Lemma_Interior (S, Offset - Back, Back);
         end if;
         pragma Loop_Invariant (for all B in 1 .. Back => Step_Width (S, Offset - B) <= B);
      end loop;
   end Lemma_Lead_Boundary;

   --  A step longer than one octet starts at a boundary.
   procedure Lemma_Long_Step_Boundary (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Step_Width (S, Offset) > 1,
     Post   => Is_Boundary (S, Offset);

   procedure Lemma_Long_Step_Boundary (S : String; Offset : Natural) is
   begin
      if Octet_At (S, Offset) in 16#80# .. 16#BF# then
         Lemma_Continuation (S, Offset);
      end if;
      Lemma_Lead_Boundary (S, Offset);
   end Lemma_Long_Step_Boundary;

   -------------------------
   -- Lemma_Next_Boundary --
   -------------------------

   procedure Lemma_Next_Boundary (S : String; Offset : Natural) is
      Next : constant Natural := Offset + Step_Width (S, Offset);
   begin
      for Back in 1 .. Natural'Min (3, Next) loop
         if Next - Back > Offset then
            --  Inside the step: a continuation octet, a step of one octet.
            Lemma_Interior (S, Offset, Next - Back - Offset);
            Lemma_Continuation (S, Next - Back);
         elsif Next - Back < Offset then
            --  Before the step: the boundary Offset bounds it.
            Lemma_Boundary_Back (S, Offset, Offset - (Next - Back));
         end if;
         pragma Loop_Invariant (for all B in 1 .. Back => Step_Width (S, Next - B) <= B);
      end loop;
   end Lemma_Next_Boundary;

   -----------------------
   -- Lemma_No_Straddle --
   -----------------------

   procedure Lemma_No_Straddle (S : String; Offset, Later : Natural) is
   begin
      if Later - Offset <= 3 then
         Lemma_Boundary_Back (S, Later, Later - Offset);
      end if;
   end Lemma_No_Straddle;

   --------------
   -- Previous --
   --------------

   function Previous (S : String; Offset : Natural) return Natural is
   begin
      if Is_Boundary (S, Offset - 1) then
         Lemma_No_Straddle (S, Offset - 1, Offset);
         pragma Assert (Is_Boundary (S, Offset - 1));
         return Offset - 1;
      end if;
      if Offset >= 2 and then Is_Boundary (S, Offset - 2) then
         Lemma_No_Straddle (S, Offset - 2, Offset);
         if Step_Width (S, Offset - 2) = 1 then
            Lemma_Next_Boundary (S, Offset - 2);
         end if;
         pragma Assert (Is_Boundary (S, Offset - 2));
         return Offset - 2;
      end if;
      if Offset >= 3 and then Is_Boundary (S, Offset - 3) then
         Lemma_No_Straddle (S, Offset - 3, Offset);
         if Step_Width (S, Offset - 3) < 3 then
            Lemma_Next_Boundary (S, Offset - 3);
         end if;
         pragma Assert (Is_Boundary (S, Offset - 3));
         return Offset - 3;
      end if;
      --  Offset - 1 .. Offset - 3 are not boundaries, and 0 is one: the step
      --  that covers Offset - 1 is long, so it starts at a boundary, which can
      --  only be Offset - 4.
      pragma Assert (Offset >= 4);
      if Step_Width (S, Offset - 2) > 1 then
         Lemma_Long_Step_Boundary (S, Offset - 2);
      end if;
      if Step_Width (S, Offset - 3) > 1 then
         Lemma_Long_Step_Boundary (S, Offset - 3);
      end if;
      pragma Assert (Step_Width (S, Offset - 4) > 3);
      Lemma_Long_Step_Boundary (S, Offset - 4);
      pragma Assert (Is_Boundary (S, Offset - 4));
      return Offset - 4;
   end Previous;

   ----------------
   -- Lemma_Ends --
   ----------------

   procedure Lemma_Ends (S : String) is null;

end Aclida.UTF_8_Boundaries;
