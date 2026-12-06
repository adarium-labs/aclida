-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Decoded.Properties;
with Aclida.UTF_8_Decoding;
with Aclida.UTF_8_Steps;

--  To_Well_Formed is the one decoder of Aclida, Aclida.UTF_8_Decoding.Decode,
--  whose proof gives the postcondition here. The ghost code is not executed
--  (the assertion policy below); GNATprove proves it.

package body Aclida.UTF_8.Substitution
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   ----------------------------
   -- Maximal_Subpart_Length --
   ----------------------------

   function Maximal_Subpart_Length (S : String; Offset : Natural) return Positive is
   begin
      return Aclida.UTF_8_Steps.Subpart_Length (S, Offset);
   end Maximal_Subpart_Length;

   --  The decoding of S is well formed, and is S itself when S is well formed.
   procedure Lemma_Decode (S : String)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_INPUT_LENGTH,
     Post   =>
       Is_Well_Formed (Aclida.UTF_8_Decoding.Decode (S))
       and then (if Is_Well_Formed (S) then Aclida.UTF_8_Decoding.Decode (S) = S);

   procedure Lemma_Decode (S : String) is
   begin
      Aclida.UTF_8_Decoded.Properties.Lemma_Decoded_Well_Formed (S, Aclida.UTF_8_Decoding.Decode (S));
      if Is_Well_Formed (S) then
         Aclida.UTF_8_Decoded.Properties.Lemma_Decoded_Identity (S, Aclida.UTF_8_Decoding.Decode (S));
      end if;
   end Lemma_Decode;

   --------------------
   -- To_Well_Formed --
   --------------------

   function To_Well_Formed (S : String) return UTF_8_String is
   begin
      Lemma_Decode (S);
      return Aclida.UTF_8_Decoding.Decode (S);
   end To_Well_Formed;

end Aclida.UTF_8.Substitution;
