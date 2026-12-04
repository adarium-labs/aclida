-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

package body Aclida.OS_Ingress_Decoding
  with SPARK_Mode
is

   procedure Advance (Raw : String; Offset : in out Natural) is
      Width : constant Natural := Aclida.UTF_8.Sequence_Width_At (Raw, Offset);
   begin
      if Width > 0 then
         Offset := Offset + Width;
      else
         Offset := Offset + Aclida.UTF_8.Substitution.Maximal_Subpart_Length (Raw, Offset);
      end if;
   end Advance;

   function Scalar_Count (Raw : String) return Natural is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      while Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Count <= Offset);
         pragma Loop_Variant (Decreases => Raw'Length - Offset);

         Advance (Raw, Offset);
         Count := Count + 1;
      end loop;
      return Count;
   end Scalar_Count;

   function Octets_Before (Raw : String; Scalars : Natural) return Natural is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      while Count < Scalars and then Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Count <= Offset);
         pragma Loop_Variant (Decreases => Raw'Length - Offset);

         Advance (Raw, Offset);
         Count := Count + 1;
      end loop;
      return Offset;
   end Octets_Before;

end Aclida.OS_Ingress_Decoding;
