-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;
with Distance.Textual.Damerau_Levenshtein;

package body Aclida.CLI.Suggestions is

   --  Instantiate Levenshtein distance for standard strings
   function String_Levenshtein is new Distance.Textual.Damerau_Levenshtein
     (Index_Type   => Positive,
      Element_Type => Character,
      Text_Type    => String,
      Max_Length   => Max_String_Length);

   ---------------------------------------------------------------------------
   --  Internal Types and Constants
   ---------------------------------------------------------------------------

   --  Internal buffer for collecting and sorting suggestions
   subtype Suggestion_Buffer is Suggestion_Array (1 .. Max_Suggestions);

   Empty_Buffer : constant Suggestion_Buffer :=
     (others => No_Suggestion);

   ---------------------------------------------------------------------------
   --  Internal Procedures
   ---------------------------------------------------------------------------

   --  Insert a suggestion into a sorted buffer, maintaining sort order by distance.
   --  Only inserts if the suggestion is better than existing ones.
   procedure Insert_Sorted
     (Buffer : in out Suggestion_Buffer;
      Item   : Suggestion)
   is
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

   --  Convert string to lowercase for case-insensitive comparison
   function To_Lower (S : String) return String is
      Result : String := S;
   begin
      for I in Result'Range loop
         Result (I) := Ada.Characters.Handling.To_Lower (Result (I));
      end loop;
      return Result;
   end To_Lower;

   --  Strip option prefix (-- or -) from an option string
   function Strip_Prefix (Option : String) return String is
   begin
      if Option'Length >= 2 and then Option (Option'First .. Option'First + 1) = "--" then
         return Option (Option'First + 2 .. Option'Last);
      elsif Option'Length >= 1 and then Option (Option'First) = '-' then
         return Option (Option'First + 1 .. Option'Last);
      else
         return Option;
      end if;
   end Strip_Prefix;

   --  Get prefix (-- or -) from an option string
   function Get_Prefix (Option : String) return String is
   begin
      if Option'Length >= 2 and then Option (Option'First .. Option'First + 1) = "--" then
         return "--";
      elsif Option'Length >= 1 and then Option (Option'First) = '-' then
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

   function Edit_Distance (Left, Right : String) return Natural is
   begin
      --  Handle edge cases
      if Left'Length = 0 then
         return Right'Length;
      elsif Right'Length = 0 then
         return Left'Length;
      elsif Left'Length > Max_String_Length or else Right'Length > Max_String_Length then
         --  Return maximum for strings exceeding our limit
         return Natural'Last;
      elsif abs (Left'Length - Right'Length) > Max_Distance then
         --  Length difference alone exceeds max distance, skip expensive calculation
         return Natural'Last;
      end if;

      return String_Levenshtein (Left, Right);
   end Edit_Distance;

   function Edit_Distance_Case_Insensitive (Left, Right : String) return Natural is
   begin
      return Edit_Distance (To_Lower (Left), To_Lower (Right));
   end Edit_Distance_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Command Suggestions Implementation
   ---------------------------------------------------------------------------

   function Suggest_Command
     (Input          : String;
      Valid_Commands : String_Array) return Suggestion_Array
   is
      Buffer   : Suggestion_Buffer := Empty_Buffer;
      Count    : Natural;
      Distance : Natural;
   begin
      --  Compare input against each valid command (case-insensitive)
      for I in Valid_Commands'Range loop
         declare
            Command_Str : constant String := To_String (Valid_Commands (I));
         begin
            Distance := Edit_Distance_Case_Insensitive (Input, Command_Str);

            if Distance <= Max_Distance then
               Insert_Sorted (Buffer, (Name     => Valid_Commands (I),
                                       Distance => Distance));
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
   end Suggest_Command;

   function Suggest_Command
     (Input          : Unbounded_String;
      Valid_Commands : String_Array) return Suggestion_Array
   is
   begin
      return Suggest_Command (To_String (Input), Valid_Commands);
   end Suggest_Command;

   ---------------------------------------------------------------------------
   --  Option Suggestions Implementation
   ---------------------------------------------------------------------------

   function Suggest_Option
     (Input         : String;
      Valid_Options : String_Array) return Suggestion_Array
   is
      Buffer       : Suggestion_Buffer := Empty_Buffer;
      Count        : Natural;
      Distance     : Natural;
      Input_Bare   : constant String := Strip_Prefix (Input);
      Input_Prefix : constant String := Get_Prefix (Input);
   begin
      --  Compare input against each valid option
      for I in Valid_Options'Range loop
         declare
            Option_Str    : constant String := To_String (Valid_Options (I));
            Option_Bare   : constant String := Strip_Prefix (Option_Str);
            Option_Prefix : constant String := Get_Prefix (Option_Str);
         begin
            --  Compare the bare option names (without prefixes), case-insensitive
            Distance := Edit_Distance_Case_Insensitive (Input_Bare, Option_Bare);

            --  Prefer same-prefix matches by adding penalty for different prefixes
            if Input_Prefix /= Option_Prefix and then
               Input_Prefix'Length > 0 and then Option_Prefix'Length > 0
            then
               --  Add small penalty for prefix mismatch (but still consider it)
               if Distance < Natural'Last then
                  Distance := Distance + 1;
               end if;
            end if;

            if Distance <= Max_Distance then
               Insert_Sorted (Buffer, (Name     => Valid_Options (I),
                                       Distance => Distance));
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

   function Suggest_Option
     (Input         : Unbounded_String;
      Valid_Options : String_Array) return Suggestion_Array
   is
   begin
      return Suggest_Option (To_String (Input), Valid_Options);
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
      if Suggestions'Length > 0 and then
         Suggestions (Suggestions'First).Distance <= Max_Distance
      then
         return Suggestions (Suggestions'First);
      else
         return No_Suggestion;
      end if;
   end Best_Suggestion;

end Aclida.CLI.Suggestions;
