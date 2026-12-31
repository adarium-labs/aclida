-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Substitution;

package body Aclida_UTF8_Test_Text is

   function To_Latin_1 (Text : String) return String is
      --  Each maximal ill-formed subpart becomes one U+FFFD (Unicode 3.9); then the
      --  well-formed octets are walked from the first one, so a byte order mark
      --  (EF BB BF, U+FEFF) is not consumed but projected like any other code point.
      Well   : constant String := Aclida.UTF_8.Substitution.To_Well_Formed (Text);
      Result : String (1 .. Well'Length);
      Last   : Natural := 0;
      I      : Positive := Well'First;
      Lead   : Natural;
      Width  : Positive;
      CP     : Natural;
   begin
      while I <= Well'Last loop
         Lead := Character'Pos (Well (I));
         if Lead <= 16#7F# then
            Width := 1;
            CP := Lead;
         elsif Lead <= 16#DF# then
            Width := 2;
            CP := (Lead mod 32) * 64 + Character'Pos (Well (I + 1)) mod 64;
         elsif Lead <= 16#EF# then
            Width := 3;
            CP :=
              (Lead mod 16) * 4_096 + (Character'Pos (Well (I + 1)) mod 64) * 64 + Character'Pos (Well (I + 2)) mod 64;
         else
            Width := 4;
            CP :=
              (Lead mod 8)
              * 262_144
              + (Character'Pos (Well (I + 1)) mod 64) * 4_096
              + (Character'Pos (Well (I + 2)) mod 64) * 64
              + Character'Pos (Well (I + 3)) mod 64;
         end if;
         Last := Last + 1;
         if CP <= 16#FF# then
            Result (Last) := Character'Val (CP);
         else
            Result (Last) := '?';
         end if;
         I := I + Width;
      end loop;
      return Result (1 .. Last);
   end To_Latin_1;

end Aclida_UTF8_Test_Text;
