-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas about the well-formed UTF-8 prefix of a buffer that a loop
--  fills with Aclida.UTF_8_WTF8_Steps.Put (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  A loop that writes the text of a walk atom by atom keeps one fact: the
--  octets written so far are well-formed UTF-8. The fact is a ghost function
--  of the buffer and of the number of octets written, whose definition is in
--  the body of this unit only, so that the proof of the loop carries a single
--  opaque atom instead of the quantifiers of Aclida.UTF_8.Is_Well_Formed. The
--  lemmas give the three moves of the loop: the empty prefix, the append of
--  one atom that is not a surrogate, and the full buffer.

with Aclida.UTF_8;
with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_Prefix_Lemmas
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The first Length octets of Buffer are well-formed UTF-8.
   function Is_Well_Formed_Prefix (Buffer : String; Length : Natural) return Boolean
   with Ghost, Global => null, Pre => Buffer'First = 1 and then Length <= Buffer'Length;

   --  The empty prefix is well formed.
   procedure Lemma_Empty (Buffer : String)
   with Ghost, Global => null, Pre => Buffer'First = 1, Post => Is_Well_Formed_Prefix (Buffer, 0);

   --  The octets of the code point Value, which is not a surrogate, written
   --  after a well-formed prefix of Before keep the prefix of After well formed.
   procedure Lemma_Append (Before, After : String; Kept, Written, Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Before'First = 1
       and then After'First = 1
       and then Kept <= Before'Length
       and then Written <= After'Length
       and then Value <= 16#10_FFFF#
       and then Value not in 16#D800# .. 16#DFFF#
       and then Written - Kept = Aclida.UTF_8_WTF8_Steps.Encoded_Length (Value)
       and then Is_Well_Formed_Prefix (Before, Kept)
       and then (for all Index in 1 .. Kept => After (Index) = Before (Index))
       and then (for all Index in 1 .. Written - Kept =>
                   After (Kept + Index) = Aclida.UTF_8_WTF8_Steps.Atom (Value) (Index)),
     Post   => Is_Well_Formed_Prefix (After, Written);

   --  A well-formed prefix as long as the buffer is the well-formed buffer.
   procedure Lemma_Full (Buffer : String)
   with
     Ghost,
     Global => null,
     Pre    => Buffer'First = 1 and then Is_Well_Formed_Prefix (Buffer, Buffer'Length),
     Post   => Aclida.UTF_8.Is_Well_Formed (Buffer);

end Aclida.UTF_8_Prefix_Lemmas;
