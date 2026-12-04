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

with Aclida.CLI.Ingress;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;

package body Aclida.CLI.Environment
  with SPARK_Mode => Off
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
         declare
            C : constant Character_Type := Element (Upper_Name, I);
         begin
            if C = Dash then
               Result := Result & From_Character (Underscore);
            else
               Result := Result & From_Character (C);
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
      Key  : constant String := String_Types.To_UTF_8 (Name);
      Item : Aclida.OS_Ingress_Value.Environment_Value;
   begin
      --  One read of the OS state (Aclida.OS_Ingress.Read_Environment); the class and the
      --  text are then computed from that snapshot only, so they agree with each other.
      Aclida.OS_Ingress.Read_Environment (Key, Item);
      case Aclida.CLI.Env_Text.Classify_Item (Item, Aclida.CLI.Ingress.Argv_Limit) is
         when Aclida.CLI.Env_Text.Unset     =>
            return (Source => Unset, Value => Empty_String);

         when Aclida.CLI.Env_Text.Empty     =>
            return (Source => Empty, Value => Empty_String);

         when Aclida.CLI.Env_Text.Oversized =>
            return (Source => Oversized, Value => Empty_String);

         when Aclida.CLI.Env_Text.Present   =>
            return
              (Source => Present,
               Value  => To_String_Type (Aclida.CLI.Env_Text.Value_Item (Item, Aclida.CLI.Ingress.Argv_Limit)));
      end case;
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

      function Segment (From, To : Natural) return String_Type
      is (if To < From then Empty_String else Slice (Raw, From, To));
   begin
      --  Stub: delimiter-based splitting (no shell whitespace, no ++ semantics).
      --  Walk the String_Type code-point by code-point so the function
      --  stays Standard.String-free.
      for I in 1 .. N loop
         if Element (Raw, I) = Delimiter then
            Append (Result, Segment (Start, I - 1));
            Start := I + 1;
         end if;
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
