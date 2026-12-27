-------------------------------------------------------------------------------
--  Aclida_Candidate_Words - Candidate lists written as text (test helper)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The candidate lists of the suggestion tests, written as one text whose
--  words are separated by single spaces ("commit checkout push").  A word is a
--  UTF-8 text, as Aclida.Containers.String_Vectors holds it.

with Aclida.Containers.String_Vectors;

package Aclida_Candidate_Words is

   --  The words of Text, in order, as a vector with one element per word.
   function Words (Text : String) return Aclida.Containers.String_Vectors.Vector;

end Aclida_Candidate_Words;
