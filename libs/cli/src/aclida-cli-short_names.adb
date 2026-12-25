-------------------------------------------------------------------------------
--  Aclida.CLI.Short_Names - Domain of the short option names (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Short_Names.UCD_Table;

package body Aclida.CLI.Short_Names
  with SPARK_Mode
is

   --  True when P lies in one of the intervals of T. The table is scanned whole: the property
   --  proved does not depend on the order of the intervals.
   function Contains (T : Span_Table; P : Natural) return Boolean
   with Global => null, Post => Contains'Result = (for some I in T'Range => T (I).First <= P and then P <= T (I).Last);

   function Contains (T : Span_Table; P : Natural) return Boolean is
   begin
      for I in T'Range loop
         pragma Loop_Invariant (for all J in T'First .. I - 1 => not (T (J).First <= P and then P <= T (J).Last));
         if T (I).First <= P and then P <= T (I).Last then
            return True;
         end if;
      end loop;
      return False;
   end Contains;

   function Is_Valid_Short_Name (C : Wide_Wide_Character) return Boolean
   is (if Wide_Wide_Character'Pos (C) <= 127
       then C in '0' .. '9' | 'A' .. 'Z' | 'a' .. 'z'
       else Contains (UCD_Table.Letters_And_Decimal_Digits, Wide_Wide_Character'Pos (C)));

end Aclida.CLI.Short_Names;
