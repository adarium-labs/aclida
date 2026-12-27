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
with Aclida.CLI.Ingress;

package body Aclida.CLI.Environment
  with SPARK_Mode
is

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

      if Prefix'Length = 0 then
         return Upper_Name;
      else
         return Prefix & "_" & Upper_Name;
      end if;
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

   function Delimiter_Octets (Delimiter : Character) return Aclida.UTF_8.UTF_8_String is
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

   function Decode_Multi_Value
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiter : Character) return Aclida.Containers.String_Vectors.Vector
   is
      Delim  : constant Aclida.UTF_8.UTF_8_String := Delimiter_Octets (Delimiter);
      Width  : constant Positive := Delim'Length;
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Raw'Length + 1));
      Start  : Positive := Raw'First;
      I      : Positive := Raw'First;
   begin
      --  The delimiter is matched as its whole UTF-8 sequence. Its lead octet is never a continuation
      --  octet, so a match starts a sequence of Raw and each cut lies on a sequence boundary: every
      --  segment is well-formed UTF-8.
      --  Index arithmetic never leaves Raw'First .. Raw'Last: the remaining width is Raw'Last - I, and the
      --  successor is taken only below Raw'Last, so no index overflows even when Raw'Last = Positive'Last.
      loop
         exit when Raw'Last - I < Width - 1;
         if Raw (I .. I + (Width - 1)) = Delim then
            Aclida.Containers.String_Vectors.Append (Result, Raw (Start .. I - 1));
            if Raw'Last - I = Width - 1 then
               --  The delimiter ends Raw: the value after it is empty.
               Aclida.Containers.String_Vectors.Append (Result, "");
               return Result;
            end if;
            I := I + Width;
            Start := I;
         else
            exit when I = Raw'Last;
            I := I + 1;
         end if;
      end loop;
      Aclida.Containers.String_Vectors.Append (Result, Raw (Start .. Raw'Last));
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
