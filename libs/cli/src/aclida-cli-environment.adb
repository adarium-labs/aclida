-------------------------------------------------------------------------------
--  Aclida.CLI.Environment - Environment Variable Access Helper
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body for Aclida.CLI.Environment.
--
--  Environment access goes through the SPARK ingress seam (Aclida.CLI.Env_Reader,
--  Aclida.OS_Ingress).  Aclida never calls Ada.Environment_Variables directly, so
--  all env names stay in UTF-8 throughout the resolution pipeline.

with Ada.Containers;
with Aclida.CLI.Env_Reader;
with Aclida.CLI.Boundary_Cuts;
with Aclida.CLI.Ingress;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Lemmas;

package body Aclida.CLI.Environment
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Ghost lemmas (proof only, never compiled)
   ---------------------------------------------------------------------------

   --  The concatenation of two texts is well-formed.
   procedure Lemma_Join (Left, Right : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Left'First = 1 and then Left'Length > 0 and then Right'Length <= Natural'Last - Left'Length,
     Post   => Aclida.UTF_8.Is_Well_Formed (Left & Right)
   is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Left, Right);
   end Lemma_Join;

   --  In a well-formed text, the octet after a sequence starts the next sequence.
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

   ---------------------------------------------------------------------------
   --  Join
   ---------------------------------------------------------------------------

   --  The concatenation of two texts as a text: kept in a unit of its own, so that its proof does not
   --  carry the context of the callers.
   function Join (Left, Right : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Pre  => Left'First = 1 and then Left'Length > 0 and then Right'Length <= Natural'Last - Left'Length,
     Post => Join'Result'First = 1 and then Join'Result'Length = Left'Length + Right'Length
   is
   begin
      Lemma_Join (Left, Right);
      return Left & Right;
   end Join;

   ---------------------------------------------------------------------------
   --  Derive_Env_Name
   ---------------------------------------------------------------------------

   function Derive_Env_Name
     (Long_Name : Aclida.UTF_8.UTF_8_String; Prefix : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      --  Full Unicode upper-case mapping of the name (llr_18_env_prefix_binding: straße -> STRASSE).
      Upper_Name : String := Aclida.UTF_8.Case_Mapping.Case_Map (Long_Name, True);
   begin
      if Long_Name'Length = 0 then
         return "";
      end if;

      --  Replace '-' with '_' octet by octet: '-' is ASCII, so it never belongs to a multi-byte sequence.
      for I in Upper_Name'Range loop
         if Upper_Name (I) = '-' then
            Upper_Name (I) := '_';
         end if;
      end loop;

      --  The mapping of a well-formed name is well-formed, and To_Well_Formed returns it unchanged: it
      --  puts the text on the UTF_8_String contract, with a size bounded by three times its input.
      declare
         Mapped : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8.Substitution.To_Well_Formed (Upper_Name);
      begin
         if Prefix'Length = 0 then
            return Mapped;
         end if;

         declare
            --  The prefix with lower bound 1, so that the result length is the sum of the lengths.
            Head : constant String (1 .. Prefix'Length) := Prefix;
         begin
            Aclida.CLI.Boundary_Cuts.Lemma_Same_Content (Head, Prefix);
            declare
               Head_Text : constant Aclida.UTF_8.UTF_8_String := Head;
            begin
               return Join (Join (Head_Text, "_"), Mapped);
            end;
         end;
      end;
   end Derive_Env_Name;

   ---------------------------------------------------------------------------
   --  Read
   ---------------------------------------------------------------------------

   function Read (Name : Aclida.UTF_8.UTF_8_String) return Env_Reading is
   begin
      --  The ingress limit of the process (Aclida.CLI.Ingress.Argv_Limit): Aclida.CLI.Env_Reader.
      return Aclida.CLI.Env_Reader.Read_With_Limit (Name, Aclida.CLI.Ingress.Argv_Limit);
   end Read;

   ---------------------------------------------------------------------------
   --  Decode_Multi_Value
   ---------------------------------------------------------------------------

   function Delimiter_Octets (Delimiter : Character) return Aclida.UTF_8.UTF_8_String
   with Post => Delimiter_Octets'Result'First = 1 and then Delimiter_Octets'Result'Length in 1 .. 2
   is
   begin
      --  The UTF-8 encoding of the code point: one octet below 128, two octets for Latin-1 128 .. 255.
      if Character'Pos (Delimiter) < 16#80# then
         return [1 => Delimiter];
      else
         return
           [1 => Character'Val (16#C0# + Character'Pos (Delimiter) / 16#40#),
            2 => Character'Val (16#80# + Character'Pos (Delimiter) mod 16#40#)];
      end if;
   end Delimiter_Octets;

   --  The octets Low + 1 .. High of Text, between two sequence boundaries, as a text (empty when Low = High).
   function Segment (Text : Aclida.UTF_8.UTF_8_String; Low, High : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       Low <= High
       and then High <= Text'Length
       and then Aclida.CLI.Boundary_Cuts.Is_Boundary (Text, Low)
       and then Aclida.CLI.Boundary_Cuts.Is_Boundary (Text, High)
   is
   begin
      if Low = High then
         return "";
      else
         return Aclida.CLI.Boundary_Cuts.Cut (Text, Low, High);
      end if;
   end Segment;

   function Decode_Multi_Value
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiter : Character) return Aclida.Containers.String_Vectors.Vector
   is
      use type Ada.Containers.Count_Type;

      Delim  : constant Aclida.UTF_8.UTF_8_String := Delimiter_Octets (Delimiter);
      Width  : constant Positive := Delim'Length;
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Raw'Length + 1));

      --  Zero-based offsets in Raw: Offset is the sequence being read, Start the first octet of the
      --  segment being built.
      Offset : Natural := 0;
      Start  : Natural := 0;
   begin
      if Raw'Length = 0 then
         Aclida.Containers.String_Vectors.Append (Result, "");
         return Result;
      end if;

      --  Raw is read one well-formed sequence at a time. The delimiter is a whole sequence, so a match
      --  starts a sequence of Raw and each cut lies on a sequence boundary: every segment is
      --  well-formed UTF-8. The offsets stay below Raw'Length, so no index overflows.
      Aclida.CLI.Boundary_Cuts.Lemma_Boundary_At_Start (Raw);
      loop
         pragma
           Loop_Invariant
             (Offset < Raw'Length
                and then Start <= Offset
                and then Aclida.UTF_8.Sequence_Width_At (Raw, Offset) > 0
                and then Aclida.UTF_8.Sequence_Width_At (Raw, Start) > 0
                and then Aclida.Containers.String_Vectors.Length (Result) <= Ada.Containers.Count_Type (Start)
                and then Result.Capacity = Ada.Containers.Count_Type (Raw'Length + 1));
         pragma Loop_Variant (Increases => Offset);

         declare
            Step : constant Positive := Aclida.UTF_8.Sequence_Width_At (Raw, Offset);
         begin
            --  The octet after a sequence of a well-formed text starts the next sequence.
            if Offset + Step < Raw'Length then
               Lemma_Next_Start (Raw, Offset);
            end if;

            if Step = Width and then Raw (Raw'First + Offset .. Raw'First + Offset + (Width - 1)) = Delim then
               Aclida.Containers.String_Vectors.Append (Result, Segment (Raw, Start, Offset));
               Offset := Offset + Step;
               if Offset = Raw'Length then
                  --  The delimiter ends Raw: the value after it is empty.
                  Aclida.Containers.String_Vectors.Append (Result, "");
                  return Result;
               end if;
               Start := Offset;
            else
               Offset := Offset + Step;
               exit when Offset = Raw'Length;
            end if;
         end;
      end loop;
      Aclida.Containers.String_Vectors.Append (Result, Segment (Raw, Start, Raw'Length));
      return Result;
   end Decode_Multi_Value;

   ---------------------------------------------------------------------------
   --  Resolve_Effective_Name
   ---------------------------------------------------------------------------

   function Resolve_Effective_Name
     (Long_Name       : Aclida.UTF_8.UTF_8_String;
      Prefix          : Aclida.UTF_8.UTF_8_String;
      Env_Name        : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit : Boolean) return Aclida.UTF_8.UTF_8_String is
   begin
      if Env_Is_Explicit then
         return Env_Name;
      end if;

      if Long_Name'Length = 0 or else Prefix'Length = 0 then
         return "";
      end if;

      return Derive_Env_Name (Long_Name, Prefix);
   end Resolve_Effective_Name;

end Aclida.CLI.Environment;
