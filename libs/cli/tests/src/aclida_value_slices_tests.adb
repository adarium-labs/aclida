-------------------------------------------------------------------------------
--  Aclida_Value_Slices_Tests - UTF-8 cuts at character boundaries (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with AUnit.Assertions;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with Aclida.CLI.Value_Slices_Test_Seam;

package body Aclida_Value_Slices_Tests is

   use AUnit.Assertions;

   package Slices renames Aclida.CLI.Value_Slices_Test_Seam;

   type Slice_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Well-formed UTF-8 octets of the code points used below.
   ACUTE : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
   ARROW : constant String := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#);
   GRIN  : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
   REPL  : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);

   --  Test_Cut_Ascii: an ASCII text cut at each boundary.
   procedure Test_Cut_Ascii (T : in out Slice_Test) is
      --@covers none: unit test of the private cut, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "abcdef";
   begin
      Assert (Slices.Cut (Text, 0, 0) = "", "empty cut at the start");
      Assert (Slices.Cut (Text, 6, 6) = "", "empty cut at the end");
      Assert (Slices.Cut (Text, 2, 2) = "", "empty cut in the middle");
      Assert (Slices.Cut (Text, 2, 4) = "cd", "middle cut");
      Assert (Slices.Cut (Text, 0, 1) = "a", "first octet");
      Assert (Slices.Cut (Text, 0, 6) = Text, "whole text");
   end Test_Cut_Ascii;

   --  Test_Cut_Empty_Text: the empty text has one boundary, 0.
   procedure Test_Cut_Empty_Text (T : in out Slice_Test) is
      --@covers none: unit test of the private cut, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
   begin
      Assert (Slices.Cut ("", 0, 0) = "", "cut of the empty text");
      Assert (Slices.Octets_Before_Scalars ("", 0) = 0, "octets before no scalar of the empty text");
   end Test_Cut_Empty_Text;

   --  Test_Cut_Multibyte: the two-, three- and four-octet sequences, and
   --  the cuts at their boundaries.
   procedure Test_Cut_Multibyte (T : in out Slice_Test) is
      --@covers none: unit test of the private cut, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "a" & ACUTE & ARROW & GRIN & "z";
   begin
      --  Boundaries: 0, 1, 3, 6, 10, 11.
      Assert (Slices.Cut (Text, 1, 3) = ACUTE, "two-octet sequence");
      Assert (Slices.Cut (Text, 3, 6) = ARROW, "three-octet sequence");
      Assert (Slices.Cut (Text, 6, 10) = GRIN, "four-octet sequence");
      Assert (Slices.Cut (Text, 1, 6) = ACUTE & ARROW, "two sequences");
      Assert (Slices.Cut (Text, 10, 11) = "z", "last octet");
      Assert (Slices.Cut (Text, 3, 3) = "", "empty cut between sequences");
      Assert (Slices.Cut (Text, 11, 11) = "", "empty cut at the end");
      Assert (Slices.Cut (Text, 0, 11) = Text, "whole multibyte text");
   end Test_Cut_Multibyte;

   --  A cut whose High falls inside a character breaks the precondition of the cut (boundaries): the
   --  precondition is checked, so the call is rejected with Assertion_Error (U5b coverage).
   procedure Test_Cut_Inside_Character_Rejected (T : in out Slice_Test) is
      --@covers none: precondition of the private cut (boundaries), stated by the value-slices design (S2b-1)
      pragma Unreferenced (T);
      Text     : constant String := "a" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Rejected : Boolean := False;
   begin
      begin
         declare
            Cut_Text : constant String := Slices.Cut (Text, 0, 2);
         begin
            Assert (Cut_Text'Length = 2, "unreachable: the call must be rejected before it returns");
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Rejected := True;
      end;
      Assert (Rejected, "a cut ending inside U+00E9 is rejected by its precondition");
      Assert (Slices.Cut (Text, 0, 1) = "a", "a cut ending at the boundary after 'a' keeps that octet");
   end Test_Cut_Inside_Character_Rejected;

   --  Test_Cut_After_Equal_Sign: a key and a value, cut after the sign.
   procedure Test_Cut_After_Equal_Sign (T : in out Slice_Test) is
      --@covers none: unit test of the private cut, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "cl" & ACUTE & "=" & ACUTE;
   begin
      --  Boundaries: 0, 1, 2, 4, 5, 7.
      Assert (Slices.Cut (Text, 0, 5) = "cl" & ACUTE & "=", "key with its sign");
      Assert (Slices.Cut (Text, 5, 7) = ACUTE, "value after the sign");
      Assert (Slices.Cut (Text, 4, 5) = "=", "the sign alone");
      Assert (Slices.Cut (Text, 2, 4) = ACUTE, "accented letter of the key");
   end Test_Cut_After_Equal_Sign;

   --  Test_Cut_Replacement_Character: U+FFFD is three octets, not a
   --  replacement of the text.
   procedure Test_Cut_Replacement_Character (T : in out Slice_Test) is
      --@covers none: unit test of the private cut, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "a" & REPL & "b";
   begin
      --  Boundaries: 0, 1, 4, 5.
      Assert (Slices.Cut (Text, 1, 4) = REPL, "replacement character");
      Assert (Slices.Cut (Text, 4, 5) = "b", "after the replacement character");
   end Test_Cut_Replacement_Character;

   --  Test_Octets_Before_Scalars: the octet offsets of the character ranks,
   --  and a rank past the end of the text.
   procedure Test_Octets_Before_Scalars (T : in out Slice_Test) is
      --@covers none: unit test of the rank to octet conversion, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "a" & ARROW & GRIN;
   begin
      Assert (Slices.Octets_Before_Scalars (Text, 0) = 0, "no scalar");
      Assert (Slices.Octets_Before_Scalars (Text, 1) = 1, "one scalar: the letter");
      Assert (Slices.Octets_Before_Scalars (Text, 2) = 4, "two scalars: the arrow");
      Assert (Slices.Octets_Before_Scalars (Text, 3) = 8, "three scalars: the emoji");
      Assert (Slices.Octets_Before_Scalars (Text, 9) = 8, "past the last scalar: the end");
   end Test_Octets_Before_Scalars;

   --  Test_Scalar_Slice_Name: a token with multibyte characters after its
   --  ASCII prefix, cut at several character ranks.
   procedure Test_Scalar_Slice_Name (T : in out Slice_Test) is
      --@covers none: unit test of the scalar-range slice, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "--name=" & ACUTE & ARROW & GRIN;
   begin
      --  Ten characters: - - n a m e = é → 😀.
      Assert (Slices.Scalar_Slice (Text, 0, 10) = Text, "whole token");
      Assert (Slices.Scalar_Slice (Text, 7, 8) = ACUTE, "the accented value");
      Assert (Slices.Scalar_Slice (Text, 7, 9) = ACUTE & ARROW, "two value characters");
      Assert (Slices.Scalar_Slice (Text, 8, 10) = ARROW & GRIN, "arrow and emoji");
      Assert (Slices.Scalar_Slice (Text, 9, 9) = "", "empty range at the end");
      Assert (Slices.Scalar_Slice (Text, 0, 2) = "--", "dashes");
      Assert (Slices.Scalar_Slice (Text, 6, 7) = "=", "sign");
      Assert (Slices.Scalar_Slice (Text, 2, 6) = "name", "name");
   end Test_Scalar_Slice_Name;

   --  Test_Scalar_Slice_Empty_Text: the empty range of the empty text.
   procedure Test_Scalar_Slice_Empty_Text (T : in out Slice_Test) is
      --@covers none: unit test of the scalar-range slice, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
   begin
      Assert (Slices.Scalar_Slice ("", 0, 0) = "", "empty range of the empty text");
   end Test_Scalar_Slice_Empty_Text;

   --  Test_Scalar_Slice_To_End: the text --name=é→😀 has sixteen octets and
   --  ten characters; the octet count of every rank and the slices that end
   --  on the last character (the emoji) are exact.
   procedure Test_Scalar_Slice_To_End (T : in out Slice_Test) is
      --@covers none: unit test of the scalar-range slice, stated by the value-slices design (sub-lot S2b-1)
      pragma Unreferenced (T);
      Text : constant String := "--name=" & ACUTE & ARROW & GRIN;
   begin
      Assert (Text'Length = 16, "sixteen octets");
      Assert (Slices.Octets_Before_Scalars (Text, 7) = 7, "seven scalars: the sign, seven octets");
      Assert (Slices.Octets_Before_Scalars (Text, 8) = 9, "eight scalars: after the accented letter");
      Assert (Slices.Octets_Before_Scalars (Text, 9) = 12, "nine scalars: after the arrow");
      Assert (Slices.Octets_Before_Scalars (Text, 10) = 16, "all ten scalars: the whole text");
      Assert (Slices.Scalar_Slice (Text, 9, 10) = GRIN, "slice ending on the emoji");
      Assert (Slices.Scalar_Slice (Text, 7, 10) = ACUTE & ARROW & GRIN, "slice from the accent to the emoji");
      Assert (Slices.Scalar_Slice (Text, 10, 10) = "", "empty slice at the very end");
   end Test_Scalar_Slice_To_End;

   --  Test_Scalar_Slice_Replacement_Run: a repaired text made of U+FFFD
   --  (three octets each) and one letter, cut at character ranks: the
   --  replacement characters are whole characters of the slices.
   procedure Test_Scalar_Slice_Replacement_Run (T : in out Slice_Test) is
      --@covers none: unit test of the scalar-range slice of a repaired text (lot U5b)
      pragma Unreferenced (T);
      Text : constant String := REPL & REPL & REPL & "x" & REPL;
   begin
      --  Five characters; boundaries: 0, 3, 6, 9, 10, 13.
      Assert (Text'Length = 13, "thirteen octets");
      Assert (Slices.Octets_Before_Scalars (Text, 4) = 10, "four scalars: after the letter");
      Assert (Slices.Octets_Before_Scalars (Text, 5) = 13, "five scalars: the end");
      Assert (Slices.Octets_Before_Scalars (Text, 6) = 13, "past the last scalar: the end");
      Assert (Slices.Scalar_Slice (Text, 0, 3) = REPL & REPL & REPL, "leading replacement characters");
      Assert (Slices.Scalar_Slice (Text, 1, 2) = REPL, "one replacement character");
      Assert (Slices.Scalar_Slice (Text, 3, 4) = "x", "the letter between them");
      Assert (Slices.Scalar_Slice (Text, 2, 5) = REPL & "x" & REPL, "from a replacement to the end");
      Assert (Slices.Scalar_Slice (Text, 4, 5) = REPL, "trailing replacement character");
      Assert (Slices.Scalar_Slice (Text, 5, 5) = "", "empty range at the end");
      Assert (Slices.Cut (Text, 3, 9) = REPL & REPL, "cut of two replacement characters");
   end Test_Scalar_Slice_Replacement_Run;

   package Caller is new AUnit.Test_Caller (Slice_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Caller.Create ("UTF-8 slices: cut of ASCII", Test_Cut_Ascii'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: cut of the empty text", Test_Cut_Empty_Text'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: cut of multibyte text", Test_Cut_Multibyte'Access));
      Result.Add_Test
        (Caller.Create
           ("UTF-8 slices: a cut inside a character is rejected by its precondition",
            Test_Cut_Inside_Character_Rejected'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: cut after an equal sign", Test_Cut_After_Equal_Sign'Access));
      Result.Add_Test
        (Caller.Create ("UTF-8 slices: cut of a replacement character", Test_Cut_Replacement_Character'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: octets before scalars", Test_Octets_Before_Scalars'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: scalar slice of a token", Test_Scalar_Slice_Name'Access));
      Result.Add_Test
        (Caller.Create ("UTF-8 slices: scalar slice of the empty text", Test_Scalar_Slice_Empty_Text'Access));
      Result.Add_Test (Caller.Create ("UTF-8 slices: scalar slice to the end", Test_Scalar_Slice_To_End'Access));
      Result.Add_Test
        (Caller.Create ("UTF-8 slices: scalar slice of a repaired text", Test_Scalar_Slice_Replacement_Run'Access));
      return Result;
   end Suite;

end Aclida_Value_Slices_Tests;
