-------------------------------------------------------------------------------
--  Aclida_UTF_8_Tests - Unit Tests for Aclida.UTF_8
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;     use Aclida.UTF_8;
with Aclida.UTF_8.Literal_Probe;

package body Aclida_UTF_8_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  The String holding the given octets, with lower bound First.
   function Octets (List : Octet_List; First : Positive := 1) return String;

   function Octets (List : Octet_List; First : Positive := 1) return String is
      Result : String (First .. First + List'Length - 1);
   begin
      for Index in List'Range loop
         Result (First + Index - List'First) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   --  Asserts that S is ill-formed, that the membership test agrees, and
   --  that no well-formed sequence starts at Offset.
   procedure Assert_Ill_Formed (S : String; Offset : Natural; Label : String);

   procedure Assert_Ill_Formed (S : String; Offset : Natural; Label : String) is
   begin
      Assert (not Is_Well_Formed (S), Label & ": Is_Well_Formed must be False");
      Assert (S not in UTF_8_String, Label & ": the subtype membership must be False");
      Assert (Sequence_Width_At (S, Offset) = 0, Label & ": no sequence may start at the faulty offset");
   end Assert_Ill_Formed;

   --  Asserts that S is well formed and that the membership test agrees.
   procedure Assert_Well_Formed (S : String; Label : String);

   procedure Assert_Well_Formed (S : String; Label : String) is
   begin
      Assert (Is_Well_Formed (S), Label & ": Is_Well_Formed must be True");
      Assert (S in UTF_8_String, Label & ": the subtype membership must be True");
   end Assert_Well_Formed;

   ---------------------------------------------------------------------------
   --  Test Case: the UTF_8_String predicate
   ---------------------------------------------------------------------------
   type Predicate_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Predicate_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Predicate_Test_Case);

   procedure Test_Well_Formed_Widths (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Table_3_7_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Overlong_Forms (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Above_Last_Code_Point (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Truncated_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lone_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bad_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Never_Occurring_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bounds_Independence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concatenation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Literal_Probe (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sequence_Width_Table_3_7 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The octets that each side of a range boundary of Table 3-7 is made of.
   --  Every range of the table is entered and left through one of them.
   Boundary_Octets : constant Octet_List :=
     [16#00#,
      16#41#,
      16#7F#,
      16#80#,
      16#8F#,
      16#90#,
      16#9F#,
      16#A0#,
      16#BF#,
      16#C0#,
      16#C1#,
      16#C2#,
      16#DF#,
      16#E0#,
      16#ED#,
      16#EF#,
      16#F0#,
      16#F4#,
      16#F5#,
      16#FF#];

   --  Width of the sequence that the octets of List start, read from Table 3-7
   --  (Unicode 18.0) by the rows, not by the formulation of the package.
   function Table_Width (List : Octet_List) return Natural is
      N : constant Natural := List'Length;

      function At_Index (K : Positive) return Natural
      is (List (List'First + K - 1));

      Lead : constant Natural := At_Index (1);
   begin
      if Lead <= 16#7F# then
         return 1;
      elsif Lead in 16#C2# .. 16#DF# and then N >= 2 and then At_Index (2) in 16#80# .. 16#BF# then
         return 2;
      elsif Lead = 16#E0#
        and then N >= 3
        and then At_Index (2) in 16#A0# .. 16#BF#
        and then At_Index (3) in 16#80# .. 16#BF#
      then
         return 3;
      elsif (Lead in 16#E1# .. 16#EC# or else Lead in 16#EE# .. 16#EF#)
        and then N >= 3
        and then At_Index (2) in 16#80# .. 16#BF#
        and then At_Index (3) in 16#80# .. 16#BF#
      then
         return 3;
      elsif Lead = 16#ED#
        and then N >= 3
        and then At_Index (2) in 16#80# .. 16#9F#
        and then At_Index (3) in 16#80# .. 16#BF#
      then
         return 3;
      elsif Lead = 16#F0#
        and then N >= 4
        and then At_Index (2) in 16#90# .. 16#BF#
        and then At_Index (3) in 16#80# .. 16#BF#
        and then At_Index (4) in 16#80# .. 16#BF#
      then
         return 4;
      elsif Lead in 16#F1# .. 16#F3#
        and then N >= 4
        and then At_Index (2) in 16#80# .. 16#BF#
        and then At_Index (3) in 16#80# .. 16#BF#
        and then At_Index (4) in 16#80# .. 16#BF#
      then
         return 4;
      elsif Lead = 16#F4#
        and then N >= 4
        and then At_Index (2) in 16#80# .. 16#8F#
        and then At_Index (3) in 16#80# .. 16#BF#
        and then At_Index (4) in 16#80# .. 16#BF#
      then
         return 4;
      else
         return 0;
      end if;
   end Table_Width;

   function Name (T : Predicate_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF_8_String predicate");
   end Name;

   procedure Register_Tests (T : in out Predicate_Test_Case) is
   begin
      Register_Routine (T, Test_Well_Formed_Widths'Access, "Well-formed sequences of width 1 to 4");
      Register_Routine (T, Test_Table_3_7_Bounds'Access, "Bounds of each row of Table 3-7");
      Register_Routine (T, Test_Overlong_Forms'Access, "Overlong forms are ill-formed");
      Register_Routine (T, Test_Surrogates'Access, "Encoded surrogates are ill-formed");
      Register_Routine (T, Test_Above_Last_Code_Point'Access, "Values above U+10FFFF are ill-formed");
      Register_Routine (T, Test_Truncated_Sequences'Access, "Truncated sequences are ill-formed");
      Register_Routine (T, Test_Lone_Continuation'Access, "Lone continuation octets are ill-formed");
      Register_Routine (T, Test_Bad_Continuation'Access, "A lead octet without its continuation is ill-formed");
      Register_Routine (T, Test_Never_Occurring_Octets'Access, "C0, C1 and F5 to FF never occur");
      Register_Routine (T, Test_Bounds_Independence'Access, "The predicate ignores the string bounds");
      Register_Routine (T, Test_Concatenation'Access, "Concatenation of well-formed strings");
      Register_Routine (T, Test_Literal_Probe'Access, "The client-literal probe runs");
      Register_Routine
        (T, Test_Sequence_Width_Table_3_7'Access, "Sequence_Width_At matches Table 3-7 at every range boundary");
   end Register_Tests;

   procedure Test_Well_Formed_Widths (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
      Mixed : constant String := "é→日本";
   begin
      Assert_Well_Formed ("", "empty string");
      Assert_Well_Formed ("Prints the tree", "ASCII");
      Assert_Well_Formed (Octets ([16#C3#, 16#A9#]), "U+00E9, width 2");
      Assert_Well_Formed (Octets ([16#E2#, 16#86#, 16#92#]), "U+2192, width 3");
      Assert_Well_Formed (Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]), "U+1F600, width 4");
      Assert (Mixed'Length = 11, "the literal holds 2 + 3 + 3 + 3 octets");
      Assert_Well_Formed (Mixed, "non-ASCII literal");
      Assert (Sequence_Width_At ("A", 0) = 1, "an ASCII octet is a sequence of width 1");
      Assert (Sequence_Width_At (Mixed, 0) = 2, "é has width 2");
      Assert (Sequence_Width_At (Mixed, 2) = 3, "→ has width 3");
      Assert (Sequence_Width_At (Mixed, 1) = 0, "no sequence starts on a continuation octet");
      Assert (Is_Covered (Mixed, 1), "a continuation octet is covered by the sequence before it");
   end Test_Well_Formed_Widths;

   procedure Test_Table_3_7_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Well_Formed (Octets ([16#7F#]), "U+007F");
      Assert_Well_Formed (Octets ([16#C2#, 16#80#]), "U+0080");
      Assert_Well_Formed (Octets ([16#DF#, 16#BF#]), "U+07FF");
      Assert_Well_Formed (Octets ([16#E0#, 16#A0#, 16#80#]), "U+0800");
      Assert_Well_Formed (Octets ([16#ED#, 16#9F#, 16#BF#]), "U+D7FF");
      Assert_Well_Formed (Octets ([16#EE#, 16#80#, 16#80#]), "U+E000");
      Assert_Well_Formed (Octets ([16#EF#, 16#BF#, 16#BF#]), "U+FFFF");
      Assert_Well_Formed (Octets ([16#F0#, 16#90#, 16#80#, 16#80#]), "U+10000");
      Assert_Well_Formed (Octets ([16#F4#, 16#8F#, 16#BF#, 16#BF#]), "U+10FFFF");
      Assert (Sequence_Width_At (Octets ([16#F4#, 16#8F#, 16#BF#, 16#BF#]), 0) = 4, "U+10FFFF has width 4");
   end Test_Table_3_7_Bounds;

   procedure Test_Sequence_Width_Table_3_7 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Sequence_Width_At at every Table 3-7 range boundary)
      pragma Unreferenced (T);
      Mismatches : Natural := 0;
      Total      : Natural;
      Rest       : Natural;
      Octets_B   : Octet_List (1 .. 4);
   begin
      for Lead in Natural range 0 .. 255 loop
         for Length in Positive range 1 .. 4 loop
            Total := 1;
            for Unused in 2 .. Length loop
               Total := Total * Boundary_Octets'Length;
            end loop;

            for Code in 0 .. Total - 1 loop
               Octets_B (1) := Lead;
               Rest := Code;
               for Index in 2 .. Length loop
                  Octets_B (Index) := Boundary_Octets (Boundary_Octets'First + Rest mod Boundary_Octets'Length);
                  Rest := Rest / Boundary_Octets'Length;
               end loop;

               declare
                  Sequence : constant Octet_List := Octets_B (1 .. Length);
               begin
                  if Sequence_Width_At (Octets (Sequence), 0) /= Table_Width (Sequence) then
                     Mismatches := Mismatches + 1;
                  end if;
               end;
            end loop;
         end loop;
      end loop;

      Assert (Mismatches = 0, "Sequence_Width_At differs from Table 3-7 for" & Natural'Image (Mismatches));
   end Test_Sequence_Width_Table_3_7;

   procedure Test_Overlong_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#C0#, 16#AF#]), 0, "C0 AF, overlong '/'");
      Assert_Ill_Formed (Octets ([16#C1#, 16#BF#]), 0, "C1 BF, overlong U+007F");
      Assert_Ill_Formed (Octets ([16#E0#, 16#80#, 16#80#]), 0, "E0 80 80, overlong U+0000");
      Assert_Ill_Formed (Octets ([16#E0#, 16#9F#, 16#BF#]), 0, "E0 9F BF, overlong U+07FF");
      Assert_Ill_Formed (Octets ([16#F0#, 16#80#, 16#80#, 16#80#]), 0, "F0 80 80 80, overlong U+0000");
      Assert_Ill_Formed (Octets ([16#F0#, 16#8F#, 16#BF#, 16#BF#]), 0, "F0 8F BF BF, overlong U+FFFF");
   end Test_Overlong_Forms;

   procedure Test_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#ED#, 16#A0#, 16#80#]), 0, "ED A0 80, U+D800");
      Assert_Ill_Formed (Octets ([16#ED#, 16#BF#, 16#BF#]), 0, "ED BF BF, U+DFFF");
      Assert_Ill_Formed
        (Octets ([16#ED#, 16#A0#, 16#BD#, 16#ED#, 16#B2#, 16#A9#]), 0, "a surrogate pair (CESU-8 form)");
   end Test_Surrogates;

   procedure Test_Above_Last_Code_Point (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#F4#, 16#90#, 16#80#, 16#80#]), 0, "F4 90 80 80, U+110000");
      Assert_Ill_Formed (Octets ([16#F4#, 16#BF#, 16#BF#, 16#BF#]), 0, "F4 BF BF BF, U+13FFFF");
   end Test_Above_Last_Code_Point;

   procedure Test_Truncated_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#C3#]), 0, "C3 at the end");
      Assert_Ill_Formed (Octets ([16#E2#, 16#82#]), 0, "E2 82, truncated U+20AC");
      Assert_Ill_Formed (Octets ([16#F0#, 16#9F#, 16#98#]), 0, "F0 9F 98, truncated U+1F600");
      Assert_Ill_Formed ("abc" & Octets ([16#E2#, 16#82#]), 3, "a truncated sequence after ASCII");
      Assert (Is_Well_Formed ("abc" & Octets ([16#E2#, 16#82#, 16#AC#])), "the completed sequence is well formed");
   end Test_Truncated_Sequences;

   procedure Test_Lone_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#80#]), 0, "80 alone");
      Assert_Ill_Formed (Octets ([16#BF#]), 0, "BF alone");
      Assert_Ill_Formed ("a" & Octets ([16#80#]) & "b", 1, "80 between ASCII octets");
      Assert_Ill_Formed (Octets ([16#C3#, 16#A9#, 16#A9#]), 2, "a fourth octet after a complete sequence");
      Assert (not Is_Covered (Octets ([16#C3#, 16#A9#, 16#A9#]), 2), "the extra continuation octet is not covered");
   end Test_Lone_Continuation;

   procedure Test_Bad_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      Assert_Ill_Formed (Octets ([16#C3#, 16#28#]), 0, "C3 28");
      Assert_Ill_Formed (Octets ([16#E2#, 16#28#, 16#A1#]), 0, "E2 28 A1");
      Assert_Ill_Formed (Octets ([16#F0#, 16#28#, 16#8C#, 16#BC#]), 0, "F0 28 8C BC");
   end Test_Bad_Continuation;

   procedure Test_Never_Occurring_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
   begin
      for Octet in 16#F5# .. 16#FF# loop
         Assert_Ill_Formed (Octets ([Octet, 16#80#, 16#80#, 16#80#]), 0, "lead octet" & Natural'Image (Octet));
      end loop;
      Assert_Ill_Formed (Octets ([16#C0#, 16#80#]), 0, "C0 80");
      Assert_Ill_Formed (Octets ([16#C1#, 16#80#]), 0, "C1 80");
   end Test_Never_Occurring_Octets;

   procedure Test_Bounds_Independence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
      Shifted : constant String := Octets ([16#E2#, 16#86#, 16#92#], First => 1_000);
      Line    : constant String := "ab" & "é→日本" & "cd";
   begin
      Assert (Shifted'First = 1_000, "the test string starts at 1000");
      Assert_Well_Formed (Shifted, "U+2192 with lower bound 1000");
      Assert (Sequence_Width_At (Shifted, 0) = 3, "offsets are zero based");
      Assert_Well_Formed (Line (3 .. 13), "a slice holding whole sequences");
      Assert_Ill_Formed (Line (4 .. 13), 0, "a slice starting inside a sequence");
      Assert_Well_Formed (Line (10 .. 9), "a null slice");
   end Test_Bounds_Independence;

   procedure Test_Concatenation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (Is_Well_Formed, proof-verified; run-time octet classes only)
      pragma Unreferenced (T);
      Left  : constant String := "Caf" & Octets ([16#C3#, 16#A9#]);
      Right : constant String := Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]);
   begin
      Assert_Well_Formed (Left & Right, "two well-formed strings");
      Assert_Well_Formed (Right & Left, "two well-formed strings, swapped");
      Assert_Ill_Formed (Octets ([16#E2#, 16#82#]), 0, "first half of U+20AC");
      Assert_Well_Formed (Octets ([16#E2#, 16#82#]) & Octets ([16#AC#]), "two ill-formed halves of U+20AC");
   end Test_Concatenation;

   procedure Test_Literal_Probe (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (client-literal proof probe; proof evidence, no run-time clause)
      pragma Unreferenced (T);
      Left  : constant String := "Caf" & Octets ([16#C3#, 16#A9#]);
      Right : constant String := Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]);
   begin
      --  Run-time smoke test of the proof probe: each client literal is
      --  accepted by a parameter of UTF_8_String (the predicate is checked
      --  here too, under -gnata).
      Aclida.UTF_8.Literal_Probe.Short_ASCII;
      Aclida.UTF_8.Literal_Probe.Non_ASCII;
      Aclida.UTF_8.Literal_Probe.ASCII_200_One_Line;
      Aclida.UTF_8.Literal_Probe.ASCII_200_Pieces;
      Aclida.UTF_8.Literal_Probe.Mixed_200_Pieces;
      Aclida.UTF_8.Literal_Probe.Concatenation_With_Lemma (Left, Right);
   end Test_Literal_Probe;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Predicate_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF_8_Tests;
