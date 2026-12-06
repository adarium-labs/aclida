-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  U+FFFD substitution of maximal subparts: turns any octet string into a
--  UTF_8_String.
--
--  @description
--  ADR-0045 decision D3 (a): a command-line or environment value that is not
--  well-formed UTF-8 reaches the handler as text in which each maximal
--  ill-formed subpart is replaced by one U+FFFD (octets EF BF BD), the
--  practice of the Unicode Standard, section 3.9 ("U+FFFD Substitution of
--  Maximal Subparts", Table 3-8). The native octets stay available apart
--  (D3 (b), Get_Raw_Value).
--
--  A maximal subpart is the longest prefix, starting at the faulty offset, of
--  a sequence that Table 3-7 allows; it is one octet when the octet there
--  cannot start a sequence. Each subpart becomes three octets, so the result
--  is at most three times as long as the input: the precondition bounds the
--  input length so that this length is representable.
--
--  This child is not Pure (unlike Aclida.UTF_8): its body delegates to
--  Aclida.UTF_8_Decoding.Decode, the one decoder.

package Aclida.UTF_8.Substitution
  with SPARK_Mode, Always_Terminates
is

   --  The longest input To_Well_Formed accepts, in octets. A POSIX argument
   --  or environment string is far shorter (Linux MAX_ARG_STRLEN: 131,072
   --  octets); a caller with an unbounded source checks this bound once.
   MAX_INPUT_LENGTH : constant Natural := Natural'Last / 3;

   --  The octets of U+FFFD REPLACEMENT CHARACTER.
   REPLACEMENT_CHARACTER : constant String := [Character'Val (16#EF#), Character'Val (16#BF#), Character'Val (16#BD#)];

   --  Length of the maximal ill-formed subpart at Offset (Unicode 3.9): one
   --  octet, or the valid start of a sequence that the end of S or a wrong
   --  octet cuts short (at most three octets).
   function Maximal_Subpart_Length (S : String; Offset : Natural) return Positive
   with
     Global => null,
     Pre    => Offset < S'Length and then Sequence_Width_At (S, Offset) = 0,
     Post   => Maximal_Subpart_Length'Result <= 3 and then Maximal_Subpart_Length'Result <= S'Length - Offset;

   --  S with each maximal ill-formed subpart replaced by U+FFFD. A
   --  well-formed S comes back unchanged (with lower bound 1).
   function To_Well_Formed (S : String) return UTF_8_String
   with
     Global => null,
     Pre    => S'Length <= MAX_INPUT_LENGTH,
     Post   =>
       To_Well_Formed'Result'First = 1
       and then To_Well_Formed'Result'Length <= 3 * S'Length
       and then (if Is_Well_Formed (S) then To_Well_Formed'Result = S);

end Aclida.UTF_8.Substitution;
