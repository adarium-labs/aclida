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
--  all env names and values stay in `String_Type` throughout the resolution pipeline.

with Aclida.CLI.Env_Reader;
with Aclida.CLI.Ingress;

package body Aclida.CLI.Environment
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Derive_Env_Name
   ---------------------------------------------------------------------------

   function Derive_Env_Name (Long_Name : String_Type; Prefix : String_Type) return String_Type is
      Dash       : constant Character_Type := Character_Type'Val (Character'Pos ('-'));
      Underscore : constant Character_Type := Character_Type'Val (Character'Pos ('_'));
      Upper_Name : constant String_Type := To_Upper (Long_Name);
      Result     : String_Type := Empty_String;
   begin
      if Is_Empty (Long_Name) then
         return Empty_String;
      end if;

      --  Replace '-' with '_' code-point by code-point.  To_Upper
      --  already handles the letter-casing.
      for I in 1 .. Length (Upper_Name) loop
         pragma Loop_Invariant (Length (Result) = I - 1);
         declare
            C : constant Character_Type := Element (Upper_Name, I);
         begin
            if C = Dash then
               Result := Result & Underscore;
            else
               Result := Result & C;
            end if;
         end;
      end loop;

      if Is_Empty (Prefix) then
         return Result;
      else
         return Prefix & To_String_Type ("_") & Result;
      end if;
   end Derive_Env_Name;

   ---------------------------------------------------------------------------
   --  Read
   ---------------------------------------------------------------------------

   function Read (Name : String_Type) return Env_Reading is
   begin
      --  The ingress limit of the process (Aclida.CLI.Ingress.Argv_Limit): Aclida.CLI.Env_Reader.
      return Aclida.CLI.Env_Reader.Read_With_Limit (Name, Aclida.CLI.Ingress.Argv_Limit);
   end Read;

   ---------------------------------------------------------------------------
   --  Decode_Multi_Value
   ---------------------------------------------------------------------------

   function Decode_Multi_Value
     (Raw : String_Type; Delimiter : Character_Type) return Aclida.CLI.Arguments.String_Type_Vectors.Vector
   is
      use Aclida.CLI.Arguments.String_Type_Vectors;
      Result : Vector;
      Start  : Positive := 1;
      N      : constant Natural := Length (Raw);

      function Segment (From : Positive; To : Natural) return String_Type
      is (if To < From then Empty_String else Slice (Raw, From, To))
      with Pre => From - 1 <= N and then To <= N;
   begin
      --  Stub: delimiter-based splitting (no shell whitespace, no ++ semantics).
      --  Walk the String_Type code-point by code-point so the function
      --  stays Standard.String-free.
      for I in 1 .. N loop
         if Element (Raw, I) = Delimiter then
            Append (Result, Segment (Start, I - 1));
            Start := I + 1;
         end if;
         pragma Loop_Invariant (Start in 1 .. I + 1);
         pragma Loop_Invariant (Natural (Length (Result)) <= I);
      end loop;
      Append (Result, Segment (Start, N));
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
