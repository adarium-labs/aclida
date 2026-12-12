-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_WTF8_Steps;

package body Aclida.UTF_8.WTF_8
  with SPARK_Mode
is

   use Aclida.UTF_8_WTF8_Steps;

   ----------------
   -- To_UTF_16 --
   ----------------

   function To_UTF_16 (Raw : String) return Wide_String is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      --  Count the code units: a four-octet step gives two, the others one.
      while Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Count <= Offset);
         declare
            Width : constant Positive := Step_Width (Raw, Offset);
         begin
            Count := Count + (if Width = 4 then 2 else 1);
            Offset := Offset + Width;
         end;
      end loop;

      declare
         Measured : constant Natural := Count;
         Result   : Wide_String (1 .. Measured);
         Next     : Natural := 1;
      begin
         Offset := 0;
         while Offset < Raw'Length loop
            pragma Loop_Invariant (Offset <= Raw'Length);
            pragma Loop_Invariant (Next >= 1 and then Next - 1 <= Count);
            declare
               Width : constant Positive := Step_Width (Raw, Offset);
               Value : constant Natural := Code_Point (Raw, Offset);
            begin
               if Width = 4 then
                  Result (Next) := Wide_Character'Val (16#D800# + (Value - 16#1_0000#) / 1024);
                  Result (Next + 1) := Wide_Character'Val (16#DC00# + (Value - 16#1_0000#) mod 1024);
                  Next := Next + 2;
               else
                  Result (Next) := Wide_Character'Val (Value);
                  Next := Next + 1;
               end if;
               Offset := Offset + Width;
            end;
         end loop;
         return Result;
      end;
   end To_UTF_16;

   ----------------
   -- From_UTF_16 --
   ----------------

   function From_UTF_16 (Units : Wide_String) return String is
      Index : Natural := 0;
      Total : Natural := 0;
   begin
      --  Measure the octets: a valid pair is four, any other unit at most three.
      while Index < Units'Length loop
         pragma Loop_Invariant (Index <= Units'Length);
         pragma Loop_Invariant (Total <= 3 * Index);
         declare
            Unit  : constant Natural := Wide_Character'Pos (Units (Units'First + Index));
            Pair  : constant Boolean :=
              Index < Units'Length - 1
              and then Unit in 16#D800# .. 16#DBFF#
              and then Wide_Character'Pos (Units (Units'First + Index + 1)) in 16#DC00# .. 16#DFFF#;
            Width : constant Positive := (if Pair then 2 else 1);
            Size  : constant Positive :=
              (if Pair then 4 elsif Unit < 16#80# then 1 elsif Unit < 16#800# then 2 else 3);
         begin
            Total := Total + Size;
            Index := Index + Width;
         end;
      end loop;

      declare
         Measured : constant Natural := Total;
         Result   : String (1 .. Measured) := [others => Character'First];
         Position : Natural := 1;
      begin
         Index := 0;
         while Index < Units'Length loop
            pragma Loop_Invariant (Index <= Units'Length);
            pragma Loop_Invariant (Position >= 1 and then Position - 1 <= Total);
            declare
               Unit : constant Natural := Wide_Character'Pos (Units (Units'First + Index));
            begin
               if Index < Units'Length - 1
                 and then Unit in 16#D800# .. 16#DBFF#
                 and then Wide_Character'Pos (Units (Units'First + Index + 1)) in 16#DC00# .. 16#DFFF#
               then
                  Put
                    (16#1_0000# + (Unit - 16#D800#) * 1024
                     + (Wide_Character'Pos (Units (Units'First + Index + 1)) - 16#DC00#),
                     Result,
                     Position);
                  Index := Index + 2;
               else
                  Put (Unit, Result, Position);
                  Index := Index + 1;
               end if;
            end;
         end loop;
         return Result;
      end;
   end From_UTF_16;

end Aclida.UTF_8.WTF_8;
