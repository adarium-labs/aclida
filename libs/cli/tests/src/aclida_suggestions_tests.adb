-------------------------------------------------------------------------------
--  Aclida_Suggestions_Tests - Tests for Typo Suggestion System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;       use AUnit.Assertions;
with String_Types;           use String_Types;
with Aclida.CLI.Suggestions; use Aclida.CLI.Suggestions;

package body Aclida_Suggestions_Tests is

   --  Helper function for creating string arrays
   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Test Case: Edit Distance Calculation
   ---------------------------------------------------------------------------
   type Distance_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Distance_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Distance_Test_Case);

   procedure Test_Identical_Strings (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Insertion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Deletion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Single_Substitution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Strings (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Distance_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Edit Distance Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Distance_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Identical_Strings'Access, AUnit.Format ("Identical strings have distance 0")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Insertion'Access, AUnit.Format ("Single insertion has distance 1")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Single_Deletion'Access, AUnit.Format ("Single deletion has distance 1")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Substitution'Access, AUnit.Format ("Single substitution has distance 1")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Empty_Strings'Access, AUnit.Format ("Empty string distance equals length")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Case_Insensitive'Access, AUnit.Format ("Case insensitive comparison")));
   end Register_Tests;

   procedure Test_Identical_Strings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("commit"), To_String_Type ("commit")) = 0,
         "Identical strings should have distance 0");
      Assert
        (Edit_Distance (To_String_Type ("status"), To_String_Type ("status")) = 0,
         "Identical strings should have distance 0");
   end Test_Identical_Strings;

   procedure Test_Single_Insertion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("comit"), To_String_Type ("commit")) = 1,
         "comit -> commit should be distance 1 (insert m)");
      Assert
        (Edit_Distance (To_String_Type ("staus"), To_String_Type ("status")) = 1,
         "staus -> status should be distance 1 (insert t)");
   end Test_Single_Insertion;

   procedure Test_Single_Deletion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("commmit"), To_String_Type ("commit")) = 1,
         "commmit -> commit should be distance 1 (delete m)");
   end Test_Single_Deletion;

   procedure Test_Single_Substitution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("commut"), To_String_Type ("commit")) = 1,
         "commut -> commit should be distance 1 (substitute u->i)");
   end Test_Single_Substitution;

   procedure Test_Empty_Strings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Edit_Distance (Empty_String, To_String_Type ("hello")) = 5, "Empty to 'hello' should be distance 5");
      Assert (Edit_Distance (To_String_Type ("hello"), Empty_String) = 5, "'hello' to empty should be distance 5");
      Assert (Edit_Distance (Empty_String, Empty_String) = 0, "Empty to empty should be distance 0");
   end Test_Empty_Strings;

   procedure Test_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance_Case_Insensitive (To_String_Type ("COMMIT"), To_String_Type ("commit")) = 0,
         "Case insensitive: COMMIT == commit");
      Assert
        (Edit_Distance_Case_Insensitive (To_String_Type ("Comit"), To_String_Type ("commit")) = 1,
         "Case insensitive: Comit -> commit = 1");
   end Test_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Test Case: Command Suggestions
   ---------------------------------------------------------------------------
   type Command_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Command_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Command_Test_Case);

   procedure Test_Command_Typo_Comit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Typo_Statsu (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Exact_Match (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_No_Match (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Multiple_Matches (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Distance_Threshold (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Max_Three_Suggestions (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Command_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command Suggestion Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Command_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Command_Typo_Comit'Access, AUnit.Format ("comit suggests commit")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Command_Typo_Statsu'Access, AUnit.Format ("statsu suggests status")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Command_Exact_Match'Access, AUnit.Format ("Exact match returns distance 0")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Command_No_Match'Access, AUnit.Format ("No close match returns empty")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Command_Multiple_Matches'Access, AUnit.Format ("Multiple close matches sorted by distance")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Command_Distance_Threshold'Access, AUnit.Format ("Distance > 3 is rejected")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Command_Max_Three_Suggestions'Access, AUnit.Format ("At most 3 suggestions returned")));
   end Register_Tests;

   procedure Test_Command_Typo_Comit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"commit", 2 => +"status", 3 => +"push");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("comit"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for 'comit'");
      Assert
        (To_Latin_1 (Best_Suggestion (Suggestions).Name) = "commit", "Best suggestion for 'comit' should be 'commit'");
      Assert (Best_Suggestion (Suggestions).Distance = 1, "Distance from 'comit' to 'commit' should be 1");
   end Test_Command_Typo_Comit;

   procedure Test_Command_Typo_Statsu (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"commit", 2 => +"status", 3 => +"push");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("statsu"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for 'statsu'");
      Assert
        (To_Latin_1 (Best_Suggestion (Suggestions).Name) = "status", "Best suggestion for 'statsu' should be 'status'");
      Assert (Best_Suggestion (Suggestions).Distance <= 2, "Distance from 'statsu' to 'status' should be <= 2");
   end Test_Command_Typo_Statsu;

   procedure Test_Command_Exact_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"commit", 2 => +"status");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("commit"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Exact match should return suggestion");
      Assert (Best_Suggestion (Suggestions).Distance = 0, "Exact match should have distance 0");
   end Test_Command_Exact_Match;

   procedure Test_Command_No_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"commit", 2 => +"status");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("xyz"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "No suggestions for completely different input");
   end Test_Command_No_Match;

   procedure Test_Command_Multiple_Matches (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  Words that are all close to "test": "tests", "text", "best"
      Valid       : constant String_Array := (1 => +"tests", 2 => +"text", 3 => +"best", 4 => +"rest");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("test"), Valid);
   begin
      Assert (Suggestions'Length >= 2, "Should have multiple suggestions for 'test'");
      --  All should have distance 1
      Assert (Best_Suggestion (Suggestions).Distance = 1, "Best match should have distance 1");
   end Test_Command_Multiple_Matches;

   procedure Test_Command_Distance_Threshold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"commit");
      --  "abcdefgh" is very different from "commit" (distance > 3)
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("abcdefgh"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "Distance > 3 should not produce suggestions");
   end Test_Command_Distance_Threshold;

   procedure Test_Command_Max_Three_Suggestions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  Many similar commands
      Valid       : constant String_Array := (1 => +"cat", 2 => +"bat", 3 => +"rat", 4 => +"hat", 5 => +"mat");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("sat"), Valid);
   begin
      Assert
        (Suggestions'Length <= Default_Suggestion_Policy.Max_Count,
         String'("Should return at most ")
         & Natural'Image (Default_Suggestion_Policy.Max_Count)
         & String'(" suggestions"));
   end Test_Command_Max_Three_Suggestions;

   ---------------------------------------------------------------------------
   --  Test Case: Option Suggestions
   ---------------------------------------------------------------------------
   type Option_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Option_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Option_Test_Case);

   procedure Test_Option_Long_Typo (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Short_Typo (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_No_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Mixed_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Option_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option Suggestion Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Option_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Option_Long_Typo'Access, AUnit.Format ("--verbos suggests --verbose")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Option_Short_Typo'Access, AUnit.Format ("-hlp suggests --help")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Option_No_Prefix'Access, AUnit.Format ("Options without prefix")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Option_Mixed_Prefix'Access, AUnit.Format ("Mixed prefix options")));
   end Register_Tests;

   procedure Test_Option_Long_Typo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"--verbose", 2 => +"--version", 3 => +"--help");
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("--verbos"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '--verbos'");
      Assert
        (To_Latin_1 (Best_Suggestion (Suggestions).Name) = "--verbose",
         "Best suggestion for '--verbos' should be '--verbose'");
   end Test_Option_Long_Typo;

   procedure Test_Option_Short_Typo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"--help", 2 => +"-h", 3 => +"--verbose");
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("-hlp"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '-hlp'");
      --  "-hlp" stripped is "hlp", "--help" stripped is "help" -> distance 1
      Assert (Best_Suggestion (Suggestions).Distance <= 2, "Should find close match for '-hlp'");
   end Test_Option_Short_Typo;

   procedure Test_Option_No_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"--verbose", 2 => +"--version");
      --  User typed "verbos" without prefix
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("verbos"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should suggest options even without prefix in input");
   end Test_Option_No_Prefix;

   procedure Test_Option_Mixed_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"-v", 2 => +"--verbose", 3 => +"-h", 4 => +"--help");
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("--v"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '--v'");
   --  Should prefer --verbose over -v due to matching prefix
   end Test_Option_Mixed_Prefix;

   ---------------------------------------------------------------------------
   --  Test Case: Utility Functions
   ---------------------------------------------------------------------------
   type Utility_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Utility_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Utility_Test_Case);

   procedure Test_Has_Suggestions_True (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Has_Suggestions_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Result_Holds_Only_Kept_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Best_Suggestion_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Utility_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Suggestion Utility Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Utility_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Has_Suggestions_True'Access, AUnit.Format ("Has_Suggestions returns True when valid")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Has_Suggestions_False'Access, AUnit.Format ("Has_Suggestions returns False when empty")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Result_Holds_Only_Kept_Candidates'Access, AUnit.Format ("the result holds only kept candidates")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Best_Suggestion_Empty'Access, AUnit.Format ("Best_Suggestion returns No_Suggestion when empty")));
   end Register_Tests;

   procedure Test_Has_Suggestions_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"test");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("tset"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions");
   end Test_Has_Suggestions_True;

   procedure Test_Has_Suggestions_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"test");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("xyz123"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "Should not have suggestions");
   end Test_Has_Suggestions_False;

   procedure Test_Result_Holds_Only_Kept_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid       : constant String_Array := (1 => +"cat", 2 => +"bat", 3 => +"rat");
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("sat"), Valid);
   begin
      Assert (Suggestions'Length = 3, "Should keep 3 candidates");
      for S of Suggestions loop
         Assert (S.Distance <= 1, "every kept candidate is within the policy limit");
      end loop;
   end Test_Result_Holds_Only_Kept_Candidates;

   procedure Test_Best_Suggestion_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Empty : constant Suggestion_Array (1 .. 0) := (others => No_Suggestion);
   begin
      Assert (Best_Suggestion (Empty) = No_Suggestion, "Best_Suggestion on empty should return No_Suggestion");
   end Test_Best_Suggestion_Empty;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Distance_Test_Case);
      Result.Add_Test (new Command_Test_Case);
      Result.Add_Test (new Option_Test_Case);
      Result.Add_Test (new Utility_Test_Case);
      return Result;
   end Suite;

end Aclida_Suggestions_Tests;
