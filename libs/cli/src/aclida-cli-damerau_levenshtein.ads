-------------------------------------------------------------------------------
--  Aclida.CLI.Damerau_Levenshtein - Bounded edit distance for suggestions
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Optimal string alignment distance between two wide-wide strings.
--
--  @description
--  Counts the fewest single code-point insertions, deletions, substitutions
--  and transpositions of adjacent code points that turn one string into the
--  other.  A substring is never edited twice (optimal string alignment, the
--  restricted Damerau-Levenshtein distance).  The dynamic programme keeps
--  three rows of fixed size, bounded by Max_Text_Length, so the computation
--  allocates nothing and its stack use is set by the configuration, never by
--  the caller's data.
--
--  The inputs may have any index range, including one ending at
--  Positive'Last: the body indexes them relative to 'First and never forms
--  'Last + 1.
--
--  Requirements Coverage:
--    - llr_19_config.15 (length bound), llr_9_val.5 (suggestion distance)

with Aclida_Cli_Config;

package Aclida.CLI.Damerau_Levenshtein
  with SPARK_Mode
is

   --  Longest input either string may have, in code points.  Taken from the
   --  Alire configuration variable Max_Suggestion_Input_Length (llr_19_config.15).
   Max_Text_Length : constant Natural := Aclida_Cli_Config.Max_Suggestion_Input_Length;

   --  Optimal string alignment distance of Left and Right.  The result is the
   --  exact distance, which never exceeds the longer input (and so never
   --  exceeds Max_Text_Length).
   --  @param Left  First text, at most Max_Text_Length code points
   --  @param Right Second text, at most Max_Text_Length code points
   --  @return Number of single code-point edits turning Left into Right
   function Optimal_String_Alignment (Left, Right : Wide_Wide_String) return Natural
   with
     Pre  => Left'Length <= Max_Text_Length and then Right'Length <= Max_Text_Length,
     Post => Optimal_String_Alignment'Result <= Max_Text_Length;

end Aclida.CLI.Damerau_Levenshtein;
