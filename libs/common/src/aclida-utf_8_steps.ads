-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  One step of the decoding of octets into well-formed UTF-8 (ADR-0045 D3 (a),
--  Algorithm R): the octets it consumes and the octets it emits.
--
--  @description
--  At a given offset, the decoding consumes either one well-formed sequence
--  (Unicode 18.0, Table 3-7), which it emits unchanged, or the maximal
--  ill-formed subpart there (Unicode 3.9, Table 3-8), which it replaces by
--  U+FFFD (EF BF BD). Step_Width is the number of octets consumed,
--  Emit_Width and Emit_Octet the octets emitted.
--
--  The table of the maximal subpart is defined in the body, so that a client
--  proof does not carry it: Step_Width and Is_Sequence are opaque, and their
--  properties are reached through the Lemma_ procedures below. Each property
--  is local: it depends on the octets of the step only (and on the end of
--  the string), which is what makes the decoding commute with a cut at a step
--  boundary (Aclida.UTF_8_Walk).
--
--  The ghost code is not executed (the assertion policy below); GNATprove
--  proves it.

with Aclida.UTF_8;

private package Aclida.UTF_8_Steps
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The octets of U+FFFD REPLACEMENT CHARACTER.
   REPLACEMENT : constant String (1 .. 3) := [Character'Val (16#EF#), Character'Val (16#BF#), Character'Val (16#BD#)];

   --  Length of the maximal ill-formed subpart at Offset (Unicode 3.9): one
   --  octet, or the valid start of a sequence that the end of S or a wrong
   --  octet cuts short (at most three octets).
   function Subpart_Length (S : String; Offset : Natural) return Positive
   with
     Global => null,
     Pre    => Offset < S'Length and then Aclida.UTF_8.Sequence_Width_At (S, Offset) = 0,
     Post   => Subpart_Length'Result <= 3 and then Subpart_Length'Result <= S'Length - Offset;

   --  A well-formed sequence starts at Offset.
   function Is_Sequence (S : String; Offset : Natural) return Boolean
   with Global => null, Pre => Offset < S'Length;

   --  The number of octets the step at Offset consumes: the width of the
   --  well-formed sequence there, else the length of the maximal subpart.
   function Step_Width (S : String; Offset : Natural) return Positive
   with
     Global => null,
     Pre    => Offset < S'Length,
     Post   => Step_Width'Result <= 4 and then Step_Width'Result <= S'Length - Offset;

   --  The number of octets the step at Offset emits: the sequence itself, or
   --  the three octets of U+FFFD.
   function Emit_Width (S : String; Offset : Natural) return Positive
   is (if Is_Sequence (S, Offset) then Step_Width (S, Offset) else 3)
   with Global => null, Pre => Offset < S'Length;

   --  The octet of index Index (zero-based) that the step at Offset emits.
   function Emit_Octet (S : String; Offset : Natural; Index : Natural) return Character
   is (if Is_Sequence (S, Offset) then S (S'First + Offset + Index) else REPLACEMENT (1 + Index))
   with Global => null, Pre => Offset < S'Length and then Index < Emit_Width (S, Offset);

   --  How the step relates to the table of Aclida.UTF_8.
   procedure Lemma_Step_Definition (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length,
     Post   =>
       Is_Sequence (S, Offset) = (Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0)
       and then (if Is_Sequence (S, Offset)
                 then Step_Width (S, Offset) = Aclida.UTF_8.Sequence_Width_At (S, Offset)
                 else Step_Width (S, Offset) = Subpart_Length (S, Offset));

   --  Every octet of a step after the first is a continuation octet.
   procedure Lemma_Interior (S : String; Offset, Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Index > 0 and then Index < Step_Width (S, Offset),
     Post   => Aclida.UTF_8.Octet_At (S, Offset + Index) in 16#80# .. 16#BF#;

   --  A continuation octet that starts a step is a step of its own.
   procedure Lemma_Continuation (S : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < S'Length and then Aclida.UTF_8.Octet_At (S, Offset) in 16#80# .. 16#BF#,
     Post   => Step_Width (S, Offset) = 1;

   --  The step depends only on the octets it consumes: when T holds the
   --  octets of S from S_Offset up to the end of T, and the step of S at
   --  S_Offset does not leave T, the step of T at T_Offset consumes and emits
   --  the same octets.
   procedure Lemma_Step_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S_Offset < S'Length
       and then T_Offset < T'Length
       and then T'Length - T_Offset <= S'Length - S_Offset
       and then Step_Width (S, S_Offset) <= T'Length - T_Offset
       and then (for all D in 0 .. T'Length - T_Offset - 1 =>
                   Aclida.UTF_8.Octet_At (S, S_Offset + D) = Aclida.UTF_8.Octet_At (T, T_Offset + D)),
     Post   =>
       Step_Width (T, T_Offset) = Step_Width (S, S_Offset)
       and then Is_Sequence (T, T_Offset) = Is_Sequence (S, S_Offset)
       and then (for all D in 0 .. Emit_Width (S, S_Offset) - 1 =>
                   Emit_Octet (T, T_Offset, D) = Emit_Octet (S, S_Offset, D));

end Aclida.UTF_8_Steps;
