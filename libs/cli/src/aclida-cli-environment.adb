-------------------------------------------------------------------------------
--  Aclida.CLI.Environment - Environment Variable Access Helper
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body for Aclida.CLI.Environment.
--
--  Environment access is delegated to the public anystrings env API
--  (`String_Types.Get_Env`, `String_Types.Env_Exists`).  Aclida never calls
--  Ada.Environment_Variables directly, so all env names and values stay
--  in `String_Type` throughout the resolution pipeline.

pragma SPARK_Mode (Off);

with Ada.Characters.Handling;
with String_Types.Environment;

package body Aclida.CLI.Environment is

   ---------------------------------------------------------------------------
   --  Derive_Env_Name
   ---------------------------------------------------------------------------

   function Derive_Env_Name (Long_Name : String_Type; Prefix : String_Type) return String_Type is
      Raw_Name : constant String := To_Latin_1 (Long_Name);
      Result   : String (Raw_Name'Range);
   begin
      if Is_Empty (Long_Name) then
         return Empty_String;
      end if;

      --  Upper-case and replace '-' with '_'
      for I in Raw_Name'Range loop
         if Raw_Name (I) = '-' then
            Result (I) := '_';
         else
            Result (I) := Ada.Characters.Handling.To_Upper (Raw_Name (I));
         end if;
      end loop;

      if Is_Empty (Prefix) then
         return To_String_Type (Result);
      else
         return Prefix & To_String_Type ("_") & To_String_Type (Result);
      end if;
   end Derive_Env_Name;

   ---------------------------------------------------------------------------
   --  Read
   ---------------------------------------------------------------------------

   function Read (Name : String_Type) return Env_Reading is
   begin
      --  Env boundary: anystrings public API.  Names and values stay in
      --  String_Type so the rest of the parser pipeline never has to
      --  Latin_1-decode environment data.
      if not String_Types.Environment.Env_Exists (Name) then
         return (Source => Unset, Value => Empty_String);
      end if;

      declare
         Value : constant String_Type := String_Types.Environment.Get_Env (Name);
      begin
         if Length (Value) = 0 then
            return (Source => Empty, Value => Empty_String);
         else
            return (Source => Present, Value => Value);
         end if;
      end;
   end Read;

   ---------------------------------------------------------------------------
   --  Decode_Multi_Value
   ---------------------------------------------------------------------------

   function Decode_Multi_Value
     (Raw : String_Type; Delimiter : Character_Type) return Aclida.CLI.Arguments.String_Type_Vectors.Vector
   is
      use Aclida.CLI.Arguments.String_Type_Vectors;
      Raw_Str      : constant String := To_Latin_1 (Raw);
      Delimiter_L1 : constant Character := Character'Val (Character_Type'Pos (Delimiter));
      Result       : Vector;
      Start        : Positive := Raw_Str'First;
   begin
      --  Stub: delimiter-based splitting (no shell whitespace, no ++ semantics)
      for I in Raw_Str'Range loop
         if Raw_Str (I) = Delimiter_L1 then
            Append (Result, To_String_Type (Raw_Str (Start .. I - 1)));
            Start := I + 1;
         end if;
      end loop;
      Append (Result, To_String_Type (Raw_Str (Start .. Raw_Str'Last)));
      return Result;
   end Decode_Multi_Value;

   ---------------------------------------------------------------------------
   --  Resolve_Effective_Name
   ---------------------------------------------------------------------------

   function Resolve_Effective_Name
     (Long_Name : String_Type; Prefix : String_Type; Env_Name : String_Type; Env_Is_Explicit : Boolean)
      return String_Type is
   begin
      if Env_Is_Explicit then
         return Env_Name;
      end if;

      if Is_Empty (Long_Name) or else Is_Empty (Prefix) then
         return Empty_String;
      end if;

      return Derive_Env_Name (Long_Name, Prefix);
   end Resolve_Effective_Name;

end Aclida.CLI.Environment;
