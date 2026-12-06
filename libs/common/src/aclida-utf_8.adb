-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;

package body Aclida.UTF_8
  with SPARK_Mode
is

   -------------------------
   -- Lemma_Concatenation --
   -------------------------

   procedure Lemma_Concatenation (Left, Right : UTF_8_String) is
      Result : constant String := Left & Right;
   begin
      pragma Assert (for all D in 0 .. Left'Length - 1 => Octet_At (Left, D) = Octet_At (Result, D));
      pragma Assert (for all D in 0 .. Right'Length - 1 => Octet_At (Right, D) = Octet_At (Result, Left'Length + D));

      for Offset in 0 .. Left'Length - 1 loop
         Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Left, Result, 0, Offset);
         pragma Loop_Invariant (for all O in 0 .. Offset => Is_Covered (Result, O));
      end loop;

      for Offset in 0 .. Right'Length - 1 loop
         Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Right, Result, Left'Length, Offset);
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
            Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Left, Right, 0, Offset);
         end if;
         if Is_Covered (Right, Offset) then
            Aclida.UTF_8_Lemmas.Lemma_Covered_Transfer (Right, Left, 0, Offset);
         end if;
         pragma Loop_Invariant (for all O in 0 .. Offset => Is_Covered (Left, O) = Is_Covered (Right, O));
      end loop;
   end Lemma_Equal_Content;

end Aclida.UTF_8;
