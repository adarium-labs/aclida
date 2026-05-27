-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System for CLI Commands/Options
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Provides "did-you-mean" suggestions for misspelled commands and options.
--
--  @description
--  This package implements typo correction suggestions using Levenshtein
--  edit distance. When a user enters an unknown command or option, this
--  module finds close matches from the valid set and suggests corrections.
--
--  Per FUNC-VAL-004, suggestions are returned for matches with Levenshtein @relation(FUNC-VAL-004)
--  distance <= 3, with up to 3 closest matches returned.
--
--  Requirements Coverage:
--    - FUNC-VAL-004: Typo correction using Levenshtein distance (distance <= 3) @relation(FUNC-VAL-004)
--
--  Usage example:
--    Valid_Commands : constant String_Array := ("commit", "status", "push");
--    Suggestions : constant Suggestion_Array :=
--      Suggest_Command ("comit", Valid_Commands);
--    --  Returns: (("commit", 1), ...)

with String_Types; use String_Types;
with Aclida.Defaults.Errors;

package Aclida.CLI.Suggestions is

   --  Maximum edit distance for a suggestion to be considered relevant
   Max_Distance : constant Natural :=
     Aclida.Defaults.Errors.Default_Max_Levenshtein_Distance;

   --  Maximum number of suggestions to return
   Max_Suggestions : constant Natural :=
     Aclida.Defaults.Errors.Default_Max_Suggestions;

   --  Maximum string length supported for distance calculation
   Max_String_Length : constant Positive :=
     Aclida.Defaults.Errors.Default_Max_String_Length;

   ---------------------------------------------------------------------------
   --  Types
   ---------------------------------------------------------------------------

   --  A single suggestion with its computed distance
   type Suggestion is record
      Name     : String_Type := Empty_String;
      Distance : Natural := Natural'Last;
   end record;

   --  Array of suggestions, sorted by distance (closest first)
   type Suggestion_Array is array (Positive range <>) of Suggestion;

   --  Array of valid names to match against
   type String_Array is array (Positive range <>) of String_Type;

   --  Empty suggestion constant
   No_Suggestion : constant Suggestion :=
     (Name => Empty_String, Distance => Natural'Last);

   ---------------------------------------------------------------------------
   --  Core Functions
   ---------------------------------------------------------------------------

   --  Calculate Levenshtein edit distance between two strings.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance (0 = identical, higher = more different)
   function Edit_Distance (Left, Right : String_Type) return Natural;

   --  Calculate edit distance with case-insensitive comparison.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance using lowercase comparison
   function Edit_Distance_Case_Insensitive
     (Left, Right : String_Type) return Natural;

   ---------------------------------------------------------------------------
   --  Command Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled command.
   --  @param Input The misspelled command entered by user
   --  @param Valid_Commands Array of valid command names
   --  @return Array of up to Max_Suggestions closest matches with distance <= Max_Distance
   function Suggest_Command
     (Input : String_Type; Valid_Commands : String_Array)
      return Suggestion_Array;

   ---------------------------------------------------------------------------
   --  Option Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled option.
   --  Handles both short (-v) and long (--verbose) option formats.
   --  @param Input The misspelled option entered by user
   --  @param Valid_Options Array of valid option names (with prefixes)
   --  @return Array of up to Max_Suggestions closest matches with distance <= Max_Distance
   function Suggest_Option
     (Input : String_Type; Valid_Options : String_Array)
      return Suggestion_Array;

   ---------------------------------------------------------------------------
   --  Utility Functions
   ---------------------------------------------------------------------------

   --  Check if any suggestions were found.
   --  @param Suggestions Array of suggestions to check
   --  @return True if at least one valid suggestion exists
   function Has_Suggestions (Suggestions : Suggestion_Array) return Boolean;

   --  Get the count of valid suggestions in an array.
   --  @param Suggestions Array of suggestions to count
   --  @return Number of suggestions with distance <= Max_Distance
   function Suggestion_Count (Suggestions : Suggestion_Array) return Natural;

   --  Get the best (closest) suggestion if available.
   --  @param Suggestions Array of suggestions
   --  @return Best suggestion or No_Suggestion if none found
   function Best_Suggestion (Suggestions : Suggestion_Array) return Suggestion;

end Aclida.CLI.Suggestions;
