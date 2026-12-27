-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Backend - Shell Backend Interface (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

with Ada.Strings.Unbounded;

with Aclida.CLI.Completion.Shells.Ascii_Text;

package body Aclida.CLI.Completion.Shells.Backend
  with SPARK_Mode => On
is

   package Ascii_Text renames Aclida.CLI.Completion.Shells.Ascii_Text;

   --  An install path is the octets of one element of a raw-octet vector;
   --  the empty vector is the empty path.
   function Raw_Path (Path : Raw_Install_Path) return String is
   begin
      if Aclida.CLI.Native_Vectors.Length (Path.Octets) = 0 then
         return "";
      end if;
      return Aclida.CLI.Native_Vectors.Element (Path.Octets, 1);
   end Raw_Path;

   function Make_Raw_Install_Path (Raw : String) return Raw_Install_Path is
      Result : Raw_Install_Path := (Octets => Aclida.CLI.Native_Vectors.Empty_Vector);
   begin
      Aclida.CLI.Native_Vectors.Append (Result.Octets, Raw);
      return Result;
   end Make_Raw_Install_Path;

   --  ASCII line feed, built from its code position (the default install
   --  instructions are plain text).
   LF_S : constant Aclida.UTF_8.UTF_8_String := [1 => Character'Val (10)];

   --  Working bound of the join helper below: far above any bounded developer
   --  string yet far below Natural'Last.
   Max_Joined_Length : constant := 1_000_000;

   --  Saturation cap for parsed version parts; real versions are far below
   --  this, the cap only keeps the arithmetic well-defined for pathological
   --  inputs (FUNC-SHELL-001).
   Max_Version_Part : constant := 10_000;

   --  Decimal value of an ASCII digit.
   function Digit_Value (C : Character) return Natural
   is (Character'Pos (C) - Character'Pos ('0'))
   with Pre => C in '0' .. '9', Post => Digit_Value'Result <= 9;

   ---------------------------------------------------------------------------
   --  Version Parsing (FUNC-SHELL-001)
   ---------------------------------------------------------------------------

   --  Parse the leading "major[.minor]" part of a shell version string.
   --  Version inputs are the shells' own variables, ASCII by nature (e.g.
   --  "5.2.15(1)-release", "5.9", "3.7.1").  Known is False when the string
   --  carries no leading digit run, leaving Major/Minor at 0.
   procedure Parse_Major_Minor (Version : String; Major : out Natural; Minor : out Natural; Known : out Boolean) is
      Len : constant Natural := Version'Length;
      Idx : Natural := 0;
      C   : Character;
   begin
      Major := 0;
      Minor := 0;
      Known := False;

      --  Skip leading decoration (defensive; shells emit a digit first).
      while Idx < Len loop
         pragma Loop_Variant (Increases => Idx);
         C := Version (Version'First + Idx);
         exit when C in '0' .. '9';
         Idx := Idx + 1;
      end loop;

      if Idx >= Len then
         return;
      end if;

      --  Major digits.
      while Idx < Len loop
         pragma Loop_Variant (Increases => Idx);
         pragma Loop_Invariant (Major < Max_Version_Part);
         C := Version (Version'First + Idx);
         exit when C not in '0' .. '9';
         Major := Major * 10 + Digit_Value (C);
         Idx := Idx + 1;
         exit when Major >= Max_Version_Part;
      end loop;

      --  Optional ".minor" digits.
      if Idx < Len and then Version (Version'First + Idx) = '.' then
         Idx := Idx + 1;
         while Idx < Len loop
            pragma Loop_Variant (Increases => Idx);
            pragma Loop_Invariant (Minor < Max_Version_Part);
            C := Version (Version'First + Idx);
            exit when C not in '0' .. '9';
            Minor := Minor * 10 + Digit_Value (C);
            Idx := Idx + 1;
            exit when Minor >= Max_Version_Part;
         end loop;
      end if;

      Known := True;
   end Parse_Major_Minor;

   ---------------------------------------------------------------------------
   --  Identity
   ---------------------------------------------------------------------------

   function Name (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Name;

   function Display_Name (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Display_Name;

   function Usage_Example (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, App_Name);
   begin
      return "";
   end Usage_Example;

   function Aliases (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
      Result : Shell_Name_Array := Aclida.Containers.String_Vectors.Empty_Vector (0);
   begin
      --  Clear states the empty length, which the postcondition needs.
      Aclida.Containers.String_Vectors.Clear (Result);
      return Result;
   end Aliases;

   procedure Matches_Name (Self : Shell_Backend; Value : Aclida.UTF_8.UTF_8_String; Matched : out Boolean) is
      Lower : constant String := Ascii_Text.Lower (Value);
      Names : constant Shell_Name_Array := Aliases (Shell_Backend'Class (Self));
   begin
      Matched := True;
      if Lower = Ascii_Text.Lower (Name (Shell_Backend'Class (Self))) then
         return;
      end if;

      for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Names)) loop
         if Lower = Ascii_Text.Lower (Aclida.Containers.String_Vectors.Element (Names, Position)) then
            return;
         end if;
      end loop;

      Matched := False;
   end Matches_Name;

   ---------------------------------------------------------------------------
   --  Version Gate
   ---------------------------------------------------------------------------

   function Version_Meets_Minimum (Minimum : Aclida.UTF_8.UTF_8_String; Version : String_Type) return Boolean is
      --  The observed version is an environment value: raw octets.
      Clean_Min : constant String := Ascii_Text.Trim (Minimum);
      Clean_Ver : constant String := Ascii_Text.Trim (Ada.Strings.Unbounded.To_String (Version));
      Min_Major : Natural;
      Min_Minor : Natural;
      Major     : Natural;
      Minor     : Natural;
      Min_Known : Boolean;
      Known     : Boolean;
   begin
      --  Nothing to compare against, or nothing observed: the gate cannot
      --  reject what it cannot parse.
      if Clean_Min'Length = 0 or else Clean_Ver'Length = 0 then
         return True;
      end if;

      Parse_Major_Minor (Clean_Min, Min_Major, Min_Minor, Min_Known);
      Parse_Major_Minor (Clean_Ver, Major, Minor, Known);
      if not Min_Known or else not Known then
         return True;
      end if;

      return Major > Min_Major or else (Major = Min_Major and then Minor >= Min_Minor);
   end Version_Meets_Minimum;

   procedure Is_Version_Supported (Self : Shell_Backend; Version : String_Type; Supported : out Boolean) is
      --  The version is an environment value: raw octets, kept as they are.
      Clean_Ver : constant String := Ascii_Text.Trim (Ada.Strings.Unbounded.To_String (Version));
   begin
      if Clean_Ver'Length = 0 then
         --  The environment exposes no version to check: the incompatibility
         --  cannot be proven, assume the shell is capable.
         Supported := True;
      else
         Supported := Version_Meets_Minimum (Minimum_Version (Shell_Backend'Class (Self)), Version);
      end if;
   end Is_Version_Supported;

   ---------------------------------------------------------------------------
   --  Generation / Formatting Conveniences
   ---------------------------------------------------------------------------

   --  Concatenation whose result length is stated exactly, so each step of a
   --  chained assembly is a small linear-arithmetic obligation rather than one
   --  deep nested-concatenation proof.
   --  Left is first copied to bounds starting at 1, so that the range check of
   --  the concatenation and the lemma precondition read on the lengths only.
   --  Every Left of the chained assembly starts with a literal, so it is never empty.
   function Join (Left, Right : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Pre  => Left'Length <= Max_Joined_Length and then Right'Length <= Max_Joined_Length and then Left'Length > 0,
     Post => Join'Result'Length = Left'Length + Right'Length;

   procedure Lemma_Join (Left : Aclida.UTF_8.UTF_8_String; Rebased : String; Right : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Left'Length > 0
       and then Rebased'First = 1
       and then Rebased'Length = Left'Length
       and then Rebased = Left
       and then Left'Length <= Max_Joined_Length
       and then Right'Length <= Max_Joined_Length,
     Post   => Aclida.UTF_8.Is_Well_Formed (Rebased & Right)
   is
   begin
      Aclida.UTF_8.Lemma_Equal_Content (Left, Rebased);
      pragma Assert (Rebased'Last <= Max_Joined_Length);
      Aclida.UTF_8.Lemma_Concatenation (Rebased, Right);
   end Lemma_Join;

   function Join (Left, Right : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Rebased : constant String (1 .. Left'Length) := Left;
   begin
      Lemma_Join (Left, Rebased, Right);
      return Rebased & Right;
   end Join;

   function Value (Item : Install_Instructions_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Stored));

   function To_Install_Instructions_Text (Text : Aclida.UTF_8.UTF_8_String) return Install_Instructions_Text
   is (Install_Instructions_Text'(Stored => Aclida.UTF_8_Storage.To_Stored (Text)));

   procedure Generate_Install_Instructions
     (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String; Instructions : out Install_Instructions_Text)
   is
      Display : constant Aclida.UTF_8.UTF_8_String := Display_Name (Shell_Backend'Class (Self));
      Example : constant Aclida.UTF_8.UTF_8_String := Usage_Example (Shell_Backend'Class (Self), App_Name);
      Head    : constant Aclida.UTF_8.UTF_8_String := Join ("To enable ", Display);
      Intro   : constant Aclida.UTF_8.UTF_8_String := Join (Head, " completions for ");
      Named   : constant Aclida.UTF_8.UTF_8_String := Join (Intro, App_Name);
      Colon   : constant Aclida.UTF_8.UTF_8_String := Join (Named, ":");
      Broken  : constant Aclida.UTF_8.UTF_8_String := Join (Colon, LF_S);
      Indent  : constant Aclida.UTF_8.UTF_8_String := Join (Broken, "  ");
   begin
      Instructions := To_Install_Instructions_Text (Join (Indent, Example));
   end Generate_Install_Instructions;

   function Version_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Version_Env_Vars;

   function Edition_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Edition_Env_Vars;

   function Hint_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Hint_Env_Vars;

   function Shell_Name_Suffixes (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Shell_Name_Suffixes;

   ---------------------------------------------------------------------------
   --  Installation Conveniences
   ---------------------------------------------------------------------------

   function Reload_Hint (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Reload_Hint;

   function Unsupported_Message
     (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, App_Name);
   begin
      return "";
   end Unsupported_Message;

end Aclida.CLI.Completion.Shells.Backend;
