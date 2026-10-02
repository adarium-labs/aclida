-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-004)

with Distance.Textual.Damerau_Levenshtein;

package body Aclida.CLI.Suggestions is

   --  Damerau-Levenshtein at the Unicode code-point level: each
   --  Wide_Wide_Character is exactly one code-point, so the returned
   --  distance counts character edits (insert / delete / substitute /
   --  transpose), not byte edits. This makes distances meaningful for
   --  non-ASCII input — e.g. "café" vs "cafe" is distance 1 (one
   --  substitution), not 2 (two byte changes as it would be on a UTF-8
   --  byte-level Levenshtein).
   function WW_Damerau_Levenshtein is new
     Distance.Textual.Damerau_Levenshtein
       (Index_Type   => Positive,
        Element_Type => Wide_Wide_Character,
        Text_Type    => Wide_Wide_String,
        Max_Length   => Max_String_Length);

   ---------------------------------------------------------------------------
   --  Internal Types and Constants
   ---------------------------------------------------------------------------

   --  Internal buffer for collecting and sorting suggestions
   subtype Suggestion_Buffer is Suggestion_Array (1 .. Max_Suggestions);

   Empty_Buffer : constant Suggestion_Buffer := [others => No_Suggestion];

   ---------------------------------------------------------------------------
   --  Internal Procedures
   ---------------------------------------------------------------------------

   --  Insert a suggestion into a sorted buffer, maintaining sort order by distance.
   --  Only inserts if the suggestion is better than existing ones.
   --  A candidate already in the buffer is skipped (KI-029: one name once);
   --  equal distances are ordered by name (FUNC-DIAG-008).
   procedure Insert_Sorted (Buffer : in out Suggestion_Buffer; Item : Suggestion) is
      Insert_Pos : Natural := 0;
   begin
      --  Skip if distance exceeds threshold
      if Item.Distance > Max_Distance then
         return;
      end if;

      for I in Buffer'Range loop
         if Buffer (I).Distance <= Max_Distance and then Buffer (I).Name = Item.Name then
            return;
         end if;
      end loop;

      --  Find insertion position (distance ascending, then name)
      for I in Buffer'Range loop
         if Item.Distance < Buffer (I).Distance
           or else (Item.Distance = Buffer (I).Distance and then Item.Name < Buffer (I).Name)
         then
            Insert_Pos := I;
            exit;
         end if;
      end loop;

      --  Insert if we found a position
      if Insert_Pos > 0 then
         --  Shift elements down to make room
         for I in reverse Insert_Pos + 1 .. Buffer'Last loop
            Buffer (I) := Buffer (I - 1);
         end loop;
         Buffer (Insert_Pos) := Item;
      end if;
   end Insert_Sorted;

   --  Strip option prefix ("--" or "-") from an option string. Preserves
   --  String_Type representation end-to-end; no byte-level re-encoding.
   function Strip_Prefix (Option : String_Type) return String_Type is
      Len : constant Natural := Length (Option);
   begin
      if Len >= 2 and then Element (Option, 1) = '-' and then Element (Option, 2) = '-' then
         return Slice (Option, 3, Len);
      elsif Len >= 1 and then Element (Option, 1) = '-' then
         return Slice (Option, 2, Len);
      else
         return Option;
      end if;
   end Strip_Prefix;

   --  Get prefix ("--" or "-") from an option string; Empty_String otherwise.
   function Get_Prefix (Option : String_Type) return String_Type is
      Len : constant Natural := Length (Option);
   begin
      if Len >= 2 and then Element (Option, 1) = '-' and then Element (Option, 2) = '-' then
         return To_String_Type ("--");
      elsif Len >= 1 and then Element (Option, 1) = '-' then
         return To_String_Type ("-");
      else
         return Empty_String;
      end if;
   end Get_Prefix;

   --  Count valid suggestions in buffer
   function Count_Valid (Buffer : Suggestion_Buffer) return Natural is
      Count : Natural := 0;
   begin
      for I in Buffer'Range loop
         if Buffer (I).Distance <= Max_Distance then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Count_Valid;

   ---------------------------------------------------------------------------
   --  Core Functions Implementation
   ---------------------------------------------------------------------------

   function Edit_Distance (Left, Right : String_Type) return Natural is
      WW_Left  : constant Wide_Wide_String := To_Wide_Wide_String (Left);
      WW_Right : constant Wide_Wide_String := To_Wide_Wide_String (Right);
      L_Len    : constant Natural := WW_Left'Length;
      R_Len    : constant Natural := WW_Right'Length;
   begin
      --  Handle edge cases
      if L_Len = 0 then
         return R_Len;
      elsif R_Len = 0 then
         return L_Len;
      elsif L_Len > Max_String_Length or else R_Len > Max_String_Length then
         --  Return maximum for strings exceeding our limit
         return Natural'Last;
      elsif abs (L_Len - R_Len) > Max_Distance then
         --  Length difference alone exceeds max distance, skip expensive calculation
         return Natural'Last;
      end if;

      return WW_Damerau_Levenshtein (WW_Left, WW_Right);
   end Edit_Distance;

   function Edit_Distance_Case_Insensitive (Left, Right : String_Type) return Natural is
      WW_Left  : constant Wide_Wide_String := To_Wide_Wide_String (To_Lower (Left));
      WW_Right : constant Wide_Wide_String := To_Wide_Wide_String (To_Lower (Right));
      L_Len    : constant Natural := WW_Left'Length;
      R_Len    : constant Natural := WW_Right'Length;
   begin
      if L_Len = 0 then
         return R_Len;
      elsif R_Len = 0 then
         return L_Len;
      elsif L_Len > Max_String_Length or else R_Len > Max_String_Length then
         return Natural'Last;
      end if;
      return WW_Damerau_Levenshtein (WW_Left, WW_Right);
   end Edit_Distance_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Command Suggestions Implementation
   ---------------------------------------------------------------------------

   --  The greatest distance kept for an input: a third of its length in
   --  code points, at least 1, at most Max_Distance (KI-035 point 3:
   --  "pdf" is too far from "man").  @relation(FUNC-DIAG-008)
   function Distance_Limit (Input : String_Type) return Natural
   is (Natural'Min (Max_Distance, Natural'Max (1, To_Wide_Wide_String (Input)'Length / 3)));

   function Suggest_Command (Input : String_Type; Valid_Commands : String_Array) return Suggestion_Array is
      Buffer   : Suggestion_Buffer := Empty_Buffer;
      Count    : Natural;
      Distance : Natural;
      Limit    : constant Natural := Distance_Limit (Input);
   begin
      --  Compare input against each valid command (case-insensitive)
      for I in Valid_Commands'Range loop
         Distance := Edit_Distance_Case_Insensitive (Input, Valid_Commands (I));

         if Distance <= Limit then
            Insert_Sorted (Buffer, (Name => Valid_Commands (I), Distance => Distance));
         end if;
      end loop;

      --  Return only valid suggestions
      Count := Count_Valid (Buffer);
      if Count = 0 then
         return Suggestion_Array'(1 .. 0 => No_Suggestion);
      else
         return Buffer (1 .. Count);
      end if;
   end Suggest_Command;

   ---------------------------------------------------------------------------
   --  Option Suggestions Implementation
   ---------------------------------------------------------------------------

   function Suggest_Option (Input : String_Type; Valid_Options : String_Array) return Suggestion_Array is
      Buffer       : Suggestion_Buffer := Empty_Buffer;
      Count        : Natural;
      Distance     : Natural;
      Input_Bare   : constant String_Type := Strip_Prefix (Input);
      Input_Prefix : constant String_Type := Get_Prefix (Input);
      Limit        : constant Natural := Distance_Limit (Input_Bare);
   begin
      --  Compare input against each valid option
      for I in Valid_Options'Range loop
         declare
            Option_Bare   : constant String_Type := Strip_Prefix (Valid_Options (I));
            Option_Prefix : constant String_Type := Get_Prefix (Valid_Options (I));
         begin
            --  Compare the bare option names (without prefixes), case-insensitive,
            --  at the Unicode code-point level via Wide_Wide_String.
            Distance := Edit_Distance_Case_Insensitive (Input_Bare, Option_Bare);

            --  The limit applies to the bare names; a different prefix only
            --  ranks the candidate lower (one more unit of distance).
            if Distance <= Limit then
               if Input_Prefix /= Option_Prefix and then Length (Input_Prefix) > 0 and then Length (Option_Prefix) > 0
               then
                  Distance := Distance + 1;
               end if;
               Insert_Sorted (Buffer, (Name => Valid_Options (I), Distance => Distance));
            end if;
         end;
      end loop;

      --  Return only valid suggestions
      Count := Count_Valid (Buffer);
      if Count = 0 then
         return Suggestion_Array'(1 .. 0 => No_Suggestion);
      else
         return Buffer (1 .. Count);
      end if;
   end Suggest_Option;

   ---------------------------------------------------------------------------
   --  Utility Functions Implementation
   ---------------------------------------------------------------------------

   function Has_Suggestions (Suggestions : Suggestion_Array) return Boolean is
   begin
      for I in Suggestions'Range loop
         if Suggestions (I).Distance <= Max_Distance then
            return True;
         end if;
      end loop;
      return False;
   end Has_Suggestions;

   function Suggestion_Count (Suggestions : Suggestion_Array) return Natural is
      Count : Natural := 0;
   begin
      for I in Suggestions'Range loop
         if Suggestions (I).Distance <= Max_Distance then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Suggestion_Count;

   function Best_Suggestion (Suggestions : Suggestion_Array) return Suggestion is
   begin
      if Suggestions'Length > 0 and then Suggestions (Suggestions'First).Distance <= Max_Distance then
         return Suggestions (Suggestions'First);
      else
         return No_Suggestion;
      end if;
   end Best_Suggestion;

end Aclida.CLI.Suggestions;
