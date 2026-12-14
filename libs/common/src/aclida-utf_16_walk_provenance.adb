-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_WTF8_Encode;

package body Aclida.UTF_16_Walk_Provenance
  with SPARK_Mode
is
   use Aclida.UTF_16_Walk;
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   procedure Lemma_Raw_Length (Units : Wide_String) is
      Octets : constant String := Aclida.UTF_8_WTF8_Kernel.From_UTF_16 (Units);
   begin
      Lemma_Raw_Length_Is_Encoded (Units);
      pragma Assert (Octets'Length = Aclida.UTF_8_WTF8_Encode.Octets_From (Units, 0));
   end Lemma_Raw_Length;

end Aclida.UTF_16_Walk_Provenance;
