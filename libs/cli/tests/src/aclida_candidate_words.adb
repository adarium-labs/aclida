-------------------------------------------------------------------------------
--  Aclida_Candidate_Words - Candidate lists written as text (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Candidate_Words is

   function Words (Text : String) return Aclida.Containers.String_Vectors.Vector is
      Count : Natural := 0;
      Start : Natural := 0;
   begin
      --  Count the words: a word starts at a character after a space (or at
      --  the first character of Text).
      for I in Text'Range loop
         if Text (I) /= ' ' and then (I = Text'First or else Text (I - 1) = ' ') then
            Count := Count + 1;
         end if;
      end loop;

      declare
         Result : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector (Aclida.Containers.String_Vectors.Capacity_Range (Count));
      begin
         for I in Text'Range loop
            if Text (I) = ' ' then
               if Start /= 0 then
                  Aclida.Containers.String_Vectors.Append (Result, Text (Start .. I - 1));
                  Start := 0;
               end if;
            elsif Start = 0 then
               Start := I;
            end if;
         end loop;
         if Start /= 0 then
            Aclida.Containers.String_Vectors.Append (Result, Text (Start .. Text'Last));
         end if;
         return Result;
      end;
   end Words;

end Aclida_Candidate_Words;
