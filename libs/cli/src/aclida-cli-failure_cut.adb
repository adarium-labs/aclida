-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Failure_Cut
  with SPARK_Mode => On
is

   --  The first octet of a well-formed text is not a continuation octet.
   procedure Lemma_Start_Not_Continuation (Text : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Text'First = 1 and then Text'Length > 0,
     Post   => not Is_Continuation (Text, 0);

   procedure Lemma_Start_Not_Continuation (Text : Aclida.UTF_8.UTF_8_String) is
   begin
      pragma Assert (Aclida.UTF_8.Is_Covered (Text, 0));
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text, 0) > 0);
   end Lemma_Start_Not_Continuation;

   --  Three continuation octets in a row end at Offset: the octet before them starts a character, for the
   --  octet at Offset is covered by a sequence that starts at most three octets before it, and a continuation
   --  octet starts none.
   procedure Lemma_Run_Of_Continuations (Text : Aclida.UTF_8.UTF_8_String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Offset >= 3
       and then Offset < Text'Length
       and then Is_Continuation (Text, Offset)
       and then Is_Continuation (Text, Offset - 1)
       and then Is_Continuation (Text, Offset - 2),
     Post   => not Is_Continuation (Text, Offset - 3);

   procedure Lemma_Run_Of_Continuations (Text : Aclida.UTF_8.UTF_8_String; Offset : Natural) is
   begin
      pragma Assert (Aclida.UTF_8.Is_Covered (Text, Offset));
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text, Offset) = 0);
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text, Offset - 1) = 0);
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text, Offset - 2) = 0);
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text, Offset - 3) > 3);
   end Lemma_Run_Of_Continuations;

   function Kept_Octets (Text : Aclida.UTF_8.UTF_8_String; Limit : Natural) return Natural is
      Last : constant Natural := Natural'Min (Limit, Text'Length);
   begin
      --  The octets before Last end a character when Last is the end of Text or
      --  the octet at Last starts one. Otherwise the character that holds Last
      --  starts at most three octets before it: the first of the three octets
      --  before Last that starts a character is the cut. Four continuation
      --  octets in a row contradict the well-formedness of Text (the last one
      --  must be covered by a sequence that starts within three octets).
      if Last = Text'Length or else not Is_Continuation (Text, Last) then
         return Last;
      end if;

      --  The octet at Last is a continuation octet, so Text is not empty, and the octet 0 is not one (a
      --  well-formed text starts with a character): Last is at least 1, and each octet below that is a
      --  continuation octet raises the lower bound of Last by one.
      Lemma_Start_Not_Continuation (Text);
      if not Is_Continuation (Text, Last - 1) then
         return Last - 1;
      end if;
      if not Is_Continuation (Text, Last - 2) then
         return Last - 2;
      end if;
      pragma Assert (Last >= 3);
      Lemma_Run_Of_Continuations (Text, Last);
      return Last - 3;
   end Kept_Octets;

   --  A sequence of width W that starts at Start: its octets after the first
   --  are continuation octets.
   procedure Lemma_Continuation_Inside (Text : Aclida.UTF_8.UTF_8_String; Start : Natural; Step : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Start < Text'Length
       and then Aclida.UTF_8.Sequence_Width_At (Text, Start) > 0
       and then Step >= 1
       and then Step < Aclida.UTF_8.Sequence_Width_At (Text, Start),
     Post   => Is_Continuation (Text, Start + Step);

   --  A sequence that starts at Start and lies before the boundary Last keeps
   --  its width in the prefix, and it ends at or before Last.
   procedure Lemma_Width_In_Prefix (Text : Aclida.UTF_8.UTF_8_String; Last : Natural; Start : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Last <= Text'Length
       and then Start < Last
       and then (Last = Text'Length or else not Is_Continuation (Text, Last))
       and then Aclida.UTF_8.Sequence_Width_At (Text, Start) > 0,
     Post   =>
       Start + Aclida.UTF_8.Sequence_Width_At (Text, Start) <= Last
       and then Aclida.UTF_8.Sequence_Width_At (Text (1 .. Last), Start) = Aclida.UTF_8.Sequence_Width_At (Text, Start);

   procedure Lemma_Continuation_Inside (Text : Aclida.UTF_8.UTF_8_String; Start : Natural; Step : Natural) is
   begin
      null;
   end Lemma_Continuation_Inside;

   procedure Lemma_Width_In_Prefix (Text : Aclida.UTF_8.UTF_8_String; Last : Natural; Start : Natural) is
      Width : constant Natural := Aclida.UTF_8.Sequence_Width_At (Text, Start);
   begin
      if Start + Width > Last then
         --  Last lies strictly inside the sequence: it would be a continuation octet.
         Lemma_Continuation_Inside (Text, Start, Last - Start);
         pragma Assert (False);
      end if;
      pragma Assert (Aclida.UTF_8.Sequence_Width_At (Text (1 .. Last), Start) = Width);
   end Lemma_Width_In_Prefix;

   --  Offset is covered in Text: it starts a sequence or lies in one that starts
   --  at most three octets before it. The cover stays in the prefix up to Last.
   procedure Lemma_Covered_In_Prefix (Text : Aclida.UTF_8.UTF_8_String; Last : Natural; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Text'First = 1
       and then Last <= Text'Length
       and then Offset < Last
       and then (Last = Text'Length or else not Is_Continuation (Text, Last))
       and then Aclida.UTF_8.Is_Covered (Text, Offset),
     Post   => Aclida.UTF_8.Is_Covered (Text (1 .. Last), Offset);

   --  A sequence that starts at Offset - Back, of width above Back, covers Offset.
   --  S is a String, not a UTF_8_String: the prefix is not yet known to be well formed (it is what the
   --  caller proves), and the lemma uses the octets only.
   procedure Lemma_Covered_By_Back (S : String; Offset : Natural; Back : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Back >= 1
       and then Back <= Natural'Min (3, Offset)
       and then Aclida.UTF_8.Sequence_Width_At (S, Offset - Back) > Back,
     Post   => Aclida.UTF_8.Is_Covered (S, Offset);

   procedure Lemma_Covered_By_Back (S : String; Offset : Natural; Back : Natural) is
   begin
      null;
   end Lemma_Covered_By_Back;

   procedure Lemma_Covered_In_Prefix (Text : Aclida.UTF_8.UTF_8_String; Last : Natural; Offset : Natural) is
   begin
      if Aclida.UTF_8.Sequence_Width_At (Text, Offset) > 0 then
         Lemma_Width_In_Prefix (Text, Last, Offset);
      else
         for Back in 1 .. Natural'Min (3, Offset) loop
            pragma Loop_Invariant (Aclida.UTF_8.Sequence_Width_At (Text, Offset) = 0);
            pragma
              Loop_Invariant (for all B in 1 .. Back - 1 => Aclida.UTF_8.Sequence_Width_At (Text, Offset - B) <= B);
            if Aclida.UTF_8.Sequence_Width_At (Text, Offset - Back) > Back then
               Lemma_Width_In_Prefix (Text, Last, Offset - Back);
               --  The witness of the cover, in the prefix: Back is in 1 .. 3 and Offset - Back starts a sequence
               --  of width above Back that ends at or before Last.
               Lemma_Covered_By_Back (Text (1 .. Last), Offset, Back);
               return;
            end if;
         end loop;
         --  Offset is covered (Pre) and starts no sequence: the cover is a sequence
         --  found by the loop, a contradiction.
         pragma Assert (False);
      end if;
   end Lemma_Covered_In_Prefix;

   procedure Lemma_Prefix_Well_Formed (Text : Aclida.UTF_8.UTF_8_String; Last : Natural) is
   begin
      for Offset in 0 .. Last - 1 loop
         pragma Loop_Invariant (for all Q in 0 .. Offset - 1 => Aclida.UTF_8.Is_Covered (Text (1 .. Last), Q));
         Lemma_Covered_In_Prefix (Text, Last, Offset);
      end loop;
   end Lemma_Prefix_Well_Formed;

   procedure Lemma_Cut_Well_Formed
     (Text : Aclida.UTF_8.UTF_8_String; Marker : Aclida.UTF_8.UTF_8_String; Last : Natural) is
   begin
      Lemma_Prefix_Well_Formed (Text, Last);
      Aclida.UTF_8.Lemma_Concatenation (Text (1 .. Last), Marker);
   end Lemma_Cut_Well_Formed;

   function Cut
     (Text : Aclida.UTF_8.UTF_8_String; Marker : Aclida.UTF_8.UTF_8_String; Bound : Natural)
      return Aclida.UTF_8.UTF_8_String is
   begin
      if Text'Length <= Bound then
         return Text;
      end if;

      declare
         Last : constant Natural := Kept_Octets (Text, Bound - Marker'Length);
      begin
         Lemma_Cut_Well_Formed (Text, Marker, Last);
         return Text (1 .. Last) & Marker;
      end;
   end Cut;

   --  The octets after the boundary of Kept_Octets, up to Limit, are continuation octets: the statement of
   --  Kept_Octets, quantified over Octet_At (the form of the statement of Lemma_Cut_Prescribed).
   procedure Lemma_Room_Continuations (Text : Aclida.UTF_8.UTF_8_String; Limit : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Text'First = 1 and then Limit <= Natural'Last - 3 and then Limit < Text'Length,
     Post   =>
       (for all Q in Kept_Octets (Text, Limit) + 1 .. Limit => Aclida.UTF_8.Octet_At (Text, Q) in 16#80# .. 16#BF#);

   procedure Lemma_Room_Continuations (Text : Aclida.UTF_8.UTF_8_String; Limit : Natural) is
      Last : constant Natural := Kept_Octets (Text, Limit);
   begin
      for Index in Last + 1 .. Limit loop
         pragma
           Loop_Invariant
             (for all Earlier in Last + 1 .. Index - 1 => Aclida.UTF_8.Octet_At (Text, Earlier) in 16#80# .. 16#BF#);
         pragma Assert (Is_Continuation (Text, Index));
      end loop;
   end Lemma_Room_Continuations;

   procedure Lemma_Cut_Prescribed
     (Text   : Aclida.UTF_8.UTF_8_String;
      Marker : Aclida.UTF_8.UTF_8_String;
      Result : Aclida.UTF_8.UTF_8_String;
      Bound  : Natural) is
   begin
      pragma Assert (Cut (Text, Marker, Bound) = Result);
      if Text'Length > Bound then
         declare
            --  Result is Text (1 .. Last) & Marker, with Last the boundary given by Kept_Octets.
            Last : constant Natural := Kept_Octets (Text, Bound - Marker'Length);
         begin
            pragma Assert (Last <= Bound - Marker'Length);
            pragma Assert (Last < Text'Length);
            pragma Assert (Result'Length = Last + Marker'Length);
            pragma Assert (Result (1 .. Last) = Text (1 .. Last));
            pragma Assert (Result (Last + 1 .. Result'Length) = Marker);
            pragma Assert (not Is_Continuation (Text, Last));
            Lemma_Cut_Well_Formed (Text, Marker, Last);
            pragma Assert (Result = Text (1 .. Last) & Marker);
            pragma Assert (Bound - Marker'Length <= Natural'Last - 3);
            pragma Assert (Bound - Marker'Length < Text'Length);
            Lemma_Room_Continuations (Text, Bound - Marker'Length);
         end;
      end if;
   end Lemma_Cut_Prescribed;

end Aclida.CLI.Failure_Cut;
