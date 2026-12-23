-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Ascii_Text - ASCII-only Octet Helpers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Completion.Shells.Ascii_Text
  with SPARK_Mode
is

   --  Offset between an ASCII upper-case letter and its lower-case form.
   Case_Offset : constant := Character'Pos ('a') - Character'Pos ('A');

   --  ASCII white space: space, and the controls HT, LF, VT, FF, CR (9 .. 13).
   function Is_White (C : Character) return Boolean
   is (C = ' ' or else C in ASCII.HT .. ASCII.CR)
   with Global => null;

   function Lower (Item : String) return String is
      Result : String := Item;
   begin
      for Index in Result'Range loop
         pragma Loop_Invariant (Result'Length = Item'Length);
         if Result (Index) in 'A' .. 'Z' then
            Result (Index) := Character'Val (Character'Pos (Result (Index)) + Case_Offset);
         end if;
      end loop;
      return Result;
   end Lower;

   function Upper (Item : String) return String is
      Result : String := Item;
   begin
      for Index in Result'Range loop
         pragma Loop_Invariant (Result'Length = Item'Length);
         if Result (Index) in 'a' .. 'z' then
            Result (Index) := Character'Val (Character'Pos (Result (Index)) - Case_Offset);
         end if;
      end loop;
      return Result;
   end Upper;

   function Trim (Item : String) return String is
      First : Integer := Item'First;
      Last  : Integer := Item'Last;
   begin
      while First <= Last and then Is_White (Item (First)) loop
         pragma Loop_Invariant (First >= Item'First);
         pragma Loop_Variant (Increases => First);
         First := First + 1;
      end loop;

      while Last >= First and then Is_White (Item (Last)) loop
         pragma Loop_Invariant (Last <= Item'Last);
         pragma Loop_Variant (Decreases => Last);
         Last := Last - 1;
      end loop;

      if First > Last then
         return "";
      end if;
      return Item (First .. Last);
   end Trim;

end Aclida.CLI.Completion.Shells.Ascii_Text;
