-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Splitting_Tests - Unit Tests for the Windows command-line split
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.OS_Ingress_Bounds;
with Aclida.OS_Ingress_Splitting;

package body Aclida.OS_Ingress_Splitting_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.OS_Ingress_Splitting;
   use type Aclida.OS_Ingress_Bounds.Natural_Array;

   type Unit_List is array (Positive range <>) of Natural range 0 .. 16#FFFF#;

   Quote : constant Wide_Character := '"';
   Slash : constant Wide_Character := '\';
   Tab   : constant Wide_Character := Wide_Character'Val (9);

   --  The Wide_String holding the given code units, with lower bound 1.
   function Units (List : Unit_List) return Wide_String;

   function Units (List : Unit_List) return Wide_String is
      Result : Wide_String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Wide_Character'Val (List (Index));
      end loop;
      return Result;
   end Units;

   --  The arguments of Line, each one between brackets, in order; the sizes of
   --  the split are checked on the way: one entry per argument, the arguments
   --  lie in the units in order and the units between two of them, and after
   --  the last, are the outer apostrophes that the table entries drop.
   function Render (Line : Wide_String) return Wide_String;

   function Render (Line : Wide_String) return Wide_String is
      Count   : constant Natural := Argument_Count (Line);
      Total   : constant Natural := Total_Units (Line);
      Buffer  : Wide_String (1 .. Total);
      Starts  : Natural_Array (1 .. Count);
      Lengths : Natural_Array (1 .. Count);
      Result  : Wide_String (1 .. Total + 2 * Count);
      Last    : Natural := 0;
      Next    : Natural := 0;
   begin
      Split (Line, Buffer, Starts, Lengths);
      for K in 1 .. Count loop
         Assert (Starts (K) >= Next, "the arguments are in order");
         Assert (Starts (K) - Next <= 2, "at most the outer apostrophes of two arguments lie between two");
         Assert
           (Buffer (Next + 1 .. Starts (K)) = [1 .. Starts (K) - Next => '''],
            "the units between two arguments are apostrophes");
         Assert (Lengths (K) <= Total - Starts (K), "the argument lies in the units");
         Next := Starts (K) + Lengths (K);
         Last := Last + 1;
         Result (Last) := '[';
         Result (Last + 1 .. Last + Lengths (K)) := Buffer (Starts (K) + 1 .. Starts (K) + Lengths (K));
         Last := Last + Lengths (K) + 1;
         Result (Last) := ']';
      end loop;
      Assert (Total - Next <= 1, "at most one apostrophe follows the last argument");
      Assert
        (Buffer (Next + 1 .. Total) = [1 .. Total - Next => '''], "the units after the last argument are apostrophes");
      return Result (1 .. Last);
   end Render;

   procedure Check (Line : Wide_String; Expected : Wide_String; Label : String);

   procedure Check (Line : Wide_String; Expected : Wide_String; Label : String) is
   begin
      Assert (Render (Line) = Expected, Label & ": the arguments");
   end Check;

   type Splitting_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Splitting_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Splitting_Test_Case);

   procedure Test_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Separators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quoted_Zone (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quote_Pair (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Backslashes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unclosed_Quote (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Units_Kept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Expansion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Outer_Apostrophes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Measured_Vectors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Passes_Agree (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Trimmed_Neighbours (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bounds_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Splitting_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Windows command-line split");
   end Name;

   procedure Register_Tests (T : in out Splitting_Test_Case) is
   begin
      Register_Routine (T, Test_Program_Name'Access, "The program name is consumed and not returned");
      Register_Routine (T, Test_Separators'Access, "Space and tab separate arguments, runs and ends give none");
      Register_Routine (T, Test_Quoted_Zone'Access, "A quote opens a zone that keeps spaces and tabs");
      Register_Routine (T, Test_Quote_Pair'Access, "A pair of quotes in a zone keeps nothing");
      Register_Routine (T, Test_Backslashes'Access, "Backslashes before a quote are halved, an odd one keeps it");
      Register_Routine (T, Test_Unclosed_Quote'Access, "An unclosed quote takes the rest of the line");
      Register_Routine (T, Test_Units_Kept'Access, "Other units are kept, unpaired surrogates included");
      Register_Routine (T, Test_No_Expansion'Access, "Wildcards are literal and never expanded");
      Register_Routine (T, Test_Outer_Apostrophes'Access, "The outer pair of apostrophes of an argument is dropped");
      Register_Routine (T, Test_Measured_Vectors'Access, "The 20 command lines measured on Windows");
      Register_Routine (T, Test_Passes_Agree'Access, "The measure and the fill agree on the sizes");
      Register_Routine (T, Test_Trimmed_Neighbours'Access, "Two adjacent trimmed arguments, one empty, in the buffer");
      Register_Routine (T, Test_Bounds_Predicates'Access, "The bounds of the argument tables, one clause at a time");
   end Register_Tests;

   procedure Test_Program_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.77
      pragma Unreferenced (T);
   begin
      Check ("", "", "the empty line");
      Check ("prog", "", "the program name alone");
      Check (Quote & "C:\a b\prog.exe" & Quote, "", "a quoted program name alone");
      Check ("C:\dir\prog.exe x", "[x]", "a path as program name");
      Check ("prog" & Quote & "a b" & Quote & " x", "[x]", "a quote in the program name");
      Check ("  x", "[x]", "a line that starts with separators has an empty program name");
      Assert (Program_End ("prog x") = 4, "the program name ends at the first space");
      Assert (Program_End (Quote & "a b" & Quote & " x") = 5, "a space in a quoted zone does not end it");
      Assert (Program_End ("") = 0, "the empty line has an empty program name");
   end Test_Program_Name;

   procedure Test_Separators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.78
      pragma Unreferenced (T);
   begin
      Check ("prog a b", "[a][b]", "one space");
      Check ("prog a" & Tab & "b", "[a][b]", "one tab");
      Check ("prog   a  " & Tab & "  b", "[a][b]", "runs of separators");
      Check ("prog  x" & Tab, "[x]", "separators in front and at the end");
      Check ("prog    ", "", "separators only");
   end Test_Separators;

   procedure Test_Quoted_Zone (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.79
      pragma Unreferenced (T);
   begin
      Check ("prog " & Quote & "abc d" & Quote, "[abc d]", "spaces in a zone");
      Check ("prog " & Quote & "a" & Tab & "b" & Quote, "[a" & Tab & "b]", "a tab in a zone");
      Check ("prog " & Quote & Quote & " x", "[][x]", "an empty zone is an empty argument");
      Check ("prog " & Quote & Quote, "[]", "an empty zone at the end");
      Check ("prog a" & Quote & "b c" & Quote & "d", "[ab cd]", "a zone inside an argument");
      Check ("prog a" & Quote & Quote & "b", "[ab]", "an empty zone inside an argument");
   end Test_Quoted_Zone;

   procedure Test_Quote_Pair (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.80
      pragma Unreferenced (T);
   begin
      Check ("prog " & Quote & "a b" & Quote & Quote & "c d" & Quote, "[a bc d]", "a pair in a zone");
      Check ("prog " & Quote & "a" & Quote & Quote & "b" & Quote, "[ab]", "a pair in a zone, no space");
      Check ("prog " & Quote & Quote & Quote & Quote, "[]", "two pairs");
      Check ("prog a" & Quote & "b" & Quote & Quote & " c d", "[ab c d]", "a pair that opens a zone again");
   end Test_Quote_Pair;

   procedure Test_Backslashes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.81
      --@covers llr_8_parse.82
      pragma Unreferenced (T);
   begin
      --  Zero backslashes: the quote toggles the zone.
      Check ("prog a" & Quote & "b c" & Quote, "[ab c]", "zero backslashes");
      --  Two backslashes before a quote give one and toggle the zone.
      Check ("prog a" & Slash & Slash & Quote & "b c" & Quote, "[a" & Slash & "b c]", "two backslashes");
      Check
        ("prog " & Quote & "a" & Slash & Slash & Quote & " b", "[a" & Slash & "][b]", "two backslashes close a zone");
      --  An odd run gives half, rounded down, and a literal quote.
      Check ("prog a" & Slash & Quote & "b", "[a" & Quote & "b]", "one backslash");
      Check ("prog a" & Slash & Slash & Slash & Quote & "b c", "[a" & Slash & Quote & "b][c]", "three backslashes");
      --  Backslashes with no quote after them are kept all.
      Check ("prog a" & Slash & "b" & Slash & Slash & "c", "[a" & Slash & "b" & Slash & Slash & "c]", "no quote");
      Check ("prog a" & Slash & Slash, "[a" & Slash & Slash & "]", "backslashes at the end of an argument");
      Check ("prog a" & Slash & Slash & " b", "[a" & Slash & Slash & "][b]", "backslashes before a separator");
   end Test_Backslashes;

   procedure Test_Unclosed_Quote (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.83
      pragma Unreferenced (T);
   begin
      Check ("prog " & Quote & "abc d", "[abc d]", "the rest of the line");
      Check ("prog a " & Quote & "b" & Tab & "c  ", "[a][b" & Tab & "c  ]", "separators kept to the end");
      Check ("prog " & Quote & "a" & Slash & Slash, "[a" & Slash & Slash & "]", "backslashes at the end of a zone");
      Check ("prog " & Quote, "[]", "a quote alone");
   end Test_Unclosed_Quote;

   procedure Test_Units_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.84
      pragma Unreferenced (T);
   begin
      Check ("prog " & Units ([16#E9#]), "[" & Units ([16#E9#]) & "]", "a BMP unit");
      Check ("prog " & Units ([16#D83D#, 16#DE00#]), "[" & Units ([16#D83D#, 16#DE00#]) & "]", "a pair");
      Check ("prog a" & Units ([16#D800#]) & "b", "[a" & Units ([16#D800#]) & "b]", "an unpaired high surrogate");
      Check ("prog " & Units ([16#DC00#]), "[" & Units ([16#DC00#]) & "]", "an unpaired low surrogate");
      Check ("prog " & Units ([16#D800#, 16#D800#]), "[" & Units ([16#D800#, 16#D800#]) & "]", "two high surrogates");
   end Test_Units_Kept;

   procedure Test_No_Expansion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.85
      --@covers llr_8_parse.86
      pragma Unreferenced (T);
   begin
      Check ("prog *.txt", "[*.txt]", "a star");
      Check ("prog " & Quote & "*.txt" & Quote, "[*.txt]", "a star in a zone");
      Check ("prog nomatch*.zz", "[nomatch*.zz]", "a star with no match");
      Check ("prog a?c", "[a?c]", "a question mark");
      Check ("prog '*.txt'", "[*.txt]", "the outer apostrophes go, the star is not expanded");
      Check ("prog 'a b'", "['a][b']", "an apostrophe is not a quote");
   end Test_No_Expansion;

   procedure Test_Outer_Apostrophes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.86
      pragma Unreferenced (T);
   begin
      --  The pair goes when the argument, once the quotes are processed, has at
      --  least two units and starts and ends with an apostrophe.
      Check ("prog 'x'", "[x]", "a pair around a unit");
      Check ("prog ''", "[]", "two apostrophes give an empty argument");
      Check ("prog '", "[']", "one apostrophe is kept");
      Check ("prog 'a", "['a]", "a first apostrophe alone is kept");
      Check ("prog a'", "[a']", "a last apostrophe alone is kept");
      Check ("prog O'Brien", "[O'Brien]", "an apostrophe inside is kept");
      Check ("prog '''", "[']", "one pair goes, the apostrophe inside stays");
      Check ("prog ''''", "['']", "one pair goes, two stay");
      Check ("prog ''a'", "['a]", "the pair goes from the first and the last");
      Check ("prog 'a''", "[a']", "the pair goes, an apostrophe stays at the end");
      Check ("prog 'a'b'", "[a'b]", "an apostrophe in the middle stays");
      --  The apostrophes do not group: the split happens first.
      Check ("prog 'a b'", "['a][b']", "no pair around a space");
      Check ("prog 'a' 'b'", "[a][b]", "a pair in each argument");
      Check ("prog 'a' b 'c'", "[a][b][c]", "a pair in the first and the last");
      Check ("prog x '' y", "[x][][y]", "an empty argument between two");
      Check ("prog '*.txt'", "[*.txt]", "a wildcard is not expanded");
      --  The condition is on the argument after the double quotes.
      Check ("prog " & Quote & "'x'" & Quote, "[x]", "a zone around the pair");
      Check ("prog '" & Quote & "a b" & Quote & "'", "[a b]", "a zone inside the pair");
      Check ("prog " & Quote & "'a b'" & Quote, "[a b]", "a pair around a space in a zone");
      Check ("prog " & Quote & "''" & Quote, "[]", "a zone around two apostrophes");
      Check ("prog " & Quote & "'a'", "[a]", "an unclosed zone ends the argument");
      --  The units before the last apostrophe decide nothing, the last unit does.
      Check ("prog 'a" & Slash, "['a" & Slash & "]", "a backslash ends the argument");
      Check ("prog 'a" & Slash & Slash & "'", "[a" & Slash & Slash & "]", "backslashes inside the pair");
      Check ("prog 'a" & Slash & Quote & "b'", "[a" & Quote & "b]", "a literal quote inside the pair");
      Check ("prog 'a" & Slash & "'", "[a" & Slash & "]", "a backslash before the last apostrophe");
      Check ("prog '" & Units ([16#D800#]) & "'", "[" & Units ([16#D800#]) & "]", "a surrogate inside the pair");
   end Test_Outer_Apostrophes;

   procedure Test_Measured_Vectors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.77
      --@covers llr_8_parse.78
      --@covers llr_8_parse.79
      --@covers llr_8_parse.80
      --@covers llr_8_parse.81
      --@covers llr_8_parse.82
      --@covers llr_8_parse.83
      --@covers llr_8_parse.84
      --@covers llr_8_parse.85
      --@covers llr_8_parse.86
      pragma Unreferenced (T);
      Pair    : constant Wide_String := Units ([16#D83D#, 16#DE00#]);
      Program : constant Wide_String := Quote & "C:\aclida-ci\u3w-probe\pro be" & Quote;
   begin
      --  The ADA column of win-probe/results.txt, vector by vector; the vectors
      --  12 to 14 follow the decisions A-U3w-2 and A-U3w-8 (wildcards and
      --  apostrophes).
      Check ("probe " & Quote & "a b" & Quote & Quote & "c d" & Quote, "[a bc d]", "vector 1");
      Check ("probe a" & Quote & "b" & Quote & Quote & " c d", "[ab c d]", "vector 2");
      Check ("probe " & Quote & Quote & Quote & Quote, "[]", "vector 3");
      Check ("probe " & Quote & Quote & " x", "[][x]", "vector 4");
      Check ("probe " & Quote & Quote, "[]", "vector 5");
      Check ("probe a" & Slash & Slash & Slash & Quote & "b c", "[a" & Slash & Quote & "b][c]", "vector 6");
      Check ("probe a" & Slash & Slash & Quote & "b c" & Quote, "[a" & Slash & "b c]", "vector 7");
      Check ("probe " & Quote & "a" & Slash & Slash & Quote & " b", "[a" & Slash & "][b]", "vector 8");
      Check ("probe a" & Slash & "b" & Slash & Slash & "c", "[a" & Slash & "b" & Slash & Slash & "c]", "vector 9");
      Check ("probe " & Quote & "abc d", "[abc d]", "vector 10");
      Check ("probe  x" & Tab, "[x]", "vector 11");
      Check ("probe *.txt", "[*.txt]", "vector 12");
      Check ("probe " & Quote & "*.txt" & Quote, "[*.txt]", "vector 13");
      Check ("probe '*.txt'", "[*.txt]", "vector 14");
      Check ("probe nomatch*.zz", "[nomatch*.zz]", "vector 15");
      Check ("probe a" & Units ([16#D800#]) & "b", "[a" & Units ([16#D800#]) & "b]", "vector 16");
      Check ("probe " & Units ([16#DC00#]), "[" & Units ([16#DC00#]) & "]", "vector 17");
      Check ("probe " & Pair, "[" & Pair & "]", "vector 18");
      Check (Program & " x", "[x]", "vector 19");
      Check ("probe " & Units ([16#E9#]), "[" & Units ([16#E9#]) & "]", "vector 20");
   end Test_Measured_Vectors;

   procedure Test_Passes_Agree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.87
      pragma Unreferenced (T);
      Line : constant Wide_String :=
        "prog  a " & Quote & "b c" & Quote & Quote & "d" & Quote & "  " & Slash & Slash & Slash & Quote & " e ";
   begin
      Assert (Program_End (Line) = 4, "the program name");
      Assert (Argument_Count (Line) = 4, "the arguments are measured");
      --  The units of the arguments: a, b cd, backslash and quote, e (one,
      --  four, two, one).
      Assert (Total_Units (Line) = 8, "the units are measured");
      Assert (Render (Line) = "[a][b cd][" & Slash & Quote & "][e]", "the fill has the measured sizes");
      Assert (Total_Units ("") = 0 and then Argument_Count ("") = 0, "the empty line has no argument");
      Assert (Total_Units ("prog") = 0 and then Argument_Count ("prog") = 0, "the program name alone has none");
   end Test_Passes_Agree;

   procedure Test_Trimmed_Neighbours (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.86
      --@covers llr_8_parse.87
      pragma Unreferenced (T);
      Line    : constant Wide_String := "prog 'a' ''";
      Buffer  : Wide_String (1 .. Total_Units (Line));
      Starts  : Natural_Array (1 .. Argument_Count (Line));
      Lengths : Natural_Array (1 .. Argument_Count (Line));
   begin
      --  The buffer holds the raw units of both arguments, their apostrophes
      --  included; each entry drops its outer pair, the second one to nothing.
      Assert (Buffer'Length = 5, "the units are measured, the four apostrophes included");
      Assert (Starts'Length = 2, "two arguments are measured");
      Split (Line, Buffer, Starts, Lengths);
      Assert (Buffer = "'a'''", "the buffer keeps the apostrophes back to back");
      Assert (Starts = [1, 4], "each argument starts after its first apostrophe");
      Assert (Lengths = [1, 0], "each argument is two units shorter, the second one empty");
      Assert (Buffer (Starts (1) + 1 .. Starts (1) + Lengths (1)) = "a", "the first argument");
   end Test_Trimmed_Neighbours;

   procedure Test_Bounds_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: executable meaning of the predicates Is_Bounded, Fits, Within (proved by Split's postcondition)
      --  The executable meaning of the predicates that read the slices of the
      --  split (one start and one length per argument). Their proof is the
      --  postcondition of Split, carried by the proof and not by this test.
      pragma Unreferenced (T);
      function Is_Bounded (Starts, Lengths : Natural_Array; Limit : Natural) return Boolean
      renames Aclida.OS_Ingress_Bounds.Is_Bounded;
      function Fits (Starts, Lengths : Natural_Array; Count : Natural) return Boolean
      renames Aclida.OS_Ingress_Bounds.Fits;
      function Within (Starts, Lengths : Natural_Array; Count : Natural; Limit : Natural) return Boolean
      renames Aclida.OS_Ingress_Bounds.Within;
      Good_Starts  : constant Natural_Array := [0, 2];
      Good_Lengths : constant Natural_Array := [2, 1];
      One          : constant Natural_Array := [1 => 0];
      Short        : constant Natural_Array := [1 => 0];
      Late         : constant Natural_Array (2 .. 3) := [0, 2];
      Empty        : constant Natural_Array (1 .. 0) := [];
   begin
      --  Is_Bounded: every argument lies in the units, one clause broken at a time.
      Assert (Is_Bounded (Good_Starts, Good_Lengths, 3), "arguments within the units");
      Assert (Is_Bounded (Empty, Empty, 0), "no argument is within");
      Assert (not Is_Bounded (Good_Starts, Short, 3), "an argument with no length");
      Assert (not Is_Bounded (One, [1 => 5], 3), "a length beyond the units");
      Assert (not Is_Bounded ([1 => 3], [1 => 1], 3), "a start with its length beyond the units");
      --  Fits: the first Count entries exist, one clause broken at a time.
      Assert (Fits (Good_Starts, Good_Lengths, 2), "the entries exist");
      Assert (not Fits (Late, Good_Lengths, 1), "the first table is not one-based");
      Assert (not Fits (Good_Starts, Late, 1), "the second table is not one-based");
      Assert (not Fits (Good_Starts, Good_Lengths, 3), "more entries than the first table has");
      Assert (not Fits (Good_Starts, Short, 2), "more entries than the second table has");
      --  Within: the first Count arguments lie in the first Limit units.
      Assert (Within (Good_Starts, Good_Lengths, 2, 3), "the two arguments are within");
      Assert (Within (Good_Starts, Good_Lengths, 0, 0), "no argument is within");
      Assert (not Within (Good_Starts, Good_Lengths, 2, 2), "the last argument ends beyond the limit");
      Assert (not Within ([1 => 3], [1 => 1], 1, 3), "a start with its length beyond the limit");
      Assert (not Within ([1 => 0], [1 => 4], 1, 3), "a length beyond the limit");
   end Test_Bounds_Predicates;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Splitting_Test_Case));
      return Result;
   end Suite;

end Aclida.OS_Ingress_Splitting_Tests;
