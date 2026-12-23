-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Cut a well-formed UTF-8 text at two boundaries: the cut is well-formed
--  UTF-8 (private, SPARK).
--
--  @description
--  The lexer splits a command-line element at ASCII octets ("--", "=",
--  short option letters). An ASCII octet is a sequence of its own, so the
--  offset before and the offset after it are boundaries, and the text
--  between two boundaries keeps all its sequences. The lemmas below state it
--  for the octet-wise reading of Aclida.CLI.Parsing.Lexer; each is ghost,
--  proved by GNATprove, and never run. No bound on the length of the text and
--  no lower bound of its indexes is needed: every offset is zero-based.

with Aclida.UTF_8;

private package Aclida.CLI.Parsing.Boundary_Cuts
  with SPARK_Mode => On, Always_Terminates
is
   --  Offset starts a well-formed sequence of S, or is the end of S.
   function Is_Boundary (S : Aclida.UTF_8.UTF_8_String; Offset : Natural) return Boolean
   is (Offset = S'Length or else Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0)
   with Global => null, Pre => Offset <= S'Length;

   --  The octet that follows an ASCII octet of a well-formed text starts a
   --  sequence, or ends the text.
   procedure Lemma_Boundary_After_ASCII (S : Aclida.UTF_8.UTF_8_String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Offset < S'Length and then Aclida.UTF_8.Octet_At (S, Offset) <= 127,
     Post   => Is_Boundary (S, Offset + 1);

   --  The octets Low + 1 .. High of S, between two boundaries, as a text.
   function Cut (S : Aclida.UTF_8.UTF_8_String; Low, High : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Low < High and then High <= S'Length and then Is_Boundary (S, Low) and then Is_Boundary (S, High),
     Post   => Cut'Result'Length = High - Low and then Cut'Result = S (S'First + Low .. S'First + (High - 1));

   --  Two well-formed texts, one after the other in Joined, make a well-formed
   --  text.
   procedure Lemma_Append (Left, Right : Aclida.UTF_8.UTF_8_String; Joined : String)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Left'Length + Right'Length = Joined'Length
       and then (for all I in 0 .. Left'Length - 1 => Joined (Joined'First + I) = Left (Left'First + I))
       and then (for all I in 0 .. Right'Length - 1 =>
                   Joined (Joined'First + Left'Length + I) = Right (Right'First + I)),
     Post   => Aclida.UTF_8.Is_Well_Formed (Joined);

   --  Equal texts are both well formed or both not.
   procedure Lemma_Same_Content (Left, Right : String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Left = Right,
     Post   => Aclida.UTF_8.Is_Well_Formed (Left) = Aclida.UTF_8.Is_Well_Formed (Right);

   --  The start of a well-formed text is a boundary: the text is empty, or a
   --  sequence starts at its first octet.
   procedure Lemma_Boundary_At_Start (S : Aclida.UTF_8.UTF_8_String)
   with Ghost => Static, Global => null, Post => Is_Boundary (S, 0);

   --  One ASCII octet is a well-formed text.
   procedure Lemma_ASCII_Octet (Text : String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Text'Length = 1 and then Aclida.UTF_8.Octet_At (Text, 0) <= 127,
     Post   => Aclida.UTF_8.Is_Well_Formed (Text);

end Aclida.CLI.Parsing.Boundary_Cuts;
