-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;
with Aclida.UTF_8_Steps;

package body Aclida.CLI.Diagnostic_Token_Cuts
  with SPARK_Mode => On
is
   use Aclida.UTF_8;
   use Aclida.CLI.Boundary_Cuts;
   use Aclida.CLI.Diagnostic_Token_Counts;

   ------------------------
   -- Lemma_Count_Growth --
   ------------------------

   procedure Lemma_Count_Growth (S : String; Low, High : Natural) is
   begin
      if Low < High then
         for K in Low .. High - 1 loop
            pragma Loop_Invariant (Count (S, Low) <= Count (S, K));
            Lemma_Unfold (S, K + 1);
         end loop;
      end if;
   end Lemma_Count_Growth;

   ------------------------
   -- Lemma_Count_Prefix --
   ------------------------

   procedure Lemma_Count_Prefix (S, T : String; B : Natural) is
   begin
      Lemma_Unfold (S, 0);
      Lemma_Unfold (T, 0);
      for I in 1 .. B loop
         pragma Loop_Invariant (Count (S, I - 1) = Count (T, I - 1));
         Lemma_Unfold (S, I);
         Lemma_Unfold (T, I);
      end loop;
   end Lemma_Count_Prefix;

   ---------------------------
   -- Lemma_Count_ASCII_Run --
   ---------------------------

   procedure Lemma_Count_ASCII_Run (S : String; Low, High : Natural) is
   begin
      if Low < High then
         for K in Low .. High - 1 loop
            pragma Loop_Invariant (Count (S, K) = Count (S, Low) + (K - Low));
            Lemma_Unfold (S, K + 1);
         end loop;
      end if;
   end Lemma_Count_ASCII_Run;

   ------------------
   -- Lemma_Advance --
   ------------------

   --  The sequence that starts at the boundary B holds one code point: the
   --  octet after it is a boundary again.
   procedure Lemma_Advance (S : UTF_8_String; B : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => B < S'Length and then Is_Boundary (S, B),
     Post   =>
       Is_Boundary (S, B + Sequence_Width_At (S, B))
       and then Count (S, B + Sequence_Width_At (S, B)) = Count (S, B) + 1;

   procedure Lemma_Advance (S : UTF_8_String; B : Natural) is
      Width : constant Natural := Sequence_Width_At (S, B);
   begin
      Aclida.UTF_8_Steps.Lemma_Step_Definition (S, B);
      Lemma_Unfold (S, B);
      Lemma_Unfold (S, B + 1);
      for J in 2 .. Width loop
         pragma Loop_Invariant (Count (S, B + J - 1) = Count (S, B) + 1);
         Aclida.UTF_8_Steps.Lemma_Interior (S, B, J - 1);
         Lemma_Unfold (S, B + J);
      end loop;
      if B + Width < S'Length then
         pragma Assert (Is_Covered (S, B + Width));
         Aclida.UTF_8_Lemmas.Lemma_Next_Sequence (S, B);
      end if;
   end Lemma_Advance;

   -----------------
   -- Kept_Octets --
   -----------------

   function Kept_Octets (S : UTF_8_String; K : Natural) return Natural is
      Offset : Natural := 0;
      Taken  : Natural := 0;
   begin
      Lemma_Boundary_At_Start (S);
      Lemma_Unfold (S, 0);
      while Offset < S'Length and then Taken < K loop
         pragma Loop_Invariant (Offset <= S'Length);
         pragma Loop_Invariant (Is_Boundary (S, Offset));
         pragma Loop_Invariant (Taken <= K);
         pragma Loop_Invariant (Offset <= 4 * Taken);
         pragma Loop_Invariant (Count (S, Offset) = Taken);
         pragma Loop_Variant (Increases => Offset);
         Lemma_Advance (S, Offset);
         Offset := Offset + Sequence_Width_At (S, Offset);
         Taken := Taken + 1;
      end loop;
      if Offset < S'Length then
         Lemma_Advance (S, Offset);
         Lemma_Count_Growth (S, Offset + Sequence_Width_At (S, Offset), S'Length);
      end if;
      return Offset;
   end Kept_Octets;

   ------------
   -- Prefix --
   ------------

   function Prefix (S : UTF_8_String; B : Natural) return UTF_8_String is
   begin
      if B = 0 then
         return "";
      end if;
      declare
         Cut_Text : constant UTF_8_String := Cut (S, 0, B);
         Result   : constant String (1 .. B) := Cut_Text;
      begin
         Lemma_Same_Content (Result, Cut_Text);
         return Result;
      end;
   end Prefix;

   --  ASCII octets are well-formed UTF-8: each one is its own sequence.
   procedure Lemma_ASCII_Well_Formed (Text : String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => (for all C of Text => Character'Pos (C) <= 127),
     Post   => Is_Well_Formed (Text);

   procedure Lemma_ASCII_Well_Formed (Text : String) is
   begin
      null;
   end Lemma_ASCII_Well_Formed;

   ----------------
   -- ASCII_Text --
   ----------------

   function ASCII_Text (Text : String) return UTF_8_String is
      Result : constant String (1 .. Text'Length) := Text;
   begin
      Lemma_ASCII_Well_Formed (Result);
      return Result;
   end ASCII_Text;

   ----------
   -- Join --
   ----------

   function Join (Left, Right : UTF_8_String) return UTF_8_String is
      Whole : constant String (1 .. Left'Length + Right'Length) := Left & Right;
   begin
      Lemma_Append (Left, Right, Whole);
      return Whole;
   end Join;

   -------------------
   -- Decimal_Image --
   -------------------

   --  The digits are written right to left into a zero-padded buffer of ten
   --  octets, and the leading zeros are skipped.
   function Decimal_Image (Value : Natural) return UTF_8_String is
      Buffer : String (1 .. 10) := [others => '0'];
      Rest   : Natural := Value;
      First  : Positive := 1;
   begin
      for Index in reverse 1 .. 10 loop
         Buffer (Index) := Character'Val (Character'Pos ('0') + Rest mod 10);
         Rest := Rest / 10;
         pragma Loop_Invariant (for all J in 1 .. 10 => Buffer (J) in '0' .. '9');
      end loop;
      while First < 10 and then Buffer (First) = '0' loop
         First := First + 1;
         pragma Loop_Invariant (First in 1 .. 10);
         pragma Loop_Variant (Increases => First);
      end loop;
      Lemma_ASCII_Well_Formed (Buffer (First .. 10));
      return Buffer (First .. 10);
   end Decimal_Image;

   -------------
   -- Bounded --
   -------------

   -------------------
   -- Capacity_Text --
   -------------------

   function Capacity_Text (Unit : String; Limit : Natural) return UTF_8_String is
      Head    : constant UTF_8_String :=
        Append_ASCII (Append_ASCII (ASCII_Text ("too many "), "command-line "), "arguments (limit ");
      Counted : constant UTF_8_String := Join (Head, Decimal_Image (Limit));
      Spaced  : constant UTF_8_String := Append_ASCII (Counted, " ");
      Named   : constant UTF_8_String := Join (Spaced, ASCII_Text (Unit));
   begin
      return Append_ASCII (Named, ")");
   end Capacity_Text;

   --  The first Kept octets of S, followed by the ASCII Marker: they hold
   --  the code points of the cut and one more per octet of the marker.
   function Marked_Cut (S : UTF_8_String; Kept : Natural; Marker : String) return UTF_8_String
   with
     Global => null,
     Pre    =>
       Kept <= S'Length
       and then Is_Boundary (S, Kept)
       and then Kept <= 400_000
       and then Marker'Length <= 100_000
       and then (for all C of Marker => Character'Pos (C) <= 127),
     Post   =>
       Marked_Cut'Result'First = 1
       and then Marked_Cut'Result'Length = Kept + Marker'Length
       and then Counts.Count (Marked_Cut'Result, Marked_Cut'Result'Length) = Counts.Count (S, Kept) + Marker'Length;

   function Marked_Cut (S : UTF_8_String; Kept : Natural; Marker : String) return UTF_8_String is
      Head   : constant UTF_8_String := Prefix (S, Kept);
      Tail   : constant UTF_8_String := ASCII_Text (Marker);
      Result : constant String (1 .. Kept + Marker'Length) := Head & Tail;
   begin
      Lemma_Append (Head, Tail, Result);
      Lemma_Count_Prefix (Head, S, Kept);
      Lemma_Count_Prefix (Result, Head, Kept);
      Lemma_Count_ASCII_Run (Result, Kept, Result'Length);
      return Result;
   end Marked_Cut;

   function Bounded (S : UTF_8_String; Limit : Positive; Marker : String) return UTF_8_String is
      Whole : constant Natural := Kept_Octets (S, Limit);
   begin
      if Whole = S'Length then
         return Prefix (S, Whole);
      end if;
      declare
         Points : constant Natural := Limit - Marker'Length;
         Kept   : constant Natural := Kept_Octets (S, Points);
      begin
         pragma Assert (Points <= 100_000);
         pragma Assert (Kept <= 4 * Points);
         return Marked_Cut (S, Kept, Marker);
      end;
   end Bounded;

end Aclida.CLI.Diagnostic_Token_Cuts;
