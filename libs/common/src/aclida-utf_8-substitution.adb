-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;
use Aclida.UTF_8_Lemmas;
with Aclida.UTF_8_Storage;

package body Aclida.UTF_8.Substitution
  with SPARK_Mode
is

   --  Width of the sequence that Lead starts in Table 3-7, or 0 when Lead
   --  cannot start one (80 .. C1, F5 .. FF).
   function Lead_Width (Lead : Natural) return Natural
   is (if Lead in 16#C2# .. 16#DF#
       then 2
       elsif Lead in 16#E0# .. 16#EF#
       then 3
       elsif Lead in 16#F0# .. 16#F4#
       then 4
       else 0)
   with Global => null;

   --  The second octet of a sequence that Lead starts is allowed (Table 3-7
   --  restricts it after E0, ED, F0 and F4).
   function Second_Allowed (Lead, Octet : Natural) return Boolean
   is (case Lead is
         when 16#E0# => Octet in 16#A0# .. 16#BF#,
         when 16#ED# => Octet in 16#80# .. 16#9F#,
         when 16#F0# => Octet in 16#90# .. 16#BF#,
         when 16#F4# => Octet in 16#80# .. 16#8F#,
         when others => Octet in 16#80# .. 16#BF#)
   with Global => null;

   ----------------------------
   -- Maximal_Subpart_Length --
   ----------------------------

   function Maximal_Subpart_Length (S : String; Offset : Natural) return Positive is
      Lead  : constant Natural := Octet_At (S, Offset);
      Width : constant Natural := Lead_Width (Lead);
   begin
      if Width = 0 or else S'Length - Offset < 2 or else not Second_Allowed (Lead, Octet_At (S, Offset + 1)) then
         return 1;
      elsif Width = 4 and then S'Length - Offset >= 3 and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF# then
         --  Lead, second and third octets are right; the fourth is missing
         --  or wrong, since no sequence starts at Offset.
         return 3;
      else
         --  Lead and second octet are right; the third is missing or wrong.
         return 2;
      end if;
   end Maximal_Subpart_Length;

   --  Appends the well-formed sequence of S that starts at Offset and is
   --  Width octets long. The postcondition is written as a subtraction so
   --  that it carries no overflow check of its own.
   procedure Append_Sequence
     (Result : in out Aclida.UTF_8_Storage.Stored_String; S : String; Offset : Natural; Width : Positive)
   with
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Width <= 4
       and then Width <= S'Length - Offset
       and then Width = Sequence_Width_At (S, Offset)
       and then Aclida.UTF_8_Storage.Length (Result) <= Natural'Last - 4,
     Post   => Aclida.UTF_8_Storage.Length (Result) - Width = Aclida.UTF_8_Storage.Length (Result)'Old;

   procedure Append_Sequence
     (Result : in out Aclida.UTF_8_Storage.Stored_String; S : String; Offset : Natural; Width : Positive)
   is
      First : constant Positive := S'First + Offset;
      Last  : constant Positive := First + (Width - 1);
   begin
      Lemma_Same_Width (S, Offset, S (First .. Last), 0);
      Lemma_Single_Sequence (S (First .. Last));
      Aclida.UTF_8_Storage.Append (Result, S (First .. Last));
   end Append_Sequence;

   --  Appends U+FFFD.
   procedure Append_Replacement (Result : in out Aclida.UTF_8_Storage.Stored_String)
   with
     Global => null,
     Pre    => Aclida.UTF_8_Storage.Length (Result) <= Natural'Last - 3,
     Post   => Aclida.UTF_8_Storage.Length (Result) = Aclida.UTF_8_Storage.Length (Result)'Old + 3;

   procedure Append_Replacement (Result : in out Aclida.UTF_8_Storage.Stored_String) is
   begin
      Aclida.UTF_8_Storage.Append (Result, REPLACEMENT_CHARACTER);
   end Append_Replacement;

   --------------------
   -- To_Well_Formed --
   --------------------

   function To_Well_Formed (S : String) return UTF_8_String is
   begin
      if Is_Well_Formed (S) then
         declare
            Copy : constant String (1 .. S'Length) := S;
         begin
            Lemma_Equal_Content (Copy, S);
            return Copy;
         end;
      end if;

      declare
         Result : Aclida.UTF_8_Storage.Stored_String;
         Offset : Natural := 0;
         Width  : Natural;
      begin
         while Offset < S'Length loop
            pragma Loop_Invariant (Aclida.UTF_8_Storage.Length (Result) <= 3 * Offset);
            pragma Loop_Variant (Increases => Offset);

            Width := Sequence_Width_At (S, Offset);
            if Width > 0 then
               Append_Sequence (Result, S, Offset, Width);
               Offset := Offset + Width;
            else
               Append_Replacement (Result);
               Offset := Offset + Maximal_Subpart_Length (S, Offset);
            end if;
         end loop;
         return Aclida.UTF_8_Storage.Value (Result);
      end;
   end To_Well_Formed;

end Aclida.UTF_8.Substitution;
