-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_16_Walk.Provenance
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   procedure Lemma_Raw_Length (Raw : String) is
      Units : constant Wide_String := Aclida.UTF_8_WTF8_Kernel.To_UTF_16 (Raw);
   begin
      Aclida.UTF_8_WTF8_Kernel.Lemma_Round_Trip (Raw);
      Lemma_Raw_Length_Is_Encoded (Units);
   end Lemma_Raw_Length;

end Aclida.UTF_16_Walk.Provenance;
