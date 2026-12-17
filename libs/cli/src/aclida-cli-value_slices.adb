-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Value_Slices.Lemmas;

package body Aclida.CLI.Value_Slices
  with SPARK_Mode => On
is
   pragma Assertion_Policy (Ghost => Ignore, Loop_Invariant => Ignore);

   --------------------
   -- Boundary_After --
   --------------------

   function Boundary_After (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural is
   begin
      if Scalars = 0 then
         return 0;
      end if;
      declare
         Previous : constant Natural := Boundary_After (S, Scalars - 1);
      begin
         if Previous >= S'Length then
            return S'Length;
         end if;
         pragma Assert (Aclida.UTF_8_Steps.Step_Width (S, Previous) <= S'Length - Previous);
         return Previous + Aclida.UTF_8_Steps.Step_Width (S, Previous);
      end;
   end Boundary_After;

   ---------
   -- Cut --
   ---------

   function Cut (S : Aclida.UTF_8.UTF_8_String; Low, High : Natural) return Aclida.UTF_8.UTF_8_String is
      Result : String (1 .. High - Low) := [others => Character'First];
   begin
      Lemmas.Lemma_Slice_Well_Formed (S, Low, High);
      for Index in 1 .. High - Low loop
         pragma Loop_Invariant (for all K in 1 .. Index - 1 => Result (K) = S (Low + K));
         Result (Index) := S (Low + Index);
      end loop;
      Aclida.UTF_8.Lemma_Equal_Content (S (Low + 1 .. High), Result);
      return Result;
   end Cut;

   -------------------
   -- Scalar_Count --
   -------------------

   function Scalar_Count (S : Aclida.UTF_8.UTF_8_String) return Natural is
      Position : Natural := 0;
      Count    : Natural := 0;
   begin
      while Position < S'Length loop
         pragma Loop_Invariant (Count <= Position);
         pragma Loop_Invariant (Position <= S'Length);
         pragma Loop_Variant (Decreases => S'Length - Position);
         Position := Position + Aclida.UTF_8_Steps.Step_Width (S, Position);
         Count := Count + 1;
      end loop;
      return Count;
   end Scalar_Count;

   -------------------------------
   -- Octets_Before_Scalars --
   -------------------------------

   function Octets_Before_Scalars (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural is
      Position : Natural := 0;
      Count    : Natural := 0;
   begin
      while Count < Scalars and then Position < S'Length loop
         pragma Loop_Invariant (Count <= Scalars);
         pragma Loop_Invariant (Position <= S'Length);
         pragma Loop_Invariant (Position = Boundary_After (S, Count));
         pragma Loop_Variant (Increases => Count);
         Lemmas.Lemma_Model_Boundary (S, Count);
         Position := Position + Aclida.UTF_8_Steps.Step_Width (S, Position);
         Count := Count + 1;
      end loop;
      if Position = S'Length and then Count < Scalars then
         Lemmas.Lemma_Stall (S, Count, Scalars);
      end if;
      Lemmas.Lemma_Model_Boundary (S, Scalars);
      Lemmas.Lemma_Boundary_Start (S, Position);
      return Position;
   end Octets_Before_Scalars;

   -------------------
   -- Scalar_Slice --
   -------------------

   function Scalar_Slice (S : Aclida.UTF_8.UTF_8_String; Before, Through : Natural) return Aclida.UTF_8.UTF_8_String is
      Low  : constant Natural := Octets_Before_Scalars (S, Before);
      High : constant Natural := Octets_Before_Scalars (S, Through);
   begin
      Lemmas.Lemma_Monotone (S, Before, Through);
      Lemmas.Lemma_Model_Bound (S, Through);
      return Cut (S, Low, High);
   end Scalar_Slice;

end Aclida.CLI.Value_Slices;
