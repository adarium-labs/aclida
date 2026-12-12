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
       then (Aclida.UTF_8.Octet_At (S, Offset) mod 16) * 4096
            + (Aclida.UTF_8.Octet_At (S, Offset + 1) mod 64) * 64
            + Aclida.UTF_8.Octet_At (S, Offset + 2) mod 64
       else (Aclida.UTF_8.Octet_At (S, Offset) mod 8) * 262_144
            + (Aclida.UTF_8.Octet_At (S, Offset + 1) mod 64) * 4096
            + (Aclida.UTF_8.Octet_At (S, Offset + 2) mod 64) * 64
            + Aclida.UTF_8.Octet_At (S, Offset + 3) mod 64)
   with Global => null, Pre => Offset < S'Length;

   --  The number of octets that the code point Value takes in the WTF-8 form.
   function Encoded_Length (Value : Natural) return Positive
   is (if Value < 16#80# then 1
       elsif Value < 16#800# then 2
       elsif Value < 16#1_0000# then 3
       else 4);

   --  Writes the octets of Value at Position, which is advanced past them. A
   --  surrogate code point gives its three-octet surrogate triplet.
   --  Writes the octets of Value at Position, which is advanced past them. A
   --  code point that is not a surrogate is written in its well-formed UTF-8
   --  form, a surrogate in its surrogate triplet (WTF-8). The room is stated
   --  in subtractive form (Buffer'Last - Position), so no sum overflows.
   procedure Put (Value : Natural; Buffer : in out String; Position : in out Natural)
   with
     Global => null,
     Pre    =>
       Value <= 16#10_FFFF#
       and then Buffer'Last < Natural'Last
       and then Position >= Buffer'First
       and then Position <= Buffer'Last
       and then Buffer'Last - Position >= Encoded_Length (Value) - 1,
     Post   => Position = Position'Old + Encoded_Length (Value);

end Aclida.UTF_8_WTF8_Steps;
