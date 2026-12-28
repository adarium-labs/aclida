-------------------------------------------------------------------------------
--  Aclida.CLI.Suggestions - Typo Suggestion System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-004)

with Aclida.CLI.Boundary_Cuts;
with Aclida.CLI.Damerau_Levenshtein;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Lemmas;
with Aclida.UTF_8.Case_Mapping;
with Aclida_Cli_Config;

package body Aclida.CLI.Suggestions
  with SPARK_Mode
is

   use type Aclida.UTF_8_Storage.Stored_String;

   ---------------------------------------------------------------------------
   --  Internal types and constants
   ---------------------------------------------------------------------------

   --  Internal buffer for collecting and sorting suggestions.  It is local,
   --  never caller-sized, and bounded by Suggestion_Count'Last (plan P7).
   subtype Suggestion_Buffer is Suggestion_Array (1 .. Suggestion_Count'Last);

   Empty_Buffer : constant Suggestion_Buffer := [others => No_Suggestion];

   function Name_Of (Item : Suggestion) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Name));

   function Distance_Of (Item : Suggestion) return Natural
   is (Item.Distance);

   ---------------------------------------------------------------------------
   --  UTF-8 code points (SPARK): the count, the code point at an octet offset,
   --  and the code points of a whole text.  The text is well formed
   --  (Aclida.UTF_8.UTF_8_String), so each Sequence_Width_At is 1 to 4.
   ---------------------------------------------------------------------------

   --  In a well-formed text, the offset after a sequence starts the next sequence.
   procedure Lemma_Next_Start (Text : Aclida.UTF_8.UTF_8_String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Offset < Text'Length
       and then Aclida.UTF_8.Sequence_Width_At (Text, Offset) > 0
       and then Aclida.UTF_8.Sequence_Width_At (Text, Offset) < Text'Length - Offset,
     Post   => Aclida.UTF_8.Sequence_Width_At (Text, Offset + Aclida.UTF_8.Sequence_Width_At (Text, Offset)) > 0
   is
   begin
      pragma Assert (Aclida.UTF_8.Is_Covered (Text, Offset + Aclida.UTF_8.Sequence_Width_At (Text, Offset)));
      Aclida.UTF_8_Lemmas.Lemma_Next_Sequence (Text, Offset);
   end Lemma_Next_Start;

   --  The number of code points of Text: a sequence is one to four octets.
   function Code_Point_Count (Text : Aclida.UTF_8.UTF_8_String) return Natural
   with Post => Text'Length <= 4 * Code_Point_Count'Result
   is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      Aclida.CLI.Boundary_Cuts.Lemma_Boundary_At_Start (Text);
      while Offset < Text'Length loop
         pragma
           Loop_Invariant
             (Offset <= Text'Length
                and then Count <= Offset
                and then Offset <= 4 * Count
                and then Aclida.CLI.Boundary_Cuts.Is_Boundary (Text, Offset));
         pragma Loop_Variant (Increases => Offset);
         declare
            Step : constant Positive := Aclida.UTF_8.Sequence_Width_At (Text, Offset);
         begin
            if Offset + Step < Text'Length then
               Lemma_Next_Start (Text, Offset);
            end if;
            Offset := Offset + Step;
            Count := Count + 1;
         end;
      end loop;
      return Count;
   end Code_Point_Count;

   --  The code point whose sequence starts at Offset (zero-based octet offset).
   function Code_Point_At (Text : Aclida.UTF_8.UTF_8_String; Offset : Natural) return Natural
   with Pre => Offset < Text'Length and then Aclida.UTF_8.Sequence_Width_At (Text, Offset) > 0
   is
      First : constant Natural := Aclida.UTF_8.Octet_At (Text, Offset);
   begin
      case Aclida.UTF_8.Sequence_Width_At (Text, Offset) is
         when 1      =>
            return First;

         when 2      =>
            return (First - 16#C0#) * 16#40# + (Aclida.UTF_8.Octet_At (Text, Offset + 1) - 16#80#);

         when 3      =>
            return
              (First - 16#E0#)
              * 16#1000#
              + (Aclida.UTF_8.Octet_At (Text, Offset + 1) - 16#80#) * 16#40#
              + (Aclida.UTF_8.Octet_At (Text, Offset + 2) - 16#80#);

         when others =>
            return
              (First - 16#F0#)
              * 16#4_0000#
              + (Aclida.UTF_8.Octet_At (Text, Offset + 1) - 16#80#) * 16#1000#
              + (Aclida.UTF_8.Octet_At (Text, Offset + 2) - 16#80#) * 16#40#
              + (Aclida.UTF_8.Octet_At (Text, Offset + 3) - 16#80#);
      end case;
   end Code_Point_At;

   --  The code points of Text, one Wide_Wide_Character each.  The buffer has one
   --  place per octet, and the result is its used part (a sequence is at least
   --  one octet, so there is a place for every code point).
   function To_Wide_Text (Text : Aclida.UTF_8.UTF_8_String) return Wide_Wide_String is
      Result : Wide_Wide_String (1 .. Text'Length) := [others => Wide_Wide_Character'Val (0)];
      Offset : Natural := 0;
      Index  : Natural := 0;
   begin
      Aclida.CLI.Boundary_Cuts.Lemma_Boundary_At_Start (Text);
      while Offset < Text'Length loop
         pragma
           Loop_Invariant
             (Offset <= Text'Length
                and then Index <= Offset
                and then Aclida.CLI.Boundary_Cuts.Is_Boundary (Text, Offset));
         pragma Loop_Variant (Increases => Offset);
         declare
            Step : constant Positive := Aclida.UTF_8.Sequence_Width_At (Text, Offset);
         begin
            if Offset + Step < Text'Length then
               Lemma_Next_Start (Text, Offset);
            end if;
            Index := Index + 1;
            Result (Index) := Wide_Wide_Character'Val (Code_Point_At (Text, Offset));
            Offset := Offset + Step;
         end;
      end loop;
      return Result (1 .. Index);
   end To_Wide_Text;

   ---------------------------------------------------------------------------
   --  Internal procedures
   ---------------------------------------------------------------------------

   --  Insert a suggestion into a sorted buffer, maintaining sort order by
   --  distance.  A candidate already in the buffer is skipped (KI-029: one
   --  name once); equal distances are ordered by name (FUNC-DIAG-008).  A
   --  candidate whose distance exceeds Max_Distance is dropped.
   procedure Insert_Sorted (Buffer : in out Suggestion_Buffer; Item : Suggestion; Max_Distance : Suggestion_Distance) is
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

      --  Find insertion position (distance ascending, then name); shift the
      --  entries behind it one place down and store the item there.  No
      --  position found: the item is not kept.
      for I in Buffer'Range loop
         if Item.Distance < Buffer (I).Distance
           or else (Item.Distance = Buffer (I).Distance and then Name_Of (Item) < Name_Of (Buffer (I)))
         then
            for K in reverse Buffer'First + 1 .. Buffer'Last loop
               exit when K <= I;
               Buffer (K) := Buffer (K - 1);
            end loop;
            Buffer (I) := Item;
            return;
         end if;
      end loop;
   end Insert_Sorted;

   --  The octets of Option after its first Dropped octets, a sequence boundary: a slice of Option, so no
   --  octet is re-encoded.
   function Tail_From (Option : Aclida.UTF_8.UTF_8_String; Dropped : Natural) return Aclida.UTF_8.UTF_8_String
   with Pre => Dropped <= Option'Length and then Aclida.CLI.Boundary_Cuts.Is_Boundary (Option, Dropped)
   is
   begin
      if Dropped = Option'Length then
         return "";
      end if;
      return Aclida.CLI.Boundary_Cuts.Cut (Option, Dropped, Option'Length);
   end Tail_From;

   --  Strip option prefix ("--" or "-") from an option text.
   function Strip_Prefix (Option : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if Option'Length >= 2 and then Option (Option'First) = '-' and then Option (Option'First + 1) = '-' then
         Aclida.CLI.Boundary_Cuts.Lemma_Boundary_After_ASCII (Option, 1);
         return Tail_From (Option, 2);
      elsif Option'Length >= 1 and then Option (Option'First) = '-' then
         Aclida.CLI.Boundary_Cuts.Lemma_Boundary_After_ASCII (Option, 0);
         return Tail_From (Option, 1);
      else
         return Option;
      end if;
   end Strip_Prefix;

   --  Get prefix ("--" or "-") from an option text; "" otherwise.
   function Get_Prefix (Option : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if Option'Length >= 2 and then Option (Option'First) = '-' and then Option (Option'First + 1) = '-' then
         return "--";
      elsif Option'Length >= 1 and then Option (Option'First) = '-' then
         return "-";
      else
         return "";
      end if;
   end Get_Prefix;

   ---------------------------------------------------------------------------
   --  Core distance functions
   ---------------------------------------------------------------------------

   --  Lengths are taken in code points first, so an over-cap input is never
   --  decoded: the decoding below only runs for inputs within
   --  Max_Suggestion_Input_Length.  The post-decoding test repeats the cap for
   --  the prover; the two counts agree because a code point decodes to one
   --  Wide_Wide_Character.
   function Edit_Distance (Left, Right : Aclida.UTF_8.UTF_8_String) return Natural is
      L_Len : constant Natural := Code_Point_Count (Left);
      R_Len : constant Natural := Code_Point_Count (Right);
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

      declare
         WW_Left  : constant Wide_Wide_String := To_Wide_Text (Left);
         WW_Right : constant Wide_Wide_String := To_Wide_Text (Right);
      begin
         if WW_Left'Length > Aclida_Cli_Config.Max_Suggestion_Input_Length
           or else WW_Right'Length > Aclida_Cli_Config.Max_Suggestion_Input_Length
         then
            return Natural'Last;
         end if;
         return Aclida.CLI.Damerau_Levenshtein.Optimal_String_Alignment (WW_Left, WW_Right);
      end;
   end Edit_Distance;

   --  The simple lower-case form of a text.  Simple_Lower keeps the length of its argument and maps well-formed
   --  text to well-formed text, so To_Well_Formed returns it unchanged.
   function Lower (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (Aclida.UTF_8.Case_Mapping.Simple_Lower (Text)))
   with Pre => Text'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   function Edit_Distance_Case_Insensitive (Left, Right : Aclida.UTF_8.UTF_8_String) return Natural is
      L_Len : constant Natural := Code_Point_Count (Left);
      R_Len : constant Natural := Code_Point_Count (Right);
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

      declare
         WW_Left  : constant Wide_Wide_String := To_Wide_Text (Lower (Left));
         WW_Right : constant Wide_Wide_String := To_Wide_Text (Lower (Right));
      begin
         if WW_Left'Length > Aclida_Cli_Config.Max_Suggestion_Input_Length
           or else WW_Right'Length > Aclida_Cli_Config.Max_Suggestion_Input_Length
         then
            return Natural'Last;
         end if;
         return Aclida.CLI.Damerau_Levenshtein.Optimal_String_Alignment (WW_Left, WW_Right);
      end;
   end Edit_Distance_Case_Insensitive;

   --  The greatest distance kept for an input: a third of its length in code
   --  points, at least 1, at most Max_Distance (KI-035 point 3).  A
   --  Max_Distance of 0 is handled by the callers before this is reached.
   --  @relation(FUNC-DIAG-008)
   function Distance_Limit (Input : Aclida.UTF_8.UTF_8_String; Max_Distance : Suggestion_Distance) return Natural
   is (Natural'Min (Max_Distance, Natural'Max (1, Code_Point_Count (Input) / 3)));

   ---------------------------------------------------------------------------
   --  Private collection helpers
   --
   --  The bodies are SPARK (policy filtering, bounded-buffer insertion and
   --  counting) and prove their Count bound directly.  The edit distance
   --  (Edit_Distance_Case_Insensitive) is SPARK and delegates to the proved
   --  Aclida.CLI.Damerau_Levenshtein.  Both loop over the candidates, hence
   --  Always_Terminates.
   ---------------------------------------------------------------------------

   --  Collect the candidates of Valid kept for Input into Buffer, nearest
   --  first; Count is the number of candidates kept.
   procedure Collect_Command
     (Input        : Aclida.UTF_8.UTF_8_String;
      Valid        : Aclida.Containers.String_Vectors.Vector;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   with Always_Terminates, Post => Count <= Suggestion_Count'Last;

   --  Same for option names, comparing the bare names and charging one
   --  edit for a prefix mismatch.
   procedure Collect_Option
     (Input        : Aclida.UTF_8.UTF_8_String;
      Valid        : Aclida.Containers.String_Vectors.Vector;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   with Always_Terminates, Post => Count <= Suggestion_Count'Last;

   procedure Collect_Command
     (Input        : Aclida.UTF_8.UTF_8_String;
      Valid        : Aclida.Containers.String_Vectors.Vector;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   is
      Distance : Natural;
      Limit    : constant Natural := Distance_Limit (Input, Max_Distance);
   begin
      Buffer := Empty_Buffer;
      Count := 0;
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Valid)) loop
         declare
            Candidate : constant Aclida.UTF_8.UTF_8_String := Aclida.Containers.String_Vectors.Element (Valid, I);
         begin
            Distance := Edit_Distance_Case_Insensitive (Input, Candidate);
            if Distance <= Limit then
               Insert_Sorted
                 (Buffer, (Name => Aclida.UTF_8_Storage.To_Stored (Candidate), Distance => Distance), Max_Distance);
            end if;
         end;
      end loop;
      for I in Buffer'Range loop
         pragma Loop_Invariant (Count <= I - Buffer'First);
         if Buffer (I).Distance <= Max_Distance then
            Count := Count + 1;
         end if;
      end loop;
   end Collect_Command;

   procedure Collect_Option
     (Input        : Aclida.UTF_8.UTF_8_String;
      Valid        : Aclida.Containers.String_Vectors.Vector;
      Max_Distance : Suggestion_Distance;
      Buffer       : out Suggestion_Buffer;
      Count        : out Natural)
   is
      Distance     : Natural;
      Input_Bare   : constant Aclida.UTF_8.UTF_8_String := Strip_Prefix (Input);
      Input_Prefix : constant Aclida.UTF_8.UTF_8_String := Get_Prefix (Input);
      Limit        : constant Natural := Distance_Limit (Input_Bare, Max_Distance);
   begin
      Buffer := Empty_Buffer;
      Count := 0;
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Valid)) loop
         declare
            Option        : constant Aclida.UTF_8.UTF_8_String := Aclida.Containers.String_Vectors.Element (Valid, I);
            Option_Bare   : constant Aclida.UTF_8.UTF_8_String := Strip_Prefix (Option);
            Option_Prefix : constant Aclida.UTF_8.UTF_8_String := Get_Prefix (Option);
         begin
            Distance := Edit_Distance_Case_Insensitive (Input_Bare, Option_Bare);
            if Distance <= Limit then
               if Input_Prefix /= Option_Prefix and then Input_Prefix'Length > 0 and then Option_Prefix'Length > 0 then
                  Distance := Distance + 1;
               end if;
               Insert_Sorted
                 (Buffer, (Name => Aclida.UTF_8_Storage.To_Stored (Option), Distance => Distance), Max_Distance);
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
     (Input          : Aclida.UTF_8.UTF_8_String;
      Valid_Commands : Aclida.Containers.String_Vectors.Vector;
      Policy         : Suggestion_Policy := Default_Suggestion_Policy) return Suggestion_Array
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
     (Input         : Aclida.UTF_8.UTF_8_String;
      Valid_Options : Aclida.Containers.String_Vectors.Vector;
      Policy        : Suggestion_Policy := Default_Suggestion_Policy) return Suggestion_Array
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
