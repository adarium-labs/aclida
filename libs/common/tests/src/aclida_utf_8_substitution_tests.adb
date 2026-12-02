-------------------------------------------------------------------------------
--  Aclida_UTF_8_Substitution_Tests - Unit Tests for Aclida.UTF_8.Substitution
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;          use AUnit.Assertions;
with Aclida.UTF_8;              use Aclida.UTF_8;
with Aclida.UTF_8.Substitution; use Aclida.UTF_8.Substitution;

package body Aclida_UTF_8_Substitution_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  U+FFFD as an octet list, for the expected values.
   FFFD : constant Octet_List := [16#EF#, 16#BF#, 16#BD#];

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

   --  The octets of S in hexadecimal, for failure messages.
   function Hex (S : String) return String;

   function Hex (S : String) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Result    : String (1 .. 3 * S'Length);
   begin
      for Index in S'Range loop
         declare
            Code : constant Natural := Character'Pos (S (Index));
            At_C : constant Positive := 3 * (Index - S'First) + 1;
         begin
            Result (At_C) := Digits_Of (Code / 16 + 1);
            Result (At_C + 1) := Digits_Of (Code mod 16 + 1);
            Result (At_C + 2) := ' ';
         end;
      end loop;
      return Result;
   end Hex;

   --  Asserts that To_Well_Formed (Input) is exactly Expected, with lower
   --  bound 1, well formed and at most three times as long as Input.
   procedure Check (Input : String; Expected : String; Label : String);

   procedure Check (Input : String; Expected : String; Label : String) is
      Result : constant String := To_Well_Formed (Input);
   begin
      Assert
        (Result = Expected,
         Label & ": got [" & Hex (Result) & "], expected [" & Hex (Expected) & "] for [" & Hex (Input) & "]");
      Assert (Result'First = 1, Label & ": the result starts at 1");
      Assert (Is_Well_Formed (Result), Label & ": the result is well formed");
      Assert (Result'Length <= 3 * Input'Length, Label & ": the result is at most 3 times the input");
   end Check;

   type Substitution_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Substitution_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Substitution_Test_Case);

   procedure Test_Well_Formed_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ill_Formed_Classes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Truncated_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mixed_Input (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unicode_Table_3_8 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Maximal_Subpart_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Four_Octet_Subpart_Lengths (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Substitution_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("U+FFFD substitution of maximal subparts");
   end Name;

   procedure Register_Tests (T : in out Substitution_Test_Case) is
   begin
      Register_Routine (T, Test_Well_Formed_Unchanged'Access, "Well-formed input comes back unchanged");
      Register_Routine (T, Test_Ill_Formed_Classes'Access, "Each ill-formed class gives the exact octets");
      Register_Routine (T, Test_Truncated_Sequences'Access, "A truncated sequence is one maximal subpart");
      Register_Routine (T, Test_Mixed_Input'Access, "Valid octets around a subpart are kept");
      Register_Routine (T, Test_Unicode_Table_3_8'Access, "The example of Unicode Table 3-8");
      Register_Routine (T, Test_Maximal_Subpart_Length'Access, "Maximal subpart lengths");
      Register_Routine (T, Test_Four_Octet_Subpart_Lengths'Access, "Subparts of a four-octet lead, by what follows");
   end Register_Tests;

   procedure Test_Well_Formed_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (well-formed input unchanged by Algorithm R)
      pragma Unreferenced (T);
   begin
      Check ("", "", "empty string");
      Check ("Prints the tree", "Prints the tree", "ASCII");
      Check ("é→日本", "é→日本", "non-ASCII");
      Check (Octets ([16#E2#, 16#86#, 16#92#], First => 1_000), Octets ([16#E2#, 16#86#, 16#92#]), "lower bound 1000");
   end Test_Well_Formed_Unchanged;

   procedure Test_Ill_Formed_Classes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (ill-formed octet classes replaced per maximal subpart)
      pragma Unreferenced (T);
   begin
      Check (Octets ([16#C0#, 16#80#]), Octets (FFFD & FFFD), "overlong C0 80");
      Check (Octets ([16#E0#, 16#80#, 16#80#]), Octets (FFFD & FFFD & FFFD), "overlong E0 80 80");
      Check (Octets ([16#ED#, 16#A0#, 16#80#]), Octets (FFFD & FFFD & FFFD), "surrogate ED A0 80");
      Check
        (Octets ([16#F4#, 16#90#, 16#80#, 16#80#]), Octets (FFFD & FFFD & FFFD & FFFD), "above U+10FFFF F4 90 80 80");
      Check (Octets ([16#80#]), Octets (FFFD), "lone continuation 80");
      Check (Octets ([16#FF#, 16#FE#]), Octets (FFFD & FFFD), "FF FE");
      Check (Octets ([16#C3#, 16#28#]), Octets (FFFD & [16#28#]), "C3 28");
   end Test_Ill_Formed_Classes;

   procedure Test_Truncated_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (truncated sequences: one U+FFFD per maximal subpart)
      pragma Unreferenced (T);
   begin
      Check (Octets ([16#E2#, 16#82#]), Octets (FFFD), "E2 82 at the end");
      Check (Octets ([16#E2#, 16#82#, 16#41#]), Octets (FFFD & [16#41#]), "E2 82 41");
      Check (Octets ([16#F0#, 16#9F#, 16#98#]), Octets (FFFD), "F0 9F 98 at the end");
      Check (Octets ([16#C3#]), Octets (FFFD), "C3 at the end");
   end Test_Truncated_Sequences;

   procedure Test_Mixed_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (mixed valid and ill-formed input, Algorithm R)
      pragma Unreferenced (T);
   begin
      Check (Octets ([16#61#, 16#F0#, 16#9F#, 16#98#, 16#62#]), Octets ([16#61#] & FFFD & [16#62#]), "a F0 9F 98 b");
      Check
        (Octets ([16#63#, 16#61#, 16#66#, 16#E9#, 16#2E#, 16#74#, 16#78#, 16#74#]),
         Octets ([16#63#, 16#61#, 16#66#] & FFFD & [16#2E#, 16#74#, 16#78#, 16#74#]),
         "caf E9 .txt");
      Check ("é" & Octets ([16#80#]) & "→", "é" & Octets (FFFD) & "→", "continuation between two sequences");
   end Test_Mixed_Input;

   procedure Test_Unicode_Table_3_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (Unicode Table 3-8 example U+FFFD counts)
      pragma Unreferenced (T);
   begin
      Check
        (Octets
           ([16#61#, 16#F1#, 16#80#, 16#80#, 16#E1#, 16#80#, 16#C2#, 16#62#, 16#80#, 16#63#, 16#80#, 16#BF#, 16#64#]),
         Octets ([16#61#] & FFFD & FFFD & FFFD & [16#62#] & FFFD & [16#63#] & FFFD & FFFD & [16#64#]),
         "Table 3-8");
   end Test_Unicode_Table_3_8;

   procedure Test_Maximal_Subpart_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (maximal subpart length bound of Algorithm R)
      pragma Unreferenced (T);
      Table : constant String :=
        Octets
          ([16#61#, 16#F1#, 16#80#, 16#80#, 16#E1#, 16#80#, 16#C2#, 16#62#, 16#80#, 16#63#, 16#80#, 16#BF#, 16#64#]);
   begin
      Assert (Maximal_Subpart_Length (Table, 1) = 3, "F1 80 80 before E1 is one subpart of 3 octets");
      Assert (Maximal_Subpart_Length (Table, 4) = 2, "E1 80 before C2 is one subpart of 2 octets");
      Assert (Maximal_Subpart_Length (Table, 6) = 1, "C2 before 62 is one subpart of 1 octet");
      Assert (Maximal_Subpart_Length (Table, 10) = 1, "a lone 80 is one subpart of 1 octet");
      Assert (Maximal_Subpart_Length (Octets ([16#ED#, 16#A0#, 16#80#]), 0) = 1, "ED then A0 is not a prefix");
      Assert (Maximal_Subpart_Length (Octets ([16#F4#, 16#90#]), 0) = 1, "F4 then 90 is not a prefix");
   end Test_Maximal_Subpart_Length;

   procedure Test_Four_Octet_Subpart_Lengths (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (subpart of a four-octet lead: 3, 2 or 2 octets)
      pragma Unreferenced (T);
   begin
      Check (Octets ([16#F0#, 16#90#, 16#80#, 16#41#]), Octets (FFFD & [16#41#]), "F0 90 80 is one subpart of 3");
      Check (Octets ([16#F0#, 16#90#, 16#80#]), Octets (FFFD), "F0 90 80 at the end is one subpart of 3");
      Check (Octets ([16#F0#, 16#90#]), Octets (FFFD), "F0 90 at the end is one subpart of 2");
      Check (Octets ([16#F0#, 16#90#, 16#C0#]), Octets (FFFD & FFFD), "F0 90 C0 is a subpart of 2, then C0");
      Assert
        (Maximal_Subpart_Length (Octets ([16#F0#, 16#90#, 16#80#, 16#41#]), 0) = 3,
         "F0 90 80 41: the subpart is 3 octets");
      Assert
        (Maximal_Subpart_Length (Octets ([16#F0#, 16#90#, 16#C0#]), 0) = 2,
         "F0 90 C0: the subpart is 2 octets");
   end Test_Four_Octet_Subpart_Lengths;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Substitution_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF_8_Substitution_Tests;
