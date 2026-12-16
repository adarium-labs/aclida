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
   pragma Assertion_Policy (Ghost => Ignore);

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

   -------------------------------
   -- Octets_Before_Scalars --
   -------------------------------

   function Octets_Before_Scalars (S : Aclida.UTF_8.UTF_8_String; Scalars : Natural) return Natural is
   begin
      Lemmas.Lemma_Boundary_Octets (S, Scalars);
      return Aclida.OS_Ingress_Decoding.Octets_Before (S, Scalars);
   end Octets_Before_Scalars;

   -------------------
   -- Scalar_Slice --
   -------------------

   function Scalar_Slice (S : Aclida.UTF_8.UTF_8_String; Before, Through : Natural)
                          return Aclida.UTF_8.UTF_8_String
   is
      Low  : constant Natural := Aclida.OS_Ingress_Decoding.Octets_Before (S, Before);
      High : constant Natural := Aclida.OS_Ingress_Decoding.Octets_Before (S, Through);
   begin
      Lemmas.Lemma_Scalar_Order (S, Before, Through);
      Lemmas.Lemma_Boundary_Octets (S, Before);
      Lemmas.Lemma_Boundary_Octets (S, Through);
      return Cut (S, Low, High);
   end Scalar_Slice;

end Aclida.CLI.Value_Slices;
