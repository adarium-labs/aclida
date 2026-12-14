-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_16_Walk_Provenance;
with Aclida.UTF_8_WTF8_Kernel;

package body Aclida.OS_Ingress_Wire
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   function Length (Units : Bounded_Units) return Natural is
      Walked : constant Wide_String := Aclida.OS_Ingress_Units.To_Wide_String (Units);
      Octets : constant String := Aclida.UTF_8_WTF8_Kernel.From_UTF_16 (Walked);
   begin
      Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length (Walked);
      return Octets'Length;
   end Length;

   function Raw (Units : Bounded_Units) return String is
      Walked : constant Wide_String := Aclida.OS_Ingress_Units.To_Wide_String (Units);
   begin
      pragma Assert (Walked'Length <= Aclida.UTF_16_Walk.MAX_UNITS);
      Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length (Walked);
      return Aclida.UTF_8_WTF8_Kernel.From_UTF_16 (Walked);
   end Raw;

   function Scalar_Count (Units : Bounded_Units) return Natural is
      Walked : constant Wide_String := Aclida.OS_Ingress_Units.To_Wide_String (Units);
   begin
      Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length (Walked);
      return Aclida.UTF_16_Walk.Scalar_Count (Walked);
   end Scalar_Count;

   function Text (Units : Bounded_Units) return Aclida.UTF_8.UTF_8_String is
      Walked : constant Wide_String := Aclida.OS_Ingress_Units.To_Wide_String (Units);
   begin
      pragma Assert (Walked'Length <= Aclida.UTF_16_Walk.MAX_UNITS);
      Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length (Walked);
      return Aclida.UTF_16_Walk.Text (Walked);
   end Text;

   function Octets_Before (Units : Bounded_Units; Scalars : Natural) return Natural is
      Walked : constant Wide_String := Aclida.OS_Ingress_Units.To_Wide_String (Units);
   begin
      Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length (Walked);
      return Aclida.UTF_16_Walk.Octets_Before (Walked, Scalars);
   end Octets_Before;

end Aclida.OS_Ingress_Wire;
