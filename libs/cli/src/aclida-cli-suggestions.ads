-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System for CLI Commands/Options
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Provides "did-you-mean" suggestions for misspelled commands and options.
--
--  @description
--  This package implements typo correction suggestions using Levenshtein
--  edit distance. When a user enters an unknown command or option, this
--  module finds close matches from the valid set and suggests corrections.
--
--  Per FUNC-VAL-004, suggestions are returned for matches with Levenshtein
--  distance <= 3, with up to 3 closest matches returned.
--
--  Requirements Coverage:
--    - FUNC-VAL-004: Typo correction using Levenshtein distance (distance <= 3)
--
--  Usage example:
--    Valid_Commands : constant String_Array := ("commit", "status", "push");
--    Suggestions : constant Suggestion_Array :=
--      Suggest_Command ("comit", Valid_Commands);
--    --  Returns: (("commit", 1), ...)

with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Aclida.CLI.Suggestions is

   --  Maximum edit distance for a suggestion to be considered relevant
   Max_Distance : constant Natural := 3;

   --  Maximum number of suggestions to return
   Max_Suggestions : constant Natural := 3;

   --  Maximum string length supported for distance calculation
   Max_String_Length : constant Positive := 256;

   ---------------------------------------------------------------------------
   --  Types
   ---------------------------------------------------------------------------

   --  A single suggestion with its computed distance
   type Suggestion is record
      Name     : Unbounded_String := Null_Unbounded_String;
      Distance : Natural := Natural'Last;
   end record;

   --  Array of suggestions, sorted by distance (closest first)
   type Suggestion_Array is array (Positive range <>) of Suggestion;

   --  Array of valid names to match against
   type String_Array is array (Positive range <>) of Unbounded_String;

   --  Empty suggestion constant
   No_Suggestion : constant Suggestion :=
     (Name => Null_Unbounded_String, Distance => Natural'Last);

   ---------------------------------------------------------------------------
   --  Core Functions
   ---------------------------------------------------------------------------

   --  Calculate Levenshtein edit distance between two strings.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance (0 = identical, higher = more different)
   function Edit_Distance (Left, Right : String) return Natural;

   --  Calculate edit distance with case-insensitive comparison.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance using lowercase comparison
   function Edit_Distance_Case_Insensitive (Left, Right : String) return Natural;

   ---------------------------------------------------------------------------
   --  Command Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled command.
   --  @param Input The misspelled command entered by user
   --  @param Valid_Commands Array of valid command names
   --  @return Array of up to Max_Suggestions closest matches with distance <= Max_Distance
   function Suggest_Command
     (Input          : String;
      Valid_Commands : String_Array) return Suggestion_Array;

   --  Find suggestions for a misspelled command (Unbounded_String variant).
   function Suggest_Command
     (Input          : Unbounded_String;
      Valid_Commands : String_Array) return Suggestion_Array;

   ---------------------------------------------------------------------------
   --  Option Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled option.
   --  Handles both short (-v) and long (--verbose) option formats.
   --  @param Input The misspelled option entered by user
   --  @param Valid_Options Array of valid option names (with prefixes)
   --  @return Array of up to Max_Suggestions closest matches with distance <= Max_Distance
   function Suggest_Option
     (Input         : String;
      Valid_Options : String_Array) return Suggestion_Array;

   --  Find suggestions for a misspelled option (Unbounded_String variant).
   function Suggest_Option
     (Input         : Unbounded_String;
      Valid_Options : String_Array) return Suggestion_Array;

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

   --  Convert String to Unbounded_String (convenience wrapper)
   function "+" (S : String) return Unbounded_String
     renames To_Unbounded_String;

end Aclida.CLI.Suggestions;
