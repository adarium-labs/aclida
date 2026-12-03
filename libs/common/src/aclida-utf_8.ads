-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The public UTF-8 text contract of Aclida: the subtype UTF_8_String and
--  its validity predicate.
--
--  @description
--  This package defines the text contract that ADR-0045 (section 1) sets for
--  the public API of Aclida: text as a sequence of UTF-8 code units held in a
--  String. One Character is one octet, an index is an octet index and
--  'Length counts octets. The API adopts it lot by lot (lot utf8-string-type,
--  sub-lots U0 to U5); until a unit is migrated, its text still crosses the
--  interface as String_Types.String_Type.
--
--  UTF_8_String is a subtype of String whose Dynamic_Predicate states that
--  the octets are well-formed UTF-8 (Unicode 18.0, Table 3-7). The predicate
--  is an expression function, visible here and not recursive, so that a
--  client can prove at the call site a call that passes a literal to a
--  UTF_8_String parameter, such as Set_Long_Description (Cmd, "Prints the
--  tree") once that operation takes UTF_8_String (ADR-0045 section 2, P2).
--
--  The formulation is local: a string is well formed exactly when every
--  octet offset is covered by a well-formed sequence that starts at it or at
--  most three octets before it. UTF-8 is self-synchronizing, so this is the
--  same as splitting the string into well-formed sequences. The private
--  child Aclida.UTF_8.SPARKlib_Bridge proves that Is_Well_Formed has the same
--  meaning as SPARKlib's Is_Valid_UTF_8 (Lemma_Equivalent_To_SPARKlib).
--
--  All functions use zero-based octet offsets, independent of the bounds of
--  the string: a slice S (5 .. 9) satisfies the predicate on its content
--  alone.
--
--  Source encoding: a non-ASCII String literal is UTF-8 only when the source
--  is compiled without -gnatW8.

package Aclida.UTF_8
  with SPARK_Mode, Pure, Always_Terminates
is

   --  The octet at a zero-based offset, independent of the bounds of S.
   function Octet_At (S : String; Offset : Natural) return Natural
   is (Character'Pos (S (S'First + Offset)))
   with Global => null, Pre => Offset < S'Length;

   --  Width of the well-formed sequence that starts at Offset (Unicode 18.0,
   --  Table 3-7), or 0 when no well-formed sequence starts there. The nine
   --  rows are written as SPARKlib writes them. Octets after the sequence
   --  are not examined.
   function Sequence_Width_At (S : String; Offset : Natural) return Natural
   is (if Octet_At (S, Offset) <= 16#7F#
       then 1
       elsif Octet_At (S, Offset) in 16#C2# .. 16#DF#
         and then S'Length - Offset >= 2
         and then Octet_At (S, Offset + 1) in 16#80# .. 16#BF#
       then 2
       elsif Octet_At (S, Offset) = 16#E0#
         and then S'Length - Offset >= 3
         and then Octet_At (S, Offset + 1) in 16#A0# .. 16#BF#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
       then 3
       elsif Octet_At (S, Offset) in 16#E1# .. 16#EC# | 16#EE# .. 16#EF#
         and then S'Length - Offset >= 3
         and then Octet_At (S, Offset + 1) in 16#80# .. 16#BF#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
       then 3
       elsif Octet_At (S, Offset) = 16#ED#
         and then S'Length - Offset >= 3
         and then Octet_At (S, Offset + 1) in 16#80# .. 16#9F#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
       then 3
       elsif Octet_At (S, Offset) = 16#F0#
         and then S'Length - Offset >= 4
         and then Octet_At (S, Offset + 1) in 16#90# .. 16#BF#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
         and then Octet_At (S, Offset + 3) in 16#80# .. 16#BF#
       then 4
       elsif Octet_At (S, Offset) in 16#F1# .. 16#F3#
         and then S'Length - Offset >= 4
         and then Octet_At (S, Offset + 1) in 16#80# .. 16#BF#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
         and then Octet_At (S, Offset + 3) in 16#80# .. 16#BF#
       then 4
       elsif Octet_At (S, Offset) = 16#F4#
         and then S'Length - Offset >= 4
         and then Octet_At (S, Offset + 1) in 16#80# .. 16#8F#
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
         and then Octet_At (S, Offset + 3) in 16#80# .. 16#BF#
       then 4
       else 0)
   with
     Global => null,
     Pre    => Offset < S'Length,
     Post   =>
       Sequence_Width_At'Result <= 4
       and then (if Sequence_Width_At'Result > 0 then Sequence_Width_At'Result <= S'Length - Offset);

   --  Offset starts a well-formed sequence, or lies inside one that starts at
   --  most three octets before it.
   function Is_Covered (S : String; Offset : Natural) return Boolean
   is (Sequence_Width_At (S, Offset) > 0
       or else (for some Back in 1 .. Natural'Min (3, Offset) => Sequence_Width_At (S, Offset - Back) > Back))
   with Global => null, Pre => Offset < S'Length;

   --  S is well-formed UTF-8: every offset is covered.
   function Is_Well_Formed (S : String) return Boolean
   is (S'Length = 0 or else (for all Offset in Natural range 0 .. S'Length - 1 => Is_Covered (S, Offset)))
   with Global => null;

   --  Text under the contract of this package: well-formed UTF-8 octets.
   subtype UTF_8_String is String with Dynamic_Predicate => Is_Well_Formed (UTF_8_String);

   --  The Unicode version of the data of the UTF-8 text units: the case tables
   --  (Aclida.UTF_8.UCD_Case_Tables) and the umwi width and grapheme tables. The
   --  gate tools/check_unicode_version.sh fails when umwi's record differs.
   UNICODE_VERSION : constant String := "18.0.0";

   --  The concatenation of two well-formed strings is well formed. A client
   --  that builds text with "&" calls it as a ghost statement. The
   --  precondition is the range check of Left & Right itself: the result
   --  starts at Left'First unless Left is null (RM 4.5.3). For a Left with
   --  lower bound 1 it reads Left'Length <= Natural'Last - Right'Length.
   procedure Lemma_Concatenation (Left, Right : UTF_8_String)
   with
     Ghost,
     Global => null,
     Pre    => (if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last),
     Post   => Is_Well_Formed (Left & Right);

   --  Well-formedness depends on the octets only, not on the bounds: two
   --  strings with equal content (Ada "=" on String) are both well formed or
   --  both not.
   procedure Lemma_Equal_Content (Left, Right : String)
   with Ghost, Global => null, Pre => Left = Right, Post => Is_Well_Formed (Left) = Is_Well_Formed (Right);

private

   --  Proof helpers shared by the body of this package and its private
   --  children. Each one is a ghost procedure proved in the body.

   --  A well-formed sequence of A occurs at B_Offset in B when B holds the
   --  same octets there: it has the same width in B.
   procedure Lemma_Same_Width (A : String; A_Offset : Natural; B : String; B_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       A_Offset < A'Length
       and then B_Offset < B'Length
       and then Sequence_Width_At (A, A_Offset) > 0
       and then Sequence_Width_At (A, A_Offset) <= B'Length - B_Offset
       and then (for all D in 0 .. Sequence_Width_At (A, A_Offset) - 1 =>
                   Octet_At (A, A_Offset + D) = Octet_At (B, B_Offset + D)),
     Post   => Sequence_Width_At (B, B_Offset) = Sequence_Width_At (A, A_Offset);

   --  An offset inside the well-formed sequence that starts at Start is
   --  covered.
   procedure Lemma_Covered_Inside (S : String; Start, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Start <= Offset and then Offset < S'Length and then Offset - Start < Sequence_Width_At (S, Start),
     Post   => Is_Covered (S, Offset);

   --  Coverage carries over to a string B that holds all the octets of A,
   --  starting at offset Shift.
   procedure Lemma_Covered_Transfer (A : String; B : String; Shift : Natural; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Offset < A'Length
       and then Shift <= B'Length
       and then A'Length <= B'Length - Shift
       and then (for all D in 0 .. A'Length - 1 => Octet_At (A, D) = Octet_At (B, Shift + D))
       and then Is_Covered (A, Offset),
     Post   => Is_Covered (B, Shift + Offset);

   --  Self-synchronization: in a well-formed string, the offset that follows
   --  a well-formed sequence starts the next well-formed sequence.
   procedure Lemma_Next_Sequence (S : String; Start : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Start < S'Length
       and then Sequence_Width_At (S, Start) > 0
       and then Sequence_Width_At (S, Start) < S'Length - Start
       and then Is_Covered (S, Start + Sequence_Width_At (S, Start)),
     Post   => Sequence_Width_At (S, Start + Sequence_Width_At (S, Start)) > 0;

   --  A string that is exactly one well-formed sequence is well formed.
   procedure Lemma_Single_Sequence (T : String)
   with
     Ghost,
     Global => null,
     Pre    => T'Length > 0 and then Sequence_Width_At (T, 0) = T'Length,
     Post   => Is_Well_Formed (T);

end Aclida.UTF_8;
