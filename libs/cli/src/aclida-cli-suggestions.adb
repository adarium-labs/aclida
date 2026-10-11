-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-004)

with Distance.Textual.Damerau_Levenshtein;
with Aclida_Cli_Config;

package body Aclida.CLI.Suggestions
  with SPARK_Mode
is

   --  Damerau-Levenshtein at the Unicode code-point level: each
   --  Wide_Wide_Character is exactly one code-point, so the returned
   --  distance counts character edits (insert / delete / substitute /
   --  transpose), not byte edits.  The generic capacity is the Alire
   --  configuration variable Max_Suggestion_Input_Length (llr_19_config.10).
   function WW_Damerau_Levenshtein is new
     Distance.Textual.Damerau_Levenshtein
       (Index_Type   => Positive,
        Element_Type => Wide_Wide_Character,
        Text_Type    => Wide_Wide_String,
        Max_Length   => Aclida_Cli_Config.Max_Suggestion_Input_Length);

   ---------------------------------------------------------------------------
   --  Internal types and constants
   ---------------------------------------------------------------------------

   --  Internal buffer for collecting and sorting suggestions.  It is local,
   --  never caller-sized, and bounded by Suggestion_Count'Last (plan P7).
   subtype Suggestion_Buffer is Suggestion_Array (1 .. Suggestion_Count'Last);

   Empty_Buffer : constant Suggestion_Buffer := [others => No_Suggestion];

   ---------------------------------------------------------------------------
   --  Internal procedures
   ---------------------------------------------------------------------------

   --  Insert a suggestion into a sorted buffer, maintaining sort order by
   --  distance.  A candidate already in the buffer is skipped (KI-029: one
   --  name once); equal distances are ordered by name (FUNC-DIAG-008).  A
   --  candidate whose distance exceeds Max_Distance is dropped.
   procedure Insert_Sorted (Buffer : in out Suggestion_Buffer; Item : Suggestion; Max_Distance : Suggestion_Distance) is
      Insert_Pos : Natural := 0;
   begin
      --  Skip if distance exceeds the policy threshold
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
         for I in reverse Insert_Pos + 1 .. Buffer'Last loop
            Buffer (I) := Buffer (I - 1);
         end loop;
         Buffer (Insert_Pos) := Item;
      end if;
   end Insert_Sorted;

   --  Strip option prefix ("--" or "-") from an option string.  Preserves
   --  String_Type representation end-to-end; no byte-level re-encoding.
   --  SPARK-provable: only Length / Element / Slice, no third-party call.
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
   --  SPARK-provable: only Length / Element / To_String_Type, no third-party call.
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

   ---------------------------------------------------------------------------
   --  Core distance functions
   ---------------------------------------------------------------------------

   function Edit_Distance (Left, Right : String_Type) return Natural with SPARK_Mode => Off is
      WW_Left  : constant Wide_Wide_String := To_Wide_Wide_String (Left);
      WW_Right : constant Wide_Wide_String := To_Wide_Wide_String (Right);
      L_Len    : constant Natural := WW_Left'Length;
      R_Len    : constant Natural := WW_Right'Length;
   begin
      if L_Len = 0 then
         return R_Len;
      elsif R_Len = 0 then
         return L_Len;
      elsif L_Len > Aclida_Cli_Config.Max_Suggestion_Input_Length
        or else R_Len > Aclida_Cli_Config.Max_Suggestion_Input_Length
      then
         return Natural'Last;
      elsif abs (L_Len - R_Len) > Suggestion_Distance'Last then
         --  Length difference alone exceeds the maximum keepable distance.
         return Natural'Last;
      end if;

      return WW_Damerau_Levenshtein (WW_Left, WW_Right);
   end Edit_Distance;

   function Edit_Distance_Case_Insensitive (Left, Right : String_Type) return Natural with SPARK_Mode => Off is
      WW_Left  : constant Wide_Wide_String := To_Wide_Wide_String (To_Lower (Left));
      WW_Right : constant Wide_Wide_String := To_Wide_Wide_String (To_Lower (Right));
      L_Len    : constant Natural := WW_Left'Length;
      R_Len    : constant Natural := WW_Right'Length;
   begin
      if L_Len = 0 then
         return R_Len;
      elsif R_Len = 0 then
         return L_Len;
      elsif L_Len > Aclida_Cli_Config.Max_Suggestion_Input_Length
        or else R_Len > Aclida_Cli_Config.Max_Suggestion_Input_Length
      then
         return Natural'Last;
      elsif abs (L_Len - R_Len) > Suggestion_Distance'Last then
         return Natural'Last;
      end if;
      return WW_Damerau_Levenshtein (WW_Left, WW_Right);
   end Edit_Distance_Case_Insensitive;

   --  The greatest distance kept for an input: a third of its length in code
   --  points, at least 1, at most Max_Distance (KI-035 point 3).  A
   --  Max_Distance of 0 is handled by the callers before this is reached.
   --  @relation(FUNC-DIAG-008)
   function Distance_Limit (Input : String_Type; Max_Distance : Suggestion_Distance) return Natural
   is (Natural'Min (Max_Distance, Natural'Max (1, To_Wide_Wide_String (Input)'Length / 3)));

   --  Edit-distance computation is the ONLY part of the suggestion engine
   --  excluded from proof: Edit_Distance and
   --  Edit_Distance_Case_Insensitive call the third-party
   --  Distance.Textual.Damerau_Levenshtein generic, whose body lives outside
   --  this crate's proof scope.  Their declarations stay in SPARK (the
   --  package spec is SPARK_Mode On) and promise no more than the Natural
   --  result type, so the proved collectors below assume nothing about the
   --  returned value.

   ---------------------------------------------------------------------------
   --  Private collection helpers
   --
   --  The bodies are SPARK (policy filtering, bounded-buffer insertion and
   --  counting) and prove their Count bound directly; the only excluded call
   --  is the case-insensitive edit distance
   --  (Edit_Distance_Case_Insensitive), whose Off body wraps the
   --  third-party Distance generic with a contract that claims nothing
   --  beyond the Natural result.  Both loop over two bounded arrays, hence
   --  Always_Terminates.
   ---------------------------------------------------------------------------

   --  Collect the candidates of Valid kept for Input into Buffer, nearest
   --  first; Count is the number of candidates kept.
   procedure Collect_Command
     (Input        : String_Type;
      Valid        : String_Array;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   with Always_Terminates, Post => Count <= Suggestion_Count'Last;

   --  Same for option names, comparing the bare names and charging one
   --  edit for a prefix mismatch.
   procedure Collect_Option
     (Input        : String_Type;
      Valid        : String_Array;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   with Always_Terminates, Post => Count <= Suggestion_Count'Last;

   procedure Collect_Command
     (Input        : String_Type;
      Valid        : String_Array;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   is
      Distance : Natural;
      Limit    : constant Natural := Distance_Limit (Input, Max_Distance);
   begin
      Buffer := Empty_Buffer;
      Count := 0;
      for I in Valid'Range loop
         Distance := Edit_Distance_Case_Insensitive (Input, Valid (I));
         if Distance <= Limit then
            Insert_Sorted (Buffer, (Name => Valid (I), Distance => Distance), Max_Distance);
         end if;
      end loop;
      for I in Buffer'Range loop
         pragma Loop_Invariant (Count <= I - Buffer'First);
         if Buffer (I).Distance <= Max_Distance then
            Count := Count + 1;
         end if;
      end loop;
   end Collect_Command;

   procedure Collect_Option
     (Input        : String_Type;
      Valid        : String_Array;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   is
      Distance     : Natural;
      Input_Bare   : constant String_Type := Strip_Prefix (Input);
      Input_Prefix : constant String_Type := Get_Prefix (Input);
      Limit        : constant Natural := Distance_Limit (Input_Bare, Max_Distance);
   begin
      Buffer := Empty_Buffer;
      Count := 0;
      for I in Valid'Range loop
         declare
            Option_Bare   : constant String_Type := Strip_Prefix (Valid (I));
            Option_Prefix : constant String_Type := Get_Prefix (Valid (I));
         begin
            Distance := Edit_Distance_Case_Insensitive (Input_Bare, Option_Bare);
            if Distance <= Limit then
               if Input_Prefix /= Option_Prefix and then Length (Input_Prefix) > 0 and then Length (Option_Prefix) > 0
               then
                  Distance := Distance + 1;
               end if;
               Insert_Sorted (Buffer, (Name => Valid (I), Distance => Distance), Max_Distance);
            end if;
         end;
      end loop;
      for I in Buffer'Range loop
         pragma Loop_Invariant (Count <= I - Buffer'First);
         if Buffer (I).Distance <= Max_Distance then
            Count := Count + 1;
         end if;
      end loop;
   end Collect_Option;

   ---------------------------------------------------------------------------
   --  Command suggestions
   ---------------------------------------------------------------------------

   function Suggest_Command
     (Input : String_Type; Valid_Commands : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
      return Suggestion_Array
   is
      Buffer : Suggestion_Buffer;
      Count  : Natural;
   begin
      if Policy.Max_Distance = 0 or else Policy.Max_Count = 0 then
         return Suggestion_Array'(1 .. 0 => No_Suggestion);
      end if;
      Collect_Command (Input, Valid_Commands, Policy.Max_Distance, Buffer, Count);
      return Buffer (1 .. Natural'Min (Count, Policy.Max_Count));
   end Suggest_Command;

   ---------------------------------------------------------------------------
   --  Option suggestions
   ---------------------------------------------------------------------------

   function Suggest_Option
     (Input : String_Type; Valid_Options : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
      return Suggestion_Array
   is
      Buffer : Suggestion_Buffer;
      Count  : Natural;
   begin
      if Policy.Max_Distance = 0 or else Policy.Max_Count = 0 then
         return Suggestion_Array'(1 .. 0 => No_Suggestion);
      end if;
      Collect_Option (Input, Valid_Options, Policy.Max_Distance, Buffer, Count);
      return Buffer (1 .. Natural'Min (Count, Policy.Max_Count));
   end Suggest_Option;

end Aclida.CLI.Suggestions;
