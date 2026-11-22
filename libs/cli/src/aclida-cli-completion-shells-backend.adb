-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Backend - Shell Backend Interface (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

package body Aclida.CLI.Completion.Shells.Backend
  with SPARK_Mode => On
is

   --  ASCII line feed, built from its code position so it survives the wide
   --  backends (the default install instructions are plain text).
   LF_S : constant String_Type := To_String_Type ([1 => Character'Val (10)]);

   --  Working bound of the join helper below: far above any bounded developer
   --  string yet far below Natural'Last.
   Max_Joined_Length : constant := 1_000_000;

   --  Saturation cap for parsed version parts; real versions are far below
   --  this, the cap only keeps the arithmetic well-defined for pathological
   --  inputs (FUNC-SHELL-001).
   Max_Version_Part : constant := 10_000;

   --  Decimal value of a digit Character_Type (ASCII digits keep the same
   --  code position on all anystrings backends).
   function Digit_Value (C : Character_Type) return Natural
   is (Character_Type'Pos (C) - Character_Type'Pos ('0'))
   with Pre => Is_Digit (C), Post => Digit_Value'Result <= 9;

   ---------------------------------------------------------------------------
   --  Version Parsing (FUNC-SHELL-001)
   ---------------------------------------------------------------------------

   --  Parse the leading "major[.minor]" part of a shell version string.
   --  Version inputs are the shells' own variables, ASCII by nature (e.g.
   --  "5.2.15(1)-release", "5.9", "3.7.1").  Known is False when the string
   --  carries no leading digit run, leaving Major/Minor at 0.
   procedure Parse_Major_Minor (Version : String_Type; Major : out Natural; Minor : out Natural; Known : out Boolean) is
      Len : constant Natural := Length (Version);
      Idx : Natural := 0;
      C   : Character_Type;
   begin
      Major := 0;
      Minor := 0;
      Known := False;

      --  Skip leading decoration (defensive; shells emit a digit first).
      while Idx < Len loop
         pragma Loop_Variant (Decreases => Len - Idx);
         C := Element (Version, Idx + 1);
         exit when Is_Digit (C);
         Idx := Idx + 1;
      end loop;

      if Idx >= Len then
         return;
      end if;

      --  Major digits.
      while Idx < Len loop
         pragma Loop_Variant (Decreases => Len - Idx);
         pragma Loop_Invariant (Major < Max_Version_Part);
         C := Element (Version, Idx + 1);
         exit when not Is_Digit (C);
         Major := Major * 10 + Digit_Value (C);
         Idx := Idx + 1;
         exit when Major >= Max_Version_Part;
      end loop;

      --  Optional ".minor" digits.
      if Idx < Len and then Element (Version, Idx + 1) = '.' then
         Idx := Idx + 1;
         while Idx < Len loop
            pragma Loop_Variant (Decreases => Len - Idx);
            pragma Loop_Invariant (Minor < Max_Version_Part);
            C := Element (Version, Idx + 1);
            exit when not Is_Digit (C);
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

   function Name (Self : Shell_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("");
   end Name;

   function Display_Name (Self : Shell_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("");
   end Display_Name;

   function Usage_Example (Self : Shell_Backend; App_Name : String_Type) return String_Type is
      pragma Unreferenced (Self, App_Name);
   begin
      return To_String_Type ("");
   end Usage_Example;

   function Aliases (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Shell_Name_Array'(1 .. 0 => Empty_String);
   end Aliases;

   procedure Matches_Name (Self : Shell_Backend; Value : String_Type; Matched : out Boolean) is
      Lower : constant String_Type := Simple_To_Lower (Value);
      Names : constant Shell_Name_Array := Aliases (Shell_Backend'Class (Self));
   begin
      Matched := True;
      if Lower = Simple_To_Lower (Name (Shell_Backend'Class (Self))) then
         return;
      end if;

      for Index in Names'Range loop
         if Lower = Simple_To_Lower (Names (Index)) then
            return;
         end if;
      end loop;

      Matched := False;
   end Matches_Name;

   ---------------------------------------------------------------------------
   --  Version Gate
   ---------------------------------------------------------------------------

   function Version_Meets_Minimum (Minimum, Version : String_Type) return Boolean is
      Clean_Min : constant String_Type := Trim (Minimum);
      Clean_Ver : constant String_Type := Trim (Version);
      Min_Major : Natural;
      Min_Minor : Natural;
      Major     : Natural;
      Minor     : Natural;
      Min_Known : Boolean;
      Known     : Boolean;
   begin
      --  Nothing to compare against, or nothing observed: the gate cannot
      --  reject what it cannot parse.
      if Length (Clean_Min) = 0 or else Length (Clean_Ver) = 0 then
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
   begin
      if Length (Trim (Version)) = 0 then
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
   function Join (Left, Right : String_Type) return String_Type
   is (Left & Right)
   with
     Pre  => Length (Left) <= Max_Joined_Length and then Length (Right) <= Max_Joined_Length,
     Post => Length (Join'Result) = Length (Left) + Length (Right);

   procedure Generate_Install_Instructions
     (Self : Shell_Backend; App_Name : String_Type; Instructions : out String_Type)
   is
      Display : constant String_Type := Display_Name (Shell_Backend'Class (Self));
      Example : constant String_Type := Usage_Example (Shell_Backend'Class (Self), App_Name);
      Head    : constant String_Type := Join (To_String_Type ("To enable "), Display);
      Intro   : constant String_Type := Join (Head, To_String_Type (" completions for "));
      Named   : constant String_Type := Join (Intro, App_Name);
      Colon   : constant String_Type := Join (Named, To_String_Type (":"));
      Broken  : constant String_Type := Join (Colon, LF_S);
      Indent  : constant String_Type := Join (Broken, To_String_Type ("  "));
   begin
      Instructions := Join (Indent, Example);
   end Generate_Install_Instructions;

   function Version_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Shell_Name_Array'(1 .. 0 => Empty_String);
   end Version_Env_Vars;

   function Edition_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Shell_Name_Array'(1 .. 0 => Empty_String);
   end Edition_Env_Vars;

   function Hint_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Shell_Name_Array'(1 .. 0 => Empty_String);
   end Hint_Env_Vars;

   function Shell_Name_Suffixes (Self : Shell_Backend) return Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return Shell_Name_Array'(1 .. 0 => Empty_String);
   end Shell_Name_Suffixes;

   ---------------------------------------------------------------------------
   --  Installation Conveniences
   ---------------------------------------------------------------------------

   function Reload_Hint (Self : Shell_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return Empty_String;
   end Reload_Hint;

   function Unsupported_Message (Self : Shell_Backend; App_Name : String_Type) return String_Type is
      pragma Unreferenced (Self, App_Name);
   begin
      return Empty_String;
   end Unsupported_Message;

end Aclida.CLI.Completion.Shells.Backend;
