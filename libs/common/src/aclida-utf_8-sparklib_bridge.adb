-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas; use Aclida.UTF_8_Lemmas;

package body Aclida.UTF_8.SPARKlib_Bridge
  with SPARK_Mode
is

   use SPARKlib_UTF_8;

   --  SPARKlib's Sequence_Width_At and Aclida's are the same expression.
   procedure Lemma_Widths_Agree (S : String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Offset < S'Length,
     Post   => SPARKlib_UTF_8.Sequence_Width_At (S, Offset) = Aclida.UTF_8.Sequence_Width_At (S, Offset);

   --  Walking a valid string with SPARKlib's cursor covers every offset, and
   --  the walk ends on the end of a well-formed sequence.
   procedure Lemma_Valid_Walk (S : String; Last_Start : out Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Is_Valid_UTF_8 (S),
     Post   =>
       Is_Well_Formed (S)
       and then (if S'Length > 0
                 then
                   Last_Start < S'Length
                   and then Aclida.UTF_8.Sequence_Width_At (S, Last_Start) = S'Length - Last_Start);

   ------------------------
   -- Lemma_Widths_Agree --
   ------------------------

   procedure Lemma_Widths_Agree (S : String; Offset : Natural) is null;

   ----------------------
   -- Lemma_Valid_Walk --
   ----------------------

   procedure Lemma_Valid_Walk (S : String; Last_Start : out Natural) is
      use type Vendored_SPARKlib.Unicode.Code_Point;

      Cursor : Cursor_Type := First (S);
      Value  : Vendored_SPARKlib.Unicode.Scalar_Value;
      Start  : Natural;
   begin
      Last_Start := 0;
      while Has_Element (S, Cursor) loop
         pragma Loop_Invariant (Is_Valid_Cursor (S, Cursor));
         pragma Loop_Invariant (Byte_Offset (Cursor) < S'Length);
         pragma Loop_Invariant (for all O in 0 .. Byte_Offset (Cursor) - 1 => Is_Covered (S, O));
         pragma
           Loop_Invariant
             (if Byte_Offset (Cursor) > 0
                then
                  Last_Start < Byte_Offset (Cursor)
                  and then Aclida.UTF_8.Sequence_Width_At (S, Last_Start) = Byte_Offset (Cursor) - Last_Start);
         pragma Loop_Variant (Increases => Byte_Offset (Cursor));

         Start := Byte_Offset (Cursor);
         Lemma_Widths_Agree (S, Start);
         Next (S, Cursor, Value);
         pragma Assert (Value = Decode_One (S, Start).Value);
         Last_Start := Start;

         for Offset in Start .. Byte_Offset (Cursor) - 1 loop
            Lemma_Covered_Inside (S, Start, Offset);
            pragma Loop_Invariant (for all O in Start .. Offset => Is_Covered (S, O));
         end loop;
      end loop;
   end Lemma_Valid_Walk;

   ----------------------------------
   -- Lemma_Equivalent_To_SPARKlib --
   ----------------------------------

   procedure Lemma_Equivalent_To_SPARKlib (S : String) is
      Last_Start : Natural;
   begin
      if Is_Valid_UTF_8 (S) then
         Lemma_Valid_Walk (S, Last_Start);
      else
         --  Validate stops at an offset Error where no well-formed sequence
         --  starts, after a valid prefix. Walking the prefix shows that Error
         --  follows a well-formed sequence of S (or is 0); in a well-formed S
         --  such an offset starts a sequence, a contradiction.
         declare
            Error  : constant Natural := Validate (S).Error_Offset;
            Prefix : constant String := S (S'First .. S'Last - (S'Length - Error));
         begin
            Lemma_Valid_Walk (Prefix, Last_Start);
            Lemma_Widths_Agree (S, Error);
            if Is_Well_Formed (S) then
               if Error > 0 then
                  Lemma_Same_Width (Prefix, Last_Start, S, Last_Start);
                  Lemma_Next_Sequence (S, Last_Start);
               else
                  pragma Assert (Is_Covered (S, 0));
               end if;
            end if;
         end;
      end if;
   end Lemma_Equivalent_To_SPARKlib;

end Aclida.UTF_8.SPARKlib_Bridge;
