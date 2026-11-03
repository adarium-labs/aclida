-------------------------------------------------------------------------------
--  Aclida.CLI.Damerau_Levenshtein - Bounded edit distance for suggestions
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Damerau_Levenshtein
  with SPARK_Mode
is

   subtype Cell_Index is Natural range 0 .. Max_Text_Length;

   --  A cell holds an exact distance, which never exceeds Max_Text_Length:
   --  the element subtype gives the bound to every read and write.
   subtype Cell_Value is Natural range 0 .. Max_Text_Length;

   --  One row of the dynamic programme, indexed by the prefix length of Right.
   type Row_Type is array (Cell_Index) of Cell_Value;

   --  The code point at 1-based Position of Text.  Indexing from Text'First
   --  with Position - 1 never forms Text'Last + 1, so a Text ending at
   --  Positive'Last is read safely.
   function Char_At (Text : Wide_Wide_String; Position : Natural) return Wide_Wide_Character
   is (Text (Text'First + (Position - 1)))
   with Pre => Position in 1 .. Text'Length;

   function Optimal_String_Alignment (Left, Right : Wide_Wide_String) return Natural is
      Left_Length  : constant Natural := Left'Length;
      Right_Length : constant Natural := Right'Length;

      --  Rows for prefixes of Left: Two_Back is I - 2, One_Back is I - 1 and
      --  Current is I.  Every cell is kept at most Max_Text_Length, which
      --  holds for the exact distances (they never exceed the longer input).
      Two_Back : Row_Type := [others => 0];
      One_Back : Row_Type := [others => 0];
      Current  : Row_Type := [others => 0];
   begin
      if Left_Length = 0 then
         return Right_Length;
      elsif Right_Length = 0 then
         return Left_Length;
      end if;

      --  Row 0: the distance from the empty prefix of Left to each prefix of Right.
      for J in 0 .. Right_Length loop
         One_Back (J) := J;
      end loop;

      for I in 1 .. Left_Length loop
         Current (0) := I;

         for J in 1 .. Right_Length loop
            declare
               Cost : constant Natural := (if Char_At (Left, I) = Char_At (Right, J) then 0 else 1);
               Best : Natural :=
                 Natural'Min (Natural'Min (One_Back (J) + 1, Current (J - 1) + 1), One_Back (J - 1) + Cost);
            begin
               --  Adjacent transposition: the two code points swap places.
               if I > 1
                 and then J > 1
                 and then Char_At (Left, I) = Char_At (Right, J - 1)
                 and then Char_At (Left, I - 1) = Char_At (Right, J)
               then
                  Best := Natural'Min (Best, Two_Back (J - 2) + 1);
               end if;

               --  Best is at most Max_Text_Length + 1 here.  The exact value
               --  never exceeds Max_Text_Length, so capping keeps it exact.
               Current (J) := Natural'Min (Best, Max_Text_Length);
            end;
         end loop;

         Two_Back := One_Back;
         One_Back := Current;
      end loop;

      return One_Back (Right_Length);
   end Optimal_String_Alignment;

end Aclida.CLI.Damerau_Levenshtein;
