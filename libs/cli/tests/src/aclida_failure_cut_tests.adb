-------------------------------------------------------------------------------
--  Aclida_Failure_Cut_Tests - the character-boundary cut of a failure text
--  (Aclida.CLI.Failure_Cut through its test seam; U5b coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Failure_Cut_Test_Seam;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Failure_Cut_Tests is

   package Cut_Seam renames Aclida.CLI.Failure_Cut_Test_Seam;

   --  UTF-8 texts written with their octets (Ada strings are byte strings here).
   E_Acute    : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);        --  U+00E9, 2 octets
   Euro       : constant String :=
     Character'Val (16#E2#) & Character'Val (16#82#) & Character'Val (16#AC#);            --  U+20AC, 3 octets
   Smiley     : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
   --  U+1F600, 4 octets

   Marker : constant String := "~";

   type Failure_Cut_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Failure_Cut_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Failure_Cut_Test_Case);

   procedure Test_Cut_Within_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cut_Ascii_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cut_Stops_Before_Two_Octet_Character (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cut_Stops_Before_Four_Octet_Character (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Kept_Octets_Whole_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Kept_Octets_Character_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Continuation_Offsets (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Failure_Cut_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Failure text cut: character boundaries (U5b)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Failure_Cut_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Cut_Within_Bound'Access, "Cut: a text within the bound is unchanged");
      Register_Routine (T, Test_Cut_Ascii_Prefix'Access, "Cut: an ASCII text keeps the prefix and the marker");
      Register_Routine
        (T, Test_Cut_Stops_Before_Two_Octet_Character'Access,
         "Cut: a two-octet character cut in the middle is dropped");
      Register_Routine
        (T, Test_Cut_Stops_Before_Four_Octet_Character'Access,
         "Cut: a four-octet character cut in the middle is dropped");
      Register_Routine (T, Test_Kept_Octets_Whole_Text'Access, "Kept_Octets: a limit past the end keeps the text");
      Register_Routine
        (T, Test_Kept_Octets_Character_Boundaries'Access, "Kept_Octets: each limit keeps the last boundary");
      Register_Routine (T, Test_Is_Continuation_Offsets'Access, "Is_Continuation: offsets past the end are false");
   end Register_Tests;

   procedure Test_Cut_Within_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
   begin
      Assert (Cut_Seam.Cut ("abc", Marker, 5) = "abc", "a text of 3 octets within a bound of 5 is kept whole");
   end Test_Cut_Within_Bound;

   procedure Test_Cut_Ascii_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
   begin
      Assert
        (Cut_Seam.Cut ("abcdef", Marker, 4) = "abc" & Marker,
         "six ASCII octets in a bound of 4 keep three octets and the marker");
   end Test_Cut_Ascii_Prefix;

   procedure Test_Cut_Stops_Before_Two_Octet_Character (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
   begin
      --  "a" then U+00E9 (two octets) then U+00E9: the room left for the text is 2 octets, and
      --  the octet 2 starts inside the first U+00E9, so only "a" is kept.
      Assert
        (Cut_Seam.Cut ("a" & E_Acute & E_Acute, Marker, 3) = "a" & Marker,
         "a cut inside a two-octet character keeps the octets before that character");
   end Test_Cut_Stops_Before_Two_Octet_Character;

   procedure Test_Cut_Stops_Before_Four_Octet_Character (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
   begin
      --  U+1F600 (four octets) then "x": a bound of 4 leaves room for 3 octets of text, which
      --  is inside the four-octet character, so nothing is kept.
      Assert
        (Cut_Seam.Cut (Smiley & "x", Marker, 4) = Marker,
         "a cut inside a four-octet character keeps no octet of it");
   end Test_Cut_Stops_Before_Four_Octet_Character;

   procedure Test_Kept_Octets_Whole_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: helper of the cut (llr_1_cmd.51 clause, a prefix ending on a character boundary); no LLR names it
      pragma Unreferenced (T);
   begin
      Assert (Cut_Seam.Kept_Octets ("ab", 5) = 2, "a limit past the end keeps the whole two-octet text");
   end Test_Kept_Octets_Whole_Text;

   procedure Test_Kept_Octets_Character_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: helper of the cut (llr_1_cmd.51 clause, a prefix ending on a character boundary); no LLR names it
      pragma Unreferenced (T);
   begin
      Assert (Cut_Seam.Kept_Octets ("ab", 1) = 1, "the octet 1 of ASCII text is a boundary");
      Assert (Cut_Seam.Kept_Octets (E_Acute, 1) = 0, "the limit 1 falls inside U+00E9: nothing is kept");
      Assert (Cut_Seam.Kept_Octets ("a" & E_Acute, 2) = 1, "the limit 2 falls inside U+00E9: only 'a' is kept");
      Assert (Cut_Seam.Kept_Octets ("a" & Euro, 3) = 1, "the limit 3 falls inside U+20AC: only 'a' is kept");
      Assert (Cut_Seam.Kept_Octets (Smiley, 3) = 0, "the limit 3 falls inside U+1F600: nothing is kept");
   end Test_Kept_Octets_Character_Boundaries;

   procedure Test_Is_Continuation_Offsets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: helper of the cut (llr_1_cmd.51 clause, a prefix ending on a character boundary); no LLR names it
      pragma Unreferenced (T);
   begin
      Assert (Cut_Seam.Is_Continuation ("a" & E_Acute, 2), "the octet after the first 2 is a continuation octet");
      Assert (not Cut_Seam.Is_Continuation ("a" & E_Acute, 1), "the octet after the first 1 starts a character");
      Assert
        (not Cut_Seam.Is_Continuation ("a" & E_Acute, 3),
         "an offset at the end of the text is not a continuation");
      Assert (not Cut_Seam.Is_Continuation ("a", 1), "an offset past the end of the text is not a continuation");
   end Test_Is_Continuation_Offsets;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Failure_Cut_Test_Case));
      return Result;
   end Suite;

end Aclida_Failure_Cut_Tests;
