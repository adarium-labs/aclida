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
--  This package implements typo correction suggestions using the
--  Damerau-Levenshtein (optimal string alignment) edit distance. When a user enters an unknown command or option, this
--  module finds close matches from the valid set and suggests corrections.
--
--  Per the root command's Suggestion_Policy, candidates are kept when their
--  case-insensitive edit distance does not exceed the policy's maximum
--  distance and at most the policy's maximum count is returned.
--
--  Requirements Coverage:
--    - FUNC-VAL-004: Typo correction using Damerau-Levenshtein distance @relation(FUNC-VAL-004)
--
--  Usage example:
--    Valid_Commands : Aclida.Containers.String_Vectors.Vector :=
--      Aclida.Containers.String_Vectors.Empty_Vector (3);
--    --  Append "commit", "status" and "push" to Valid_Commands (String_Vectors.Append).
--    Suggestions : constant Suggestion_Array :=
--      Suggest_Command ("comit", Valid_Commands);
--    --  Returns: (("commit", 1), ...)

with Aclida.Containers.String_Vectors;
with Aclida.Defaults;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Suggestions
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Suggestion Policy  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   --  Maximum edit distance a policy can keep: no policy can keep a candidate
   --  beyond this bound, and Edit_Distance uses it as its length pre-filter.
   subtype Suggestion_Distance is Natural range 0 .. 8;

   --  Maximum number of suggestions a policy can return.
   subtype Suggestion_Count is Natural range 0 .. 16;

   --  Per-root tuning of the suggestion engine: the largest edit distance a
   --  candidate may have (0 disables suggestions entirely) and the largest
   --  number of candidates returned.
   type Suggestion_Policy is record
      Max_Distance : Suggestion_Distance := Aclida.Defaults.Default_Max_Levenshtein_Distance;
      Max_Count    : Suggestion_Count := Aclida.Defaults.Default_Max_Suggestions;
   end record;

   --  The framework default policy: distance 3, at most 3 candidates.
   Default_Suggestion_Policy : constant Suggestion_Policy := (others => <>);

   ---------------------------------------------------------------------------
   --  Types
   ---------------------------------------------------------------------------

   --  A single suggestion with its computed distance.  Private: read it with
   --  Name_Of and Distance_Of (A-U5e-7.2).
   type Suggestion is private;

   --  The suggested name, as UTF-8 text.
   function Name_Of (Item : Suggestion) return Aclida.UTF_8.UTF_8_String;

   --  The distance of the suggestion (Natural'Last for No_Suggestion).
   function Distance_Of (Item : Suggestion) return Natural;

   --  Array of suggestions, sorted by distance (closest first)
   type Suggestion_Array is array (Positive range <>) of Suggestion;

   --  Empty suggestion constant
   No_Suggestion : constant Suggestion;

   ---------------------------------------------------------------------------
   --  Core Functions
   ---------------------------------------------------------------------------

   --  Calculate Damerau-Levenshtein (optimal string alignment) edit distance between two strings.
   --  Inputs longer than Suggestion_Distance'Last are rejected by the
   --  length pre-filter before any distance is computed.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance (0 = identical, higher = more different)
   function Edit_Distance (Left, Right : Aclida.UTF_8.UTF_8_String) return Natural;

   --  Calculate edit distance with case-insensitive comparison.
   --  @param Left First string
   --  @param Right Second string
   --  @return Edit distance using lowercase comparison
   function Edit_Distance_Case_Insensitive (Left, Right : Aclida.UTF_8.UTF_8_String) return Natural;

   ---------------------------------------------------------------------------
   --  Utility Functions
   ---------------------------------------------------------------------------

   --  Check if any suggestions were found.
   --  @param Suggestions Array of suggestions to check
   --  @return True if at least one valid suggestion exists
   function Has_Suggestions (Suggestions : Suggestion_Array) return Boolean
   is (Suggestions'Length > 0);

   --  Get the best (closest) suggestion if available.
   --  @param Suggestions Array of suggestions, ordered nearest first
   --  @return Best suggestion or No_Suggestion if none found
   function Best_Suggestion (Suggestions : Suggestion_Array) return Suggestion
   is (if Suggestions'Length > 0 then Suggestions (Suggestions'First) else No_Suggestion);

   ---------------------------------------------------------------------------
   --  Command Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled command.
   --
   --  A candidate is kept when its case-insensitive edit distance does not
   --  exceed min (Policy.Max_Distance, max (1, Input'Length / 3)).  A
   --  Max_Distance of 0 yields an empty result.  The result is ordered
   --  nearest first, then by name, deduplicated, indexed from 1, and every
   --  element is a kept candidate; at most Policy.Max_Count are returned.
   --
   --  @param Input          The misspelled command entered by user
   --  @param Valid_Commands Array of valid command names
   --  @param Policy         The suggestion policy (defaults to Default_Suggestion_Policy)
   --  @return Array of at most Policy.Max_Count closest matches
   function Suggest_Command
     (Input          : Aclida.UTF_8.UTF_8_String;
      Valid_Commands : Aclida.Containers.String_Vectors.Vector;
      Policy         : Suggestion_Policy := Default_Suggestion_Policy) return Suggestion_Array
   with
     --@covers llr_19_config.8
     Post => Suggest_Command'Result'First = 1 and then Suggest_Command'Result'Length <= Policy.Max_Count;

   ---------------------------------------------------------------------------
   --  Option Suggestions
   ---------------------------------------------------------------------------

   --  Find suggestions for a misspelled option.
   --
   --  Handles both short (-v) and long (--verbose) option formats, with the
   --  same distance and count rules as Suggest_Command.
   --
   --  @param Input         The misspelled option entered by user
   --  @param Valid_Options Array of valid option names (with prefixes)
   --  @param Policy        The suggestion policy (defaults to Default_Suggestion_Policy)
   --  @return Array of at most Policy.Max_Count closest matches
   function Suggest_Option
     (Input         : Aclida.UTF_8.UTF_8_String;
      Valid_Options : Aclida.Containers.String_Vectors.Vector;
      Policy        : Suggestion_Policy := Default_Suggestion_Policy) return Suggestion_Array
   with
     --@covers llr_19_config.8
     Post => Suggest_Option'Result'First = 1 and then Suggest_Option'Result'Length <= Policy.Max_Count;

private

   --  The name is stored as UTF-8 text (Stored_String), the distance as a count.
   type Suggestion is record
      Name     : Aclida.UTF_8_Storage.Stored_String;
      Distance : Natural := Natural'Last;
   end record;

   No_Suggestion : constant Suggestion := (Name => Aclida.UTF_8_Storage.To_Stored (""), Distance => Natural'Last);

end Aclida.CLI.Suggestions;
