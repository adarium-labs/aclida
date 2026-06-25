-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-004)

with Distance.Textual.Damerau_Levenshtein;
with String_Types; use String_Types;

package body Aclida.CLI.Suggestions is

   --  Instantiate Levenshtein distance for standard strings
   function String_Levenshtein is new
     Distance.Textual.Damerau_Levenshtein
       (Index_Type   => Positive,
        Element_Type => Character,
        Text_Type    => String,
        Max_Length   => Max_String_Length);

   ---------------------------------------------------------------------------
   --  Internal Types and Constants
   ---------------------------------------------------------------------------

   --  Internal buffer for collecting and sorting suggestions
   subtype Suggestion_Buffer is Suggestion_Array (1 .. Max_Suggestions);

   Empty_Buffer : constant Suggestion_Buffer := (others => No_Suggestion);

   ---------------------------------------------------------------------------
   --  Internal Procedures
   ---------------------------------------------------------------------------

   --  Insert a suggestion into a sorted buffer, maintaining sort order by distance.
   --  Only inserts if the suggestion is better than existing ones.
   procedure Insert_Sorted (Buffer : in out Suggestion_Buffer; Item : Suggestion) is
      Insert_Pos : Natural := 0;
   begin
      --  Skip if distance exceeds threshold
      if Item.Distance > Max_Distance then
         return;
      end if;

      --  Find insertion position (sorted by distance ascending)
      for I in Buffer'Range loop
         if Item.Distance < Buffer (I).Distance then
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

   --  Lower-case via anystrings' Unicode-aware case mapping, then encode
   --  as UTF-8 bytes for the Damerau-Levenshtein engine, which operates on
   --  Standard.String. Multi-byte option names (e.g. "café") survive intact
   --  because UTF-8 is a lossless encoding for every Character_Type value.
   function To_Lower_UTF_8 (S : String_Type) return String is
   begin
      return As_UTF_8 (To_Lower (S));
   end To_Lower_UTF_8;

   --  Strip option prefix (-- or -) from an option string.
   --  Returned as UTF-8 bytes so multi-byte names round-trip unchanged.
   function Strip_Prefix (Option : String_Type) return String is
      Len : constant Natural := Length (Option);
   begin
      if Len >= 2 and then Element (Option, 1) = '-' and then Element (Option, 2) = '-' then
         return As_UTF_8 (Slice (Option, 3, Len));
      elsif Len >= 1 and then Element (Option, 1) = '-' then
         return As_UTF_8 (Slice (Option, 2, Len));
      else
         return As_UTF_8 (Option);
      end if;
   end Strip_Prefix;

   --  Get prefix (-- or -) from an option string
   function Get_Prefix (Option : String_Type) return String is
      Len : constant Natural := Length (Option);
   begin
      if Len >= 2 and then Element (Option, 1) = '-' and then Element (Option, 2) = '-' then
         return "--";
      elsif Len >= 1 and then Element (Option, 1) = '-' then
         return "-";
      else
         return "";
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
      L_Len : constant Natural := Length (Left);
      R_Len : constant Natural := Length (Right);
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

      --  Operate in the byte domain via UTF-8 (not Latin-1) so multi-byte
      --  names like "café" are preserved end-to-end. Distance is then a
      --  byte-edit distance, not a code-point distance; thresholds
      --  Max_Distance / Max_String_Length stay in bytes.
      return String_Levenshtein (As_UTF_8 (Left), As_UTF_8 (Right));
   end Edit_Distance;

   function Edit_Distance_Case_Insensitive (Left, Right : String_Type) return Natural is
   begin
      return String_Levenshtein (To_Lower_UTF_8 (Left), To_Lower_UTF_8 (Right));
   end Edit_Distance_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Command Suggestions Implementation
   ---------------------------------------------------------------------------

   function Suggest_Command (Input : String_Type; Valid_Commands : String_Array) return Suggestion_Array is
      Buffer   : Suggestion_Buffer := Empty_Buffer;
      Count    : Natural;
      Distance : Natural;
   begin
      --  Compare input against each valid command (case-insensitive)
      for I in Valid_Commands'Range loop
         Distance := Edit_Distance_Case_Insensitive (Input, Valid_Commands (I));

         if Distance <= Max_Distance then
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
      Input_Bare   : constant String := Strip_Prefix (Input);
      Input_Prefix : constant String := Get_Prefix (Input);
   begin
      --  Compare input against each valid option
      for I in Valid_Options'Range loop
         declare
            Option_Bare   : constant String := Strip_Prefix (Valid_Options (I));
            Option_Prefix : constant String := Get_Prefix (Valid_Options (I));
         begin
            --  Compare the bare option names (without prefixes), case-insensitive.
            --  Strip_Prefix returns UTF-8 byte strings; To_String_Type re-lifts
            --  them as Latin-1 (lossy on multi-byte names), but both inputs take
            --  the exact same lossy transformation, so the byte-domain Levenshtein
            --  distance between them stays comparable.
            Distance :=
              String_Levenshtein
                (To_Lower_UTF_8 (To_String_Type (Input_Bare)),
                 To_Lower_UTF_8 (To_String_Type (Option_Bare)));

            --  Prefer same-prefix matches by adding penalty for different prefixes
            if Input_Prefix /= Option_Prefix and then Input_Prefix'Length > 0 and then Option_Prefix'Length > 0 then
               --  Add small penalty for prefix mismatch (but still consider it)
               if Distance < Natural'Last then
                  Distance := Distance + 1;
               end if;
            end if;

            if Distance <= Max_Distance then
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
