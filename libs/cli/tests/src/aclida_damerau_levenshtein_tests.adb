-------------------------------------------------------------------------------
--  Aclida_Damerau_Levenshtein_Tests - Tests for the bounded edit distance
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;               use AUnit.Assertions;
with Aclida.CLI.Damerau_Levenshtein; use Aclida.CLI.Damerau_Levenshtein;

package body Aclida_Damerau_Levenshtein_Tests is

   Max_Length : constant Natural := Max_Text_Length;

   ---------------------------------------------------------------------------
   --  Test Case: Known distances
   ---------------------------------------------------------------------------
   type Known_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Known_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Known_Test_Case);

   procedure Test_Empty_Operands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Equal_Operands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Edits (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Classic_Pairs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Adjacent_Transposition (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transposition_Is_Not_Repeated (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Code_Points_Not_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Known_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Damerau-Levenshtein Known Distance Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Known_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Empty_Operands'Access, AUnit.Format ("Empty operand equals other length")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Equal_Operands'Access, AUnit.Format ("Equal operands have distance 0")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Edits'Access, AUnit.Format ("One insert, delete or substitute is 1")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Classic_Pairs'Access, AUnit.Format ("Classic pairs match the crate")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Adjacent_Transposition'Access, AUnit.Format ("Adjacent transposition costs 1")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transposition_Is_Not_Repeated'Access,
          AUnit.Format ("Optimal string alignment never re-edits a substring")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Code_Points_Not_Bytes'Access, AUnit.Format ("Distance counts code points, not bytes")));
   end Register_Tests;

   procedure Test_Empty_Operands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Empty : constant Wide_Wide_String := "";
   begin
      Assert (Optimal_String_Alignment (Empty, Empty) = 0, "empty vs empty must be 0");
      Assert (Optimal_String_Alignment (Empty, "abc") = 3, "empty vs abc must be 3");
      Assert (Optimal_String_Alignment ("abc", Empty) = 3, "abc vs empty must be 3");
   end Test_Empty_Operands;

   procedure Test_Equal_Operands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
   begin
      Assert (Optimal_String_Alignment ("commit", "commit") = 0, "equal strings must be 0");
      Assert (Optimal_String_Alignment ("x", "x") = 0, "equal single characters must be 0");
   end Test_Equal_Operands;

   procedure Test_Single_Edits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
   begin
      Assert (Optimal_String_Alignment ("comit", "commit") = 1, "insert m");
      Assert (Optimal_String_Alignment ("commmit", "commit") = 1, "delete m");
      Assert (Optimal_String_Alignment ("commut", "commit") = 1, "substitute u for i");
   end Test_Single_Edits;

   procedure Test_Classic_Pairs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
   begin
      Assert (Optimal_String_Alignment ("kitten", "sitting") = 3, "kitten -> sitting");
      Assert (Optimal_String_Alignment ("flaw", "lawn") = 2, "flaw -> lawn");
      --  Optimal string alignment, not unrestricted Damerau: "ca" -> "abc" is 3.
      Assert (Optimal_String_Alignment ("ca", "abc") = 3, "ca -> abc is 3 under OSA");
   end Test_Classic_Pairs;

   procedure Test_Adjacent_Transposition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
   begin
      Assert (Optimal_String_Alignment ("ab", "ba") = 1, "ab -> ba is one transposition");
      Assert (Optimal_String_Alignment ("comimt", "commit") = 1, "comimt -> commit is one transposition");
      Assert (Optimal_String_Alignment ("statsu", "status") = 1, "statsu -> status is one transposition");
   end Test_Adjacent_Transposition;

   procedure Test_Transposition_Is_Not_Repeated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
   begin
      --  Two transpositions cost 2, the same as two substitutions.
      Assert (Optimal_String_Alignment ("abcd", "badc") = 2, "two adjacent swaps must cost 2");
   end Test_Transposition_Is_Not_Repeated;

   procedure Test_Code_Points_Not_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      E_Acute     : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      Cafe_Accent : constant Wide_Wide_String := "caf" & E_Acute;
   begin
      Assert (Optimal_String_Alignment (Cafe_Accent, "cafe") = 1, "cafe with accent vs cafe is one substitution");
      Assert (Optimal_String_Alignment (Cafe_Accent, Cafe_Accent) = 0, "a non-ASCII string equals itself");
   end Test_Code_Points_Not_Bytes;

   ---------------------------------------------------------------------------
   --  Test Case: Bounds
   ---------------------------------------------------------------------------
   type Bounds_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Bounds_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Bounds_Test_Case);

   procedure Test_Slice_Ending_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Maximum_Length_Equal (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Maximum_Length_Disjoint (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Maximum_Length_One_Edit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Bounds_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Damerau-Levenshtein Bounds Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Bounds_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Slice_Ending_At_Positive_Last'Access, AUnit.Format ("Index range ending at Positive'Last is safe")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Maximum_Length_Equal'Access, AUnit.Format ("Maximum-length equal strings have distance 0")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Maximum_Length_Disjoint'Access,
          AUnit.Format ("Maximum-length disjoint strings have distance = length")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Maximum_Length_One_Edit'Access, AUnit.Format ("Maximum-length strings one edit apart have distance 1")));
   end Register_Tests;

   procedure Test_Slice_Ending_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Tail  : constant Wide_Wide_String (Positive'Last - 2 .. Positive'Last) := "abc";
      Other : constant Wide_Wide_String (1 .. 3) := "abd";
   begin
      Assert (Optimal_String_Alignment (Tail, Tail) = 0, "a slice ending at Positive'Last equals itself");
      Assert (Optimal_String_Alignment (Tail, Other) = 1, "the slice is compared by position, not index");
      Assert (Optimal_String_Alignment (Other, Tail) = 1, "the comparison is symmetric");
   end Test_Slice_Ending_At_Positive_Last;

   procedure Test_Maximum_Length_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Long : constant Wide_Wide_String (1 .. Max_Length) := [others => 'a'];
   begin
      Assert (Optimal_String_Alignment (Long, Long) = 0, "maximum-length equal strings must be 0");
   end Test_Maximum_Length_Equal;

   procedure Test_Maximum_Length_Disjoint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      A : constant Wide_Wide_String (1 .. Max_Length) := [others => 'a'];
      B : constant Wide_Wide_String (1 .. Max_Length) := [others => 'b'];
   begin
      Assert (Optimal_String_Alignment (A, B) = Max_Length, "disjoint maximum-length strings: distance = length");
      Assert (Optimal_String_Alignment (A, "") = Max_Length, "maximum-length against empty: distance = length");
   end Test_Maximum_Length_Disjoint;

   procedure Test_Maximum_Length_One_Edit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Long     : constant Wide_Wide_String (1 .. Max_Length) := [others => 'a'];
      One_Edit : Wide_Wide_String (1 .. Max_Length) := [others => 'a'];
   begin
      One_Edit (Max_Length) := 'b';
      Assert (Optimal_String_Alignment (Long, One_Edit) = 1, "one substitution at maximum length must be 1");
   end Test_Maximum_Length_One_Edit;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Known_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Bounds_Test_Case));
      return Result;
   end Suite;

end Aclida_Damerau_Levenshtein_Tests;
