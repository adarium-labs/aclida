-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemmas about the WTF-8 prefix of a buffer that a loop fills with
--  Aclida.UTF_8_WTF8_Steps.Put (private, SPARK, lot utf8-u3w W1).
--
--  @description
--  The loop of Aclida.UTF_8.WTF_8.From_UTF_16 writes one atom per step (the
--  octets of a code point, a surrogate in its triplet) and keeps two facts
--  about the octets written so far: they satisfy Aclida.UTF_8.WTF_8.Is_WTF_8,
--  and their last three octets are or are not a high-surrogate triplet. Both
--  are ghost functions of the buffer and of the number of octets written,
--  defined in the body only, so that the proof of the loop carries two opaque
--  atoms instead of the quantifiers of Is_WTF_8.
--
--  An atom is one well-formed UTF-8 sequence or one surrogate triplet, so it
--  covers its own octets; it starts with an octet that is not a continuation
--  octet, and its other octets are continuation octets. That is all the
--  append lemma needs, besides the pair rule: a low-surrogate triplet must not
--  follow a high-surrogate triplet.

with Aclida.UTF_8.WTF_8;
with Aclida.UTF_8_WTF8_Steps;

private package Aclida.UTF_8_WTF8_Validity
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The first Length octets of Buffer satisfy Is_WTF_8.
   function Is_WTF_8_Prefix (Buffer : String; Length : Natural) return Boolean
   with Ghost, Global => null, Pre => Buffer'First = 1 and then Length <= Buffer'Length;

   --  The last three of the first Length octets of Buffer are a high-surrogate
   --  triplet.
   function Ends_With_High (Buffer : String; Length : Natural) return Boolean
   with Ghost, Global => null, Pre => Buffer'First = 1 and then Length <= Buffer'Length;

   --  The empty prefix satisfies Is_WTF_8 and ends with no triplet.
   procedure Lemma_Empty (Buffer : String)
   with
     Ghost,
     Global => null,
     Pre    => Buffer'First = 1,
     Post   => Is_WTF_8_Prefix (Buffer, 0) and then not Ends_With_High (Buffer, 0);

   --  The octets of the code point Value written after a prefix of Before that
   --  satisfies Is_WTF_8 keep the prefix of After satisfying it, unless a
   --  low-surrogate triplet follows a high-surrogate triplet. The new prefix
   --  ends with a high-surrogate triplet exactly when Value is a high
   --  surrogate.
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
       and then Written - Kept = Aclida.UTF_8_WTF8_Steps.Encoded_Length (Value)
       and then Is_WTF_8_Prefix (Before, Kept)
       and then (for all Index in 1 .. Kept => After (Index) = Before (Index))
       and then (for all Index in 1 .. Written - Kept =>
                   After (Kept + Index) = Aclida.UTF_8_WTF8_Steps.Atom (Value) (Index))
       and then (if Ends_With_High (Before, Kept) then Value not in 16#DC00# .. 16#DFFF#),
     Post   =>
       Is_WTF_8_Prefix (After, Written)
       and then Ends_With_High (After, Written) = (Value in 16#D800# .. 16#DBFF#);

   --  A prefix as long as the buffer is the whole buffer.
   procedure Lemma_Full (Buffer : String)
   with
     Ghost,
     Global => null,
     Pre    => Buffer'First = 1 and then Is_WTF_8_Prefix (Buffer, Buffer'Length),
     Post   => Aclida.UTF_8.WTF_8.Is_WTF_8 (Buffer);

end Aclida.UTF_8_WTF8_Validity;
