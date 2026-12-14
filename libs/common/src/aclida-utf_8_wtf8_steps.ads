-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The steps of WTF-8 (generalized UTF-8): the width, the code point and the
--  octets of one step, and the encoder of a code point (private, SPARK).
--
--  @description
--  WTF-8 is UTF-8 in which a surrogate code unit U+D800 .. U+DFFF is encoded
--  as its three-octet form ED A0..BF 80..BF (ADR-0045, lot utf8-u3w). A step
--  of a WTF-8 string at a lead octet is either one well-formed UTF-8 sequence
--  (Aclida.UTF_8.Sequence_Width_At) or one surrogate triplet. Put writes the
--  octets of any code point of 0 .. 16#10_FFFF# in that form: the three-octet
--  form of a surrogate is the surrogate triplet.
--
--  The ghost model of the walk and the lemmas about it live in the body and
--  in the sibling lemma packages; this package holds the executable steps.

with Aclida.UTF_8;

private package Aclida.UTF_8_WTF8_Steps
  with SPARK_Mode, Pure, Always_Terminates
is
   --  Put's postcondition compares the buffer with its value on entry; it is
   --  proved, not evaluated, so that no call copies the whole buffer.
   pragma Assertion_Policy (Post => Ignore);
   pragma Unevaluated_Use_Of_Old (Allow);

   --  A surrogate triplet ED A0..BF 80..BF starts at Offset.
   function Is_Surrogate_Triplet (S : String; Offset : Natural) return Boolean
   is (S'Length >= 3
       and then Offset <= S'Length - 3
       and then Aclida.UTF_8.Octet_At (S, Offset) = 16#ED#
       and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#A0# .. 16#BF#
       and then Aclida.UTF_8.Octet_At (S, Offset + 2) in 16#80# .. 16#BF#)
   with Global => null;

   --  The width of the well-formed UTF-8 sequence or of the surrogate triplet
   --  that starts at Offset; 0 when neither starts there.
   function Width (S : String; Offset : Natural) return Natural
   is (if Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0
       then Aclida.UTF_8.Sequence_Width_At (S, Offset)
       elsif Is_Surrogate_Triplet (S, Offset)
       then 3
       else 0)
   with
     Global => null,
     Pre    => Offset < S'Length,
     Post   => Width'Result <= 4 and then (if Width'Result > 0 then Width'Result <= S'Length - Offset);

   --  The octets one step at Offset consumes: its width, or 1 when no
   --  sequence starts there (the step of a string that is not WTF-8).
   function Step_Width (S : String; Offset : Natural) return Positive
   is (if Width (S, Offset) > 0 then Width (S, Offset) else 1)
   with
     Global => null,
     Pre    => Offset < S'Length,
     Post   => Step_Width'Result <= 4 and then Step_Width'Result <= S'Length - Offset;

   --  The code point of the step at Offset (one of the four octet forms).
   function Code_Point (S : String; Offset : Natural) return Natural
   is (if Step_Width (S, Offset) = 1
       then Aclida.UTF_8.Octet_At (S, Offset)
       elsif Step_Width (S, Offset) = 2
       then (Aclida.UTF_8.Octet_At (S, Offset) mod 32) * 64 + Aclida.UTF_8.Octet_At (S, Offset + 1) mod 64
       elsif Step_Width (S, Offset) = 3
       then
         (Aclida.UTF_8.Octet_At (S, Offset) mod 16)
         * 4096
         + (Aclida.UTF_8.Octet_At (S, Offset + 1) mod 64) * 64
         + Aclida.UTF_8.Octet_At (S, Offset + 2) mod 64
       else
         (Aclida.UTF_8.Octet_At (S, Offset) mod 8)
         * 262_144
         + (Aclida.UTF_8.Octet_At (S, Offset + 1) mod 64) * 4096
         + (Aclida.UTF_8.Octet_At (S, Offset + 2) mod 64) * 64
         + Aclida.UTF_8.Octet_At (S, Offset + 3) mod 64)
   with Global => null, Pre => Offset < S'Length;

   --  The number of octets that the code point Value takes in the WTF-8 form.
   function Encoded_Length (Value : Natural) return Positive
   is (if Value < 16#80# then 1 elsif Value < 16#800# then 2 elsif Value < 16#1_0000# then 3 else 4);

   --  A high-surrogate triplet ED A0..AF 80..BF starts at Offset.
   function Is_High_Triplet (S : String; Offset : Natural) return Boolean
   is (Is_Surrogate_Triplet (S, Offset) and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#A0# .. 16#AF#)
   with Ghost, Global => null;

   --  A low-surrogate triplet ED B0..BF 80..BF starts at Offset.
   function Is_Low_Triplet (S : String; Offset : Natural) return Boolean
   is (Is_Surrogate_Triplet (S, Offset) and then Aclida.UTF_8.Octet_At (S, Offset + 1) in 16#B0# .. 16#BF#)
   with Ghost, Global => null;

   --  The octets of the code point Value: its well-formed UTF-8 form, or its
   --  surrogate triplet when Value is a surrogate (WTF-8). Lemma_Atom states
   --  what they are as a step.
   function Atom (Value : Natural) return String
   with
     Global => null,
     Pre    => Value <= 16#10_FFFF#,
     Post   => Atom'Result'First = 1 and then Atom'Result'Length = Encoded_Length (Value);

   --  The octets of Atom (Value) are one step of their own: its width is the
   --  encoded length, its code point is Value, and it is a surrogate triplet
   --  exactly when Value is a surrogate (high or low as Value is).
   procedure Lemma_Atom (Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Value <= 16#10_FFFF#,
     Post   =>
       Width (Atom (Value), 0) = Encoded_Length (Value)
       and then Code_Point (Atom (Value), 0) = Value
       and then Is_High_Triplet (Atom (Value), 0) = (Value in 16#D800# .. 16#DBFF#)
       and then Is_Low_Triplet (Atom (Value), 0) = (Value in 16#DC00# .. 16#DFFF#);

   --  The octets of the atom of a code point that is not a surrogate are one
   --  well-formed UTF-8 sequence.
   procedure Lemma_Atom_Well_Formed (Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Value <= 16#10_FFFF# and then Value not in 16#D800# .. 16#DFFF#,
     Post   =>
       Aclida.UTF_8.Is_Well_Formed (Atom (Value))
       and then Aclida.UTF_8.Sequence_Width_At (Atom (Value), 0) = Encoded_Length (Value);

   --  The first octet of an atom is not a continuation octet (nor a lead that
   --  no sequence has), and its other octets are continuation octets.
   procedure Lemma_Atom_Bytes (Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Value <= 16#10_FFFF#,
     Post   =>
       Aclida.UTF_8.Octet_At (Atom (Value), 0) not in 16#80# .. 16#C1#
       and then (for all Index in 1 .. Encoded_Length (Value) - 1 =>
                   Aclida.UTF_8.Octet_At (Atom (Value), Index) in 16#80# .. 16#BF#);

   --  The octets of Atom (Value): the minimal UTF-8 form of the code point.
   procedure Lemma_Atom_Value (Value : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Value <= 16#10_FFFF#,
     Post   =>
       (if Value < 16#80#
        then Aclida.UTF_8.Octet_At (Atom (Value), 0) = Value
        elsif Value < 16#800#
        then
          Aclida.UTF_8.Octet_At (Atom (Value), 0) = 16#C0# + Value / 64
          and then Aclida.UTF_8.Octet_At (Atom (Value), 1) = 16#80# + Value mod 64
        elsif Value < 16#1_0000#
        then
          Aclida.UTF_8.Octet_At (Atom (Value), 0) = 16#E0# + Value / 4096
          and then Aclida.UTF_8.Octet_At (Atom (Value), 1) = 16#80# + (Value / 64) mod 64
          and then Aclida.UTF_8.Octet_At (Atom (Value), 2) = 16#80# + Value mod 64
        else
          Aclida.UTF_8.Octet_At (Atom (Value), 0) = 16#F0# + Value / 262_144
          and then Aclida.UTF_8.Octet_At (Atom (Value), 1) = 16#80# + (Value / 4096) mod 64
          and then Aclida.UTF_8.Octet_At (Atom (Value), 2) = 16#80# + (Value / 64) mod 64
          and then Aclida.UTF_8.Octet_At (Atom (Value), 3) = 16#80# + Value mod 64);

   --  Appends the octets of Value to the first Written octets of Buffer, which
   --  keeps them and takes Encoded_Length (Value) more. The room is stated in
   --  subtractive form, so no sum overflows.
   procedure Put (Value : Natural; Buffer : in out String; Written : in out Natural)
   with
     Global => null,
     Pre    =>
       Value <= 16#10_FFFF#
       and then Buffer'First = 1
       and then Written <= Buffer'Length
       and then Encoded_Length (Value) <= Buffer'Length - Written,
     Post   =>
       Buffer'First = 1
       and then Buffer'Last = Buffer'Last'Old
       and then Written = Written'Old + Encoded_Length (Value)
       and then (for all Index in 1 .. Written'Old => Buffer (Index) = Buffer'Old (Index))
       and then (for all Index in 1 .. Encoded_Length (Value) => Buffer (Written'Old + Index) = Atom (Value) (Index));

end Aclida.UTF_8_WTF8_Steps;
