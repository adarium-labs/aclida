-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The cut of a well-formed UTF-8 failure text at a character boundary
--  (private, SPARK, ADR-0045, human decision A-U5b-2).
--
--  @description
--  A character boundary of a text T is an offset P, from 0 to T'Length, at
--  which a character starts: P is the end of T, or the octet at P is not a
--  continuation octet (80 .. BF). Kept_Octets gives the largest boundary that
--  does not exceed a limit, and it is at most three octets before that limit:
--  a well-formed text has no run of four continuation octets.
--  Lemma_Prefix_Well_Formed says that the text up to a boundary is well formed.
--  The lemma is ghost and Static: it is proved, never executed (not even under
--  -gnata), so its loop invariant costs nothing at run time.
--  The texts are indexed from 1.

with Aclida.UTF_8;

private package Aclida.CLI.Failure_Cut
  with SPARK_Mode => On, Always_Terminates
is

   --  The octet at Offset is a continuation octet: a cut before it would split
   --  a character.
   function Is_Continuation (Text : Aclida.UTF_8.UTF_8_String; Offset : Natural) return Boolean
   is (Offset < Text'Length and then Aclida.UTF_8.Octet_At (Text, Offset) in 16#80# .. 16#BF#)
   with Global => null, Pre => Text'First = 1;

   --  The largest boundary of Text that does not exceed Limit, where Text is
   --  well formed: the end of Text when it is not longer than Limit, or the
   --  last character boundary up to Limit.
   function Kept_Octets (Text : Aclida.UTF_8.UTF_8_String; Limit : Natural) return Natural
   with
     Global => null,
     Pre    => Text'First = 1 and then Limit <= Natural'Last - 3,
     Post   =>
       Kept_Octets'Result <= Natural'Min (Limit, Text'Length)
       and then Natural'Min (Limit, Text'Length) <= Kept_Octets'Result + 3
       and then (Kept_Octets'Result = Text'Length or else not Is_Continuation (Text, Kept_Octets'Result))
       and then (for all Q in Kept_Octets'Result + 1 .. Natural'Min (Limit, Text'Length) => Is_Continuation (Text, Q));

   --  The text up to a boundary Last of a well-formed text is well formed.
   procedure Lemma_Prefix_Well_Formed (Text : Aclida.UTF_8.UTF_8_String; Last : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Last <= Text'Length
       and then (Last = Text'Length or else not Is_Continuation (Text, Last)),
     Post   => Aclida.UTF_8.Is_Well_Formed (Text (1 .. Last));

   --  The cut text up to a boundary Last, followed by a well-formed Marker, is
   --  well formed (the concatenation is proved here, never executed).
   procedure Lemma_Cut_Well_Formed
     (Text : Aclida.UTF_8.UTF_8_String; Marker : Aclida.UTF_8.UTF_8_String; Last : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Marker'First = 1
       and then Last <= Text'Length
       and then Marker'Length <= Natural'Last - Last
       and then (Last = Text'Length or else not Is_Continuation (Text, Last)),
     Post   => Aclida.UTF_8.Is_Well_Formed (Text (1 .. Last) & Marker);

   --  A text that is not longer than Bound comes back unchanged. A longer text
   --  is cut at the last character boundary p that leaves room for Marker
   --  (p <= Bound - Marker'Length, no boundary in p + 1 .. Bound - Marker'Length),
   --  and Marker follows: the result is at most Bound octets long.
   function Cut
     (Text : Aclida.UTF_8.UTF_8_String; Marker : Aclida.UTF_8.UTF_8_String; Bound : Natural)
      return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       Text'First = 1 and then Marker'First = 1 and then Marker'Length <= Bound and then Bound <= Natural'Last - 3,
     Post   =>
       Cut'Result'First = 1
       and then Cut'Result'Length <= Bound
       and then (if Text'Length <= Bound
                 then Cut'Result = Text
                 else Cut'Result = Text (1 .. Kept_Octets (Text, Bound - Marker'Length)) & Marker);

   --  The cut Result of Text (Result = Cut (Text, Marker, Bound)) is the prescribed one of A-U5b-2, in the statement
   --  of Aclida.CLI.Context.Is_Prescribed_Cut (the same shape, with Marker and Bound). Proved here, on this small
   --  unit: the body of Aclida.CLI.Context calls it as a lemma, so the quantified statement is not proved there.
   procedure Lemma_Cut_Prescribed
     (Text   : Aclida.UTF_8.UTF_8_String;
      Marker : Aclida.UTF_8.UTF_8_String;
      Result : Aclida.UTF_8.UTF_8_String;
      Bound  : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Marker'First = 1
       and then Marker'Length <= Bound
       and then Bound <= Natural'Last - 3
       and then Result'First = 1
       and then Result = Cut (Text, Marker, Bound),
     Post   =>
       Text'First = 1
       and then Result'First = 1
       and then Aclida.UTF_8.Is_Well_Formed (Result)
       and then (if Text'Length <= Bound
                 then Result = Text
                 else
                   Result'Length >= Marker'Length
                   and then Result'Length <= Bound
                   and then Result'Length - Marker'Length < Text'Length
                   and then Aclida.UTF_8.Octet_At (Text, Result'Length - Marker'Length) not in 16#80# .. 16#BF#
                   and then Result (Result'Length - Marker'Length + 1 .. Result'Length) = Marker
                   and then Result (1 .. Result'Length - Marker'Length) = Text (1 .. Result'Length - Marker'Length)
                   and then (for all Q in Result'Length - Marker'Length + 1 .. Bound - Marker'Length =>
                               Q < Text'Length and then Aclida.UTF_8.Octet_At (Text, Q) in 16#80# .. 16#BF#));

end Aclida.CLI.Failure_Cut;
