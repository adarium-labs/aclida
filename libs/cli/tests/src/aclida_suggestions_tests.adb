-------------------------------------------------------------------------------
--  Aclida_Suggestions_Tests - Tests for Typo Suggestion System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8.Substitution;
with AUnit.Assertions;       use AUnit.Assertions;
with String_Types;           use String_Types;
with Aclida.CLI.Suggestions; use Aclida.CLI.Suggestions;
with Aclida.CLI.Damerau_Levenshtein;

package body Aclida_Suggestions_Tests is

   --  Helper function for creating string arrays
   function "+" (S : String) return String_Type renames To_String_Type;

   --  The UTF-8 text of a String_Type (ill-formed octets become U+FFFD).
   function Utf8 (Text : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Text)));

   --  The test data are String_Type texts; the suggestion API takes UTF-8 text
   --  and a vector.  These adapters convert at the call (test-only).
   type String_Array is array (Positive range <>) of String_Type;

   function Candidates (Items : String_Array) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector (Aclida.Containers.String_Vectors.Capacity_Range (Items'Length));
   begin
      for I in Items'Range loop
         Aclida.Containers.String_Vectors.Append (Result, Utf8 (Items (I)));
      end loop;
      return Result;
   end Candidates;

   function Suggest_Command
     (Input : String_Type; Valid_Commands : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
      return Suggestion_Array
   is (Aclida.CLI.Suggestions.Suggest_Command (Utf8 (Input), Candidates (Valid_Commands), Policy));

   function Suggest_Option
     (Input : String_Type; Valid_Options : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
      return Suggestion_Array
   is (Aclida.CLI.Suggestions.Suggest_Option (Utf8 (Input), Candidates (Valid_Options), Policy));

   function Edit_Distance (Left, Right : String_Type) return Natural
   is (Aclida.CLI.Suggestions.Edit_Distance (Utf8 (Left), Utf8 (Right)));

   function Edit_Distance_Case_Insensitive (Left, Right : String_Type) return Natural
   is (Aclida.CLI.Suggestions.Edit_Distance_Case_Insensitive (Utf8 (Left), Utf8 (Right)));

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
   procedure Test_Case_Insensitive_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);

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
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Case_Insensitive_Non_ASCII'Access, AUnit.Format ("Case insensitive comparison, non-ASCII")));
   end Register_Tests;

   procedure Test_Identical_Strings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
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
      --@covers llr_9_val.5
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
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("commmit"), To_String_Type ("commit")) = 1,
         "commmit -> commit should be distance 1 (delete m)");
   end Test_Single_Deletion;

   procedure Test_Single_Substitution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance (To_String_Type ("commut"), To_String_Type ("commit")) = 1,
         "commut -> commit should be distance 1 (substitute u->i)");
   end Test_Single_Substitution;

   procedure Test_Empty_Strings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      Assert (Edit_Distance (Empty_String, To_String_Type ("hello")) = 5, "Empty to 'hello' should be distance 5");
      Assert (Edit_Distance (To_String_Type ("hello"), Empty_String) = 5, "'hello' to empty should be distance 5");
      Assert (Edit_Distance (Empty_String, Empty_String) = 0, "Empty to empty should be distance 0");
   end Test_Empty_Strings;

   procedure Test_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      Assert
        (Edit_Distance_Case_Insensitive (To_String_Type ("COMMIT"), To_String_Type ("commit")) = 0,
         "Case insensitive: COMMIT == commit");
      Assert
        (Edit_Distance_Case_Insensitive (To_String_Type ("Comit"), To_String_Type ("commit")) = 1,
         "Case insensitive: Comit -> commit = 1");
   end Test_Case_Insensitive;

   --  Simple case folding of a non-ASCII word: the capitals and the small letters of "été" are the
   --  same word for the distance, on every back end.
   procedure Test_Case_Insensitive_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      E_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      C_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#C9#);
   begin
      Assert
        (Edit_Distance_Case_Insensitive
           (From_Wide_Wide_String (Wide_Wide_String'(C_Acute & "T" & C_Acute)),
            From_Wide_Wide_String (Wide_Wide_String'(E_Acute & "t" & E_Acute)))
         = 0,
         "the capitals of a non-ASCII word are at distance 0 from its small letters");
   end Test_Case_Insensitive_Non_ASCII;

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
   procedure Test_Distance_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Threshold_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class);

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
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Distance_Counts_Code_Points'Access, AUnit.Format ("KI-046 H: edit distance counts code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Threshold_Counts_Code_Points'Access,
          AUnit.Format ("KI-046 H: suggestion threshold counts code points")));
   end Register_Tests;

   procedure Test_Command_Typo_Comit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"commit", 2 => +"status", 3 => +"push"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("comit"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for 'comit'");
      Assert (Name_Of (Best_Suggestion (Suggestions)) = "commit", "Best suggestion for 'comit' should be 'commit'");
      Assert (Distance_Of (Best_Suggestion (Suggestions)) = 1, "Distance from 'comit' to 'commit' should be 1");
   end Test_Command_Typo_Comit;

   procedure Test_Command_Typo_Statsu (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"commit", 2 => +"status", 3 => +"push"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("statsu"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for 'statsu'");
      Assert (Name_Of (Best_Suggestion (Suggestions)) = "status", "Best suggestion for 'statsu' should be 'status'");
      Assert (Distance_Of (Best_Suggestion (Suggestions)) <= 2, "Distance from 'statsu' to 'status' should be <= 2");
   end Test_Command_Typo_Statsu;

   procedure Test_Command_Exact_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"commit", 2 => +"status"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("commit"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Exact match should return suggestion");
      Assert (Distance_Of (Best_Suggestion (Suggestions)) = 0, "Exact match should have distance 0");
   end Test_Command_Exact_Match;

   procedure Test_Command_No_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"commit", 2 => +"status"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("xyz"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "No suggestions for completely different input");
   end Test_Command_No_Match;

   procedure Test_Command_Multiple_Matches (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  Words that are all close to "test": "tests", "text", "best"
      Valid       : constant String_Array := [1 => +"tests", 2 => +"text", 3 => +"best", 4 => +"rest"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("test"), Valid);
   begin
      Assert (Suggestions'Length >= 2, "Should have multiple suggestions for 'test'");
      --  All should have distance 1
      Assert (Distance_Of (Best_Suggestion (Suggestions)) = 1, "Best match should have distance 1");
   end Test_Command_Multiple_Matches;

   procedure Test_Command_Distance_Threshold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"commit"];
      --  "abcdefgh" is very different from "commit" (distance > 3)
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("abcdefgh"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "Distance > 3 should not produce suggestions");
   end Test_Command_Distance_Threshold;

   --  Fixtures: values built from UTF-8 bytes, so every back end carries the
   --  same code points.  U+00E9 is 2 bytes on standard; U+1F600 is 4 bytes
   --  on standard and 2 UTF-16 units on wide_string (KI-046 H).
   function From_Bytes (Raw : String) return String_Type is
      Decoded : constant String_Types.UTF_8_Decode_Result := String_Types.From_UTF_8 (Raw);
   begin
      Assert (String_Types.Is_Ok (Decoded), "fixture: the bytes must decode on every back end");
      return String_Types.Get_Value (Decoded);
   end From_Bytes;

   function E_Acute return String_Type
   is (From_Bytes ([Character'Val (16#C3#), Character'Val (16#A9#)]));

   function Smile return String_Type
   is (From_Bytes ([Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#98#), Character'Val (16#80#)]));

   function Repeat (Item : String_Type; Count : Natural) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Count loop
         Result := Result & Item;
      end loop;
      return Result;
   end Repeat;

   --  The distance is measured in code points, empty operands included.
   procedure Test_Distance_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      Assert (Edit_Distance (Empty_String, Repeat (E_Acute, 3)) = 3, "empty to 3 x U+00E9 must be distance 3");
      Assert (Edit_Distance (Repeat (E_Acute, 3), Empty_String) = 3, "3 x U+00E9 to empty must be distance 3");
      Assert (Edit_Distance (Empty_String, Smile) = 1, "empty to U+1F600 must be distance 1");
      Assert (Edit_Distance (E_Acute, To_String_Type ("e")) = 1, "U+00E9 to 'e' is one substitution");
      Assert (Edit_Distance (Smile, To_String_Type ("x")) = 1, "U+1F600 to 'x' is one substitution");
      Assert
        (Edit_Distance_Case_Insensitive (Empty_String, Repeat (Smile, 2)) = 2,
         "empty to 2 x U+1F600 must be distance 2 (case-insensitive)");
   end Test_Distance_Counts_Code_Points;

   --  The kept distance is a third of the input length in code points
   --  (at least 1): the same candidates are kept on every back end.
   procedure Test_Threshold_Counts_Code_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Six_E   : constant String_Type := Repeat (E_Acute, 6);
      Three_S : constant String_Type := Repeat (Smile, 3);
   begin
      --  6 code points: limit 2.  3 x U+00E9 is distance 3 away (12 bytes
      --  would allow 4 on standard): rejected.
      Assert
        (not Has_Suggestions (Suggest_Command (Six_E, [1 => Repeat (E_Acute, 3)])),
         "distance 3 from a 6 code-point command must be rejected");
      Assert
        (Has_Suggestions (Suggest_Command (Six_E, [1 => Repeat (E_Acute, 4)])),
         "distance 2 from a 6 code-point command must be kept");
      Assert
        (Distance_Of (Best_Suggestion (Suggest_Command (Six_E, [1 => Repeat (E_Acute, 4)]))) = 2,
         "the kept candidate must report distance 2");
      --  3 code points: limit 1.  U+1F600 is 2 UTF-16 units (limit 2 there).
      Assert
        (not Has_Suggestions (Suggest_Command (Three_S, [1 => Smile])),
         "distance 2 from a 3 code-point command must be rejected");
      Assert
        (Has_Suggestions (Suggest_Command (Three_S, [1 => Repeat (Smile, 2)])),
         "distance 1 from a 3 code-point command must be kept");
      --  Options: the bare name is what counts.
      Assert
        (not Has_Suggestions
               (Suggest_Option (To_String_Type ("--") & Six_E, [1 => To_String_Type ("--") & Repeat (E_Acute, 3)])),
         "distance 3 from a 6 code-point option must be rejected");
      Assert
        (Has_Suggestions
           (Suggest_Option (To_String_Type ("--") & Six_E, [1 => To_String_Type ("--") & Repeat (E_Acute, 4)])),
         "distance 2 from a 6 code-point option must be kept");
   end Test_Threshold_Counts_Code_Points;

   procedure Test_Command_Max_Three_Suggestions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5 llr_19_config.8
      pragma Unreferenced (T);
      --  Many similar commands
      Valid       : constant String_Array := [1 => +"cat", 2 => +"bat", 3 => +"rat", 4 => +"hat", 5 => +"mat"];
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
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"--verbose", 2 => +"--version", 3 => +"--help"];
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("--verbos"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '--verbos'");
      Assert
        (Name_Of (Best_Suggestion (Suggestions)) = "--verbose", "Best suggestion for '--verbos' should be '--verbose'");
   end Test_Option_Long_Typo;

   procedure Test_Option_Short_Typo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"--help", 2 => +"-h", 3 => +"--verbose"];
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("-hlp"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '-hlp'");
      --  "-hlp" stripped is "hlp", "--help" stripped is "help" -> distance 1
      Assert (Distance_Of (Best_Suggestion (Suggestions)) <= 2, "Should find close match for '-hlp'");
   end Test_Option_Short_Typo;

   procedure Test_Option_No_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"--verbose", 2 => +"--version"];
      --  User typed "verbos" without prefix
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("verbos"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should suggest options even without prefix in input");
   end Test_Option_No_Prefix;

   procedure Test_Option_Mixed_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"-v", 2 => +"--verbose", 3 => +"-h", 4 => +"--help"];
      Suggestions : constant Suggestion_Array := Suggest_Option (To_String_Type ("--v"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions for '--v'");
      --  Should prefer --verbose over -v due to matching prefix
      --  An input that is only its prefix has an empty bare name: the prefix strip leaves nothing.
      Assert
        (Suggest_Option (To_String_Type ("--"), Valid)'Length <= Suggestion_Count'Last,
         "A bare '--' is a usable input");
      Assert
        (Suggest_Option (To_String_Type ("-"), Valid)'Length <= Suggestion_Count'Last, "A bare '-' is a usable input");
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
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"test"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("tset"), Valid);
   begin
      Assert (Has_Suggestions (Suggestions), "Should have suggestions");
   end Test_Has_Suggestions_True;

   procedure Test_Has_Suggestions_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"test"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("xyz123"), Valid);
   begin
      Assert (not Has_Suggestions (Suggestions), "Should not have suggestions");
   end Test_Has_Suggestions_False;

   procedure Test_Result_Holds_Only_Kept_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid       : constant String_Array := [1 => +"cat", 2 => +"bat", 3 => +"rat"];
      Suggestions : constant Suggestion_Array := Suggest_Command (To_String_Type ("sat"), Valid);
   begin
      Assert (Suggestions'Length = 3, "Should keep 3 candidates");
      for S of Suggestions loop
         Assert (Distance_Of (S) <= 1, "every kept candidate is within the policy limit");
      end loop;
   end Test_Result_Holds_Only_Kept_Candidates;

   procedure Test_Best_Suggestion_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Empty : constant Suggestion_Array (1 .. 0) := [others => No_Suggestion];
   begin
      Assert (Best_Suggestion (Empty) = No_Suggestion, "Best_Suggestion on empty should return No_Suggestion");
   end Test_Best_Suggestion_Empty;

   ---------------------------------------------------------------------------
   --  Test Case: Length cap (llr_19_config.15)
   ---------------------------------------------------------------------------
   type Length_Cap_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Length_Cap_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Length_Cap_Test_Case);

   procedure Test_Over_Cap_Input_Gets_No_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Over_Cap_Valid_Name_Is_Not_Suggested (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  One code point more than the cap of the in-house distance.
   Over_Cap_Length : constant Positive := Aclida.CLI.Damerau_Levenshtein.Max_Text_Length + 1;

   overriding
   function Name (T : Length_Cap_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Suggestion Length Cap Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Length_Cap_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Over_Cap_Input_Gets_No_Suggestion'Access, AUnit.Format ("a 257-code-point input gets no suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Over_Cap_Valid_Name_Is_Not_Suggested'Access,
          AUnit.Format ("a 257-code-point valid name is never suggested")));
   end Register_Tests;

   procedure Test_Over_Cap_Input_Gets_No_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Long_Input : constant String_Type := To_String_Type ([1 .. Over_Cap_Length => 'a']);
      Valid      : constant String_Array := [1 => +"abc", 2 => +"status"];
   begin
      Assert (Suggest_Command (Long_Input, Valid)'Length = 0, "over-cap command input must get no suggestion");
      Assert (Suggest_Option (Long_Input, Valid)'Length = 0, "over-cap option input must get no suggestion");
      Assert (Edit_Distance (Long_Input, +"abc") = Natural'Last, "Edit_Distance over the cap must return Natural'Last");
      Assert
        (Edit_Distance_Case_Insensitive (Long_Input, +"abc") = Natural'Last,
         "case-insensitive Edit_Distance over the cap must return Natural'Last");
   end Test_Over_Cap_Input_Gets_No_Suggestion;

   procedure Test_Over_Cap_Valid_Name_Is_Not_Suggested (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.15
      pragma Unreferenced (T);
      Long_Name : constant String_Type := To_String_Type ([1 .. Over_Cap_Length => 'a']);
      Valid     : constant String_Array := [1 => Long_Name];
   begin
      Assert (Suggest_Command (+"a", Valid)'Length = 0, "an over-cap valid name must never be suggested");
      Assert (Suggest_Option (+"a", Valid)'Length = 0, "an over-cap valid option must never be suggested");
      Assert (Edit_Distance (+"a", Long_Name) = Natural'Last, "distance to an over-cap name must be Natural'Last");
   end Test_Over_Cap_Valid_Name_Is_Not_Suggested;

   ---------------------------------------------------------------------------
   --  Test Case: non-ASCII names (UTF-8 names, distances in code points)
   ---------------------------------------------------------------------------
   type UTF_8_Name_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : UTF_8_Name_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out UTF_8_Name_Test_Case);

   procedure Test_Non_ASCII_Name_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : UTF_8_Name_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Suggestion UTF-8 Name Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out UTF_8_Name_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Name_Round_Trip'Access, AUnit.Format ("a non-ASCII name is suggested as its octets")));
   end Register_Tests;

   procedure Test_Non_ASCII_Name_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  "café" (C3 A9) and "✓-check" (E2 9C 93): six and eight code points.
      Accented : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Checked  : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#) & "-check";
      Valid    : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Valid, Accented);
      Aclida.Containers.String_Vectors.Append (Valid, Checked);

      declare
         Found : constant Aclida.CLI.Suggestions.Suggestion_Array :=
           Aclida.CLI.Suggestions.Suggest_Command ("cafe", Valid);
      begin
         Assert (Found'Length = 1, "only the accented name is within one edit of 'cafe'");
         Assert (Name_Of (Found (1)) = Accented, "the suggested name keeps its octets C3 A9");
         Assert (Distance_Of (Found (1)) = 1, "é against e is one substitution in code points");
      end;

      declare
         Exact : constant Aclida.CLI.Suggestions.Suggestion_Array :=
           Aclida.CLI.Suggestions.Suggest_Command (Accented, Valid);
      begin
         Assert (Exact'Length = 1 and then Distance_Of (Exact (1)) = 0, "the exact non-ASCII name is distance 0");
         Assert (Name_Of (Exact (1)) = Accented, "the exact name comes back byte for byte");
      end;

      Assert
        (Aclida.CLI.Suggestions.Edit_Distance (Accented, "cafe") = 1,
         "Edit_Distance counts the accented letter as one code point");
   end Test_Non_ASCII_Name_Round_Trip;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Distance_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Command_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Option_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Utility_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Length_Cap_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new UTF_8_Name_Test_Case));
      return Result;
   end Suite;

end Aclida_Suggestions_Tests;
