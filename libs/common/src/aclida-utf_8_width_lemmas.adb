-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Width_Lemmas
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   --------------------------
   -- Lemma_Sequence_Local --
   --------------------------

   procedure Lemma_Sequence_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural) is null;

   ---------------------
   -- Lemma_Step_Local --
   ---------------------

   procedure Lemma_Step_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural) is
   begin
      if Aclida.UTF_8.Sequence_Width_At (S, S_Offset) > 0 then
         Lemma_Sequence_Local (S, S_Offset, T, T_Offset);
      end if;
   end Lemma_Step_Local;

   -------------------------
   -- Lemma_Covered_Cases --
   -------------------------

   procedure Lemma_Covered_Cases (S : String; Offset : Natural) is null;

end Aclida.UTF_8_Width_Lemmas;
