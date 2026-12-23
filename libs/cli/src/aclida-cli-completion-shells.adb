-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells - Shell Backend Interface (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-001)
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-009)
with Ada.Strings.Unbounded;

with Aclida.CLI.Completion.Shells.Ascii_Text;
with Aclida.CLI.Completion.Shells.Bash_Backend;
with Aclida.CLI.Completion.Shells.Zsh_Backend;
with Aclida.CLI.Completion.Shells.Fish_Backend;
with Aclida.CLI.Completion.Shells.Powershell_Backend;

with Aclida.UTF_8_Storage;

package body Aclida.CLI.Completion.Shells is
   package Storage renames Aclida.UTF_8_Storage;
   package Vectors renames Aclida.Containers.String_Vectors;

   LF_S : constant Aclida.UTF_8.UTF_8_String := [1 => ASCII.LF];

   --  Shell_Name_Array builders: the lists are fixed per shell, so each one
   --  is sized to its content.
   function None return Shell_Name_Array is
   begin
      return Vectors.Empty_Vector (0);
   end None;

   function One (Name : Aclida.UTF_8.UTF_8_String) return Shell_Name_Array is
      Result : Shell_Name_Array := Vectors.Empty_Vector (1);
   begin
      Vectors.Append (Result, Name);
      return Result;
   end One;

   function Two (First, Second : Aclida.UTF_8.UTF_8_String) return Shell_Name_Array is
      Result : Shell_Name_Array := Vectors.Empty_Vector (2);
   begin
      Vectors.Append (Result, First);
      Vectors.Append (Result, Second);
      return Result;
   end Two;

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
         C := Version (Version'First + Idx);
         exit when C in '0' .. '9';
         Idx := Idx + 1;
      end loop;

      if Idx >= Len then
         return;
      end if;

      --  Major digits.
      while Idx < Len loop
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
   --  Shell Catalog (single source of truth, FUNC-SHELL-009)
   --
   --  Each function holds one case statement over Shell_Kind; adding an
   --  enum literal makes the compiler demand a branch here.
   ---------------------------------------------------------------------------

   function Kind_Name (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String is
   begin
      case Kind is
         when Bash       =>
            return "bash";

         when Zsh        =>
            return "zsh";

         when Fish       =>
            return "fish";

         when Powershell =>
            return "powershell";
      end case;
   end Kind_Name;

   function Kind_Display_Name (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String is
   begin
      case Kind is
         when Bash       =>
            return "Bash";

         when Zsh        =>
            return "Zsh";

         when Fish       =>
            return "Fish";

         when Powershell =>
            return "PowerShell";
      end case;
   end Kind_Display_Name;

   function Kind_Description (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String is
   begin
      --  EXCLUSION (I18N-LOCALIZATION): Kind_Description is NOT routed
      --  here.  Its only consumer (Completion.Shells.Arguments catalog
      --  sync -> Set_Value_Description) surfaces it as an allowed-value
      --  description, which the help renderer already translates at
      --  consumption with ctxt "app-text" (§4.6.J); routing here would
      --  double-translate when a callback is active.
      case Kind is
         when Bash       =>
            return "Bash completion script";

         when Zsh        =>
            return "Zsh completion script";

         when Fish       =>
            return "Fish completion script";

         when Powershell =>
            return "PowerShell completion script";
      end case;
   end Kind_Description;

   function Kind_Aliases (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return None;

         when Powershell        =>
            return One ("pwsh");
      end case;
   end Kind_Aliases;

   function Kind_Usage_Example
     (Kind : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      case Kind is
         when Bash       =>
            return "source <(" & App_Name & " completion bash)";

         when Zsh        =>
            return App_Name & " completion zsh > ""${fpath[1]}/_" & App_Name & """";

         when Fish       =>
            return App_Name & " completion fish > ~/.config/fish/completions/" & App_Name & ".fish";

         when Powershell =>
            return App_Name & " completion powershell >> $PROFILE";
      end case;
   end Kind_Usage_Example;

   function Minimum_Version (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String is
   begin
      case Kind is
         when Bash       =>
            return "4.4";

         when Zsh        =>
            return "5.0";

         when Fish       =>
            return "3.0";

         when Powershell =>
            return "5.1";
      end case;
   end Minimum_Version;

   function Is_Version_Supported (Kind : Shell_Kind; Version : String_Type) return Boolean is
      --  The version is an environment value: raw octets, kept as they are.
      Clean : constant String := Ascii_Text.Trim (Ada.Strings.Unbounded.To_String (Version));
      Major : Natural;
      Minor : Natural;
      Known : Boolean;

      --  Component-wise "at least the given minimum" comparison over the
      --  parsed Major/Minor pair.
      function At_Least (Min_Major : Natural; Min_Minor : Natural) return Boolean
      is (Major > Min_Major or else (Major = Min_Major and then Minor >= Min_Minor));
   begin
      if Clean'Length = 0 then
         --  The environment exposes no version to check (e.g. PowerShell,
         --  whose $PSVersionTable is not an environment variable): the
         --  incompatibility cannot be proven, assume the shell is capable.
         return True;
      end if;

      Parse_Major_Minor (Clean, Major, Minor, Known);
      if not Known then
         --  Unparseable version string: do not block the user on format
         --  drift; the gate only rejects versions it can actually compare.
         return True;
      end if;

      case Kind is
         when Bash       =>
            return At_Least (4, 4);

         when Zsh        =>
            return At_Least (5, 0);

         when Fish       =>
            return At_Least (3, 0);

         when Powershell =>
            return At_Least (5, 1);
      end case;
   end Is_Version_Supported;

   ---------------------------------------------------------------------------
   --  Detection Probes (consumed by Aclida.CLI.Completion.Shells.Detect)
   ---------------------------------------------------------------------------

   function Version_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash       =>
            return One ("BASH_VERSION");

         when Zsh        =>
            return One ("ZSH_VERSION");

         when Fish       =>
            return Two ("FISH_VERSION", "version");  --  fish legacy variable

         when Powershell =>
            return None;
      end case;
   end Version_Env_Vars;

   function Edition_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return None;

         when Powershell        =>
            return One ("PSEDITION");
      end case;
   end Edition_Env_Vars;

   function Hint_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return None;

         when Powershell        =>
            return One ("COMSPEC");
      end case;
   end Hint_Env_Vars;

   function Shell_Name_Suffixes (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash       =>
            return One ("bash");

         when Zsh        =>
            return One ("zsh");

         when Fish       =>
            return One ("fish");

         when Powershell =>
            return Two ("powershell", "pwsh");
      end case;
   end Shell_Name_Suffixes;

   ---------------------------------------------------------------------------
   --  Aggregated Listings (iteration-derived; no literals)
   ---------------------------------------------------------------------------

   --  Shared iterator: canonical names joined with Separator, optionally
   --  followed by each shell's minimum version.
   function Listing (Separator : Aclida.UTF_8.UTF_8_String; With_Minimum : Boolean) return Aclida.UTF_8.UTF_8_String is
      Ls : Storage.Stored_String;
   begin
      for Kind in Shell_Kind loop
         if Kind /= Shell_Kind'First then
            Storage.Append (Ls, Separator);
         end if;
         Storage.Append (Ls, Kind_Name (Kind));
         if With_Minimum then
            Storage.Append (Ls, " >= " & Minimum_Version (Kind));
         end if;
      end loop;
      return Storage.Value (Ls);
   end Listing;

   function Supported_Shell_Names return Aclida.UTF_8.UTF_8_String
   is (Listing (", ", False));

   function Supported_Shell_Selectors return Aclida.UTF_8.UTF_8_String
   is (Listing ("|", False));

   --  Built from Minimum_Version (and Kind_Name) so the listing can never
   --  drift from the enforced gate.  @relation(FUNC-SHELL-001)
   function Supported_Version_Summary return Aclida.UTF_8.UTF_8_String
   is (Listing (", ", True));

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   function Parse_Shell_Name (Name : Aclida.UTF_8.UTF_8_String; Shell : out Shell_Kind) return Boolean is
      Lower : constant String := Ascii_Text.Lower (Name);
   begin
      for Kind in Shell_Kind loop
         if Lower = Kind_Name (Kind) then
            Shell := Kind;
            return True;
         end if;
         declare
            Aliases : constant Shell_Name_Array := Kind_Aliases (Kind);
         begin
            for Position in 1 .. Natural (Vectors.Length (Aliases)) loop
               if Lower = Ascii_Text.Lower (Vectors.Element (Aliases, Position)) then
                  Shell := Kind;
                  return True;
               end if;
            end loop;
         end;
      end loop;

      Shell := Shell_Kind'First;  --  Default (caller checks return value)
      return False;
   end Parse_Shell_Name;

   ---------------------------------------------------------------------------
   --  Script Generation (dispatches to backend)
   ---------------------------------------------------------------------------

   function Generate_Script (Shell : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
   begin
      case Shell is
         when Bash       =>
            return Shells.Bash_Backend.Generate_Script (App_Name);

         when Zsh        =>
            return Shells.Zsh_Backend.Generate_Script (App_Name);

         when Fish       =>
            return Shells.Fish_Backend.Generate_Script (App_Name);

         when Powershell =>
            return Shells.Powershell_Backend.Generate_Script (App_Name);
      end case;
   end Generate_Script;

   ---------------------------------------------------------------------------
   --  Output Formatting (dispatches to backend)
   ---------------------------------------------------------------------------

   function Format_Output (Shell : Shell_Kind; Result : Completion_Result) return Aclida.UTF_8.UTF_8_String is
   begin
      case Shell is
         when Bash       =>
            return Shells.Bash_Backend.Format_Output (Result);

         when Zsh        =>
            return Shells.Zsh_Backend.Format_Output (Result);

         when Fish       =>
            return Shells.Fish_Backend.Format_Output (Result);

         when Powershell =>
            return Shells.Powershell_Backend.Format_Output (Result);
      end case;
   end Format_Output;

   ---------------------------------------------------------------------------
   --  Installation Instructions (dispatches to backend)
   ---------------------------------------------------------------------------

   function Generate_Install_Instructions
     (Shell : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      case Shell is
         when Bash       =>
            return Shells.Bash_Backend.Generate_Install_Instructions (App_Name);

         when Zsh        =>
            return Shells.Zsh_Backend.Generate_Install_Instructions (App_Name);

         when Fish       =>
            return Shells.Fish_Backend.Generate_Install_Instructions (App_Name);

         when Powershell =>
            return Shells.Powershell_Backend.Generate_Install_Instructions (App_Name);
      end case;
   end Generate_Install_Instructions;

   ---------------------------------------------------------------------------
   --  Usage Text (catalog-driven, FUNC-SHELL-009)
   ---------------------------------------------------------------------------

   function Generate_Usage (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      --  EXCLUSION (I18N-LOCALIZATION): Generate_Usage prose ("Generate
      --  shell completion scripts.", "Supported shells:", usage lines) has
      --  no framework consumer (nothing in src/ prints it — hosts call it
      --  directly), so there is no framework seam-consultation point;
      --  left untranslated.  NOT a shell-script artifact (those are code).
      --  String of Count spaces (local temporary; ASCII whitespace only).
      function Padding (Count : Natural) return String is
         Result : constant String (1 .. Integer'Max (Count, 1)) := (others => ' ');
      begin
         if Count = 0 then
            return "";
         end if;
         return Result;
      end Padding;

      --  Description column: two spaces after the longest catalog name.
      Name_Width : Natural := 0;
      Buf        : Storage.Stored_String;
   begin
      for Kind in Shell_Kind loop
         if Kind_Name (Kind)'Length > Name_Width then
            Name_Width := Kind_Name (Kind)'Length;
         end if;
      end loop;

      Storage.Append (Buf, "Generate shell completion scripts." & LF_S);
      Storage.Append (Buf, LF_S);
      Storage.Append (Buf, "Usage:" & LF_S);
      Storage.Append (Buf, "  " & App_Name & " completion <shell>" & LF_S);
      Storage.Append (Buf, LF_S);
      Storage.Append (Buf, "Supported shells:" & LF_S);
      for Kind in Shell_Kind loop
         Storage.Append
           (Buf,
            "  "
            & Kind_Name (Kind)
            & Padding (Name_Width - Kind_Name (Kind)'Length + 2)
            & Kind_Description (Kind)
            & LF_S);
      end loop;
      Storage.Append (Buf, LF_S);
      Storage.Append (Buf, "Examples:" & LF_S);
      for Kind in Shell_Kind loop
         if Kind /= Shell_Kind'First then
            Storage.Append (Buf, LF_S);
         end if;
         Storage.Append
           (Buf, "  # " & Kind_Display_Name (Kind) & LF_S & "  " & Kind_Usage_Example (Kind, App_Name) & LF_S);
      end loop;
      return Storage.Value (Buf);
   end Generate_Usage;

end Aclida.CLI.Completion.Shells;
