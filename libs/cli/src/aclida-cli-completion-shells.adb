-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells - Shell Backend Interface (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-001)
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-009)
with Aclida.CLI.Completion.Shells.Bash_Backend;
with Aclida.CLI.Completion.Shells.Zsh_Backend;
with Aclida.CLI.Completion.Shells.Fish_Backend;
with Aclida.CLI.Completion.Shells.Powershell_Backend;

package body Aclida.CLI.Completion.Shells is
   LF_CT : constant Character_Type := Character_Type'Val (Character'Pos (ASCII.LF));
   LF_S  : constant String_Type := From_Character (LF_CT);

   --  Saturation cap for parsed version parts; real versions are far below
   --  this, the cap only keeps the arithmetic well-defined for pathological
   --  inputs (FUNC-SHELL-001).
   Max_Version_Part : constant := 10_000;

   --  Decimal value of a digit Character_Type (ASCII digits keep the same
   --  code position on all anystrings backends).
   function Digit_Value (C : Character_Type) return Natural
   is (Character_Type'Pos (C) - Character_Type'Pos ('0'));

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
         C := Element (Version, Idx + 1);
         exit when Is_Digit (C);
         Idx := Idx + 1;
      end loop;

      if Idx >= Len then
         return;
      end if;

      --  Major digits.
      while Idx < Len loop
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
   --  Shell Catalog (single source of truth, FUNC-SHELL-009)
   --
   --  Each function holds one case statement over Shell_Kind; adding an
   --  enum literal makes the compiler demand a branch here.
   ---------------------------------------------------------------------------

   function Kind_Name (Kind : Shell_Kind) return String_Type is
   begin
      case Kind is
         when Bash       =>
            return To_String_Type ("bash");

         when Zsh        =>
            return To_String_Type ("zsh");

         when Fish       =>
            return To_String_Type ("fish");

         when Powershell =>
            return To_String_Type ("powershell");
      end case;
   end Kind_Name;

   function Kind_Display_Name (Kind : Shell_Kind) return String_Type is
   begin
      case Kind is
         when Bash       =>
            return To_String_Type ("Bash");

         when Zsh        =>
            return To_String_Type ("Zsh");

         when Fish       =>
            return To_String_Type ("Fish");

         when Powershell =>
            return To_String_Type ("PowerShell");
      end case;
   end Kind_Display_Name;

   function Kind_Description (Kind : Shell_Kind) return String_Type is
   begin
      --  EXCLUSION (I18N-LOCALIZATION): Kind_Description is NOT routed
      --  here.  Its only consumer (Completion.Shells.Arguments catalog
      --  sync -> Set_Value_Description) surfaces it as an allowed-value
      --  description, which the help renderer already translates at
      --  consumption with ctxt "app-text" (§4.6.J); routing here would
      --  double-translate when a callback is active.
      case Kind is
         when Bash       =>
            return To_String_Type ("Bash completion script");

         when Zsh        =>
            return To_String_Type ("Zsh completion script");

         when Fish       =>
            return To_String_Type ("Fish completion script");

         when Powershell =>
            return To_String_Type ("PowerShell completion script");
      end case;
   end Kind_Description;

   function Kind_Aliases (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return Shell_Name_Array'(1 .. 0 => Empty_String);

         when Powershell        =>
            return Shell_Name_Array'(1 => To_String_Type ("pwsh"));
      end case;
   end Kind_Aliases;

   function Kind_Usage_Example (Kind : Shell_Kind; App_Name : String_Type) return String_Type is
   begin
      case Kind is
         when Bash       =>
            return To_String_Type ("source <(") & App_Name & To_String_Type (" completion bash)");

         when Zsh        =>
            return App_Name & To_String_Type (" completion zsh > ""${fpath[1]}/_") & App_Name & To_String_Type ("""");

         when Fish       =>
            return
              App_Name
              & To_String_Type (" completion fish > ~/.config/fish/completions/")
              & App_Name
              & To_String_Type (".fish");

         when Powershell =>
            return App_Name & To_String_Type (" completion powershell >> $PROFILE");
      end case;
   end Kind_Usage_Example;

   function Minimum_Version (Kind : Shell_Kind) return String_Type is
   begin
      case Kind is
         when Bash       =>
            return To_String_Type ("4.4");

         when Zsh        =>
            return To_String_Type ("5.0");

         when Fish       =>
            return To_String_Type ("3.0");

         when Powershell =>
            return To_String_Type ("5.1");
      end case;
   end Minimum_Version;

   function Is_Version_Supported (Kind : Shell_Kind; Version : String_Type) return Boolean is
      Clean : constant String_Type := Trim (Version);
      Major : Natural;
      Minor : Natural;
      Known : Boolean;

      --  Component-wise "at least the given minimum" comparison over the
      --  parsed Major/Minor pair.
      function At_Least (Min_Major : Natural; Min_Minor : Natural) return Boolean
      is (Major > Min_Major or else (Major = Min_Major and then Minor >= Min_Minor));
   begin
      if Length (Clean) = 0 then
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
            return Shell_Name_Array'(1 => To_String_Type ("BASH_VERSION"));

         when Zsh        =>
            return Shell_Name_Array'(1 => To_String_Type ("ZSH_VERSION"));

         when Fish       =>
            return
              Shell_Name_Array'
                (1 => To_String_Type ("FISH_VERSION"), 2 => To_String_Type ("version"));  --  fish legacy variable

         when Powershell =>
            return Shell_Name_Array'(1 .. 0 => Empty_String);
      end case;
   end Version_Env_Vars;

   function Edition_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return Shell_Name_Array'(1 .. 0 => Empty_String);

         when Powershell        =>
            return Shell_Name_Array'(1 => To_String_Type ("PSEDITION"));
      end case;
   end Edition_Env_Vars;

   function Hint_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash | Zsh | Fish =>
            return Shell_Name_Array'(1 .. 0 => Empty_String);

         when Powershell        =>
            return Shell_Name_Array'(1 => To_String_Type ("COMSPEC"));
      end case;
   end Hint_Env_Vars;

   function Shell_Name_Suffixes (Kind : Shell_Kind) return Shell_Name_Array is
   begin
      case Kind is
         when Bash       =>
            return Shell_Name_Array'(1 => To_String_Type ("bash"));

         when Zsh        =>
            return Shell_Name_Array'(1 => To_String_Type ("zsh"));

         when Fish       =>
            return Shell_Name_Array'(1 => To_String_Type ("fish"));

         when Powershell =>
            return Shell_Name_Array'(1 => To_String_Type ("powershell"), 2 => To_String_Type ("pwsh"));
      end case;
   end Shell_Name_Suffixes;

   ---------------------------------------------------------------------------
   --  Aggregated Listings (iteration-derived; no literals)
   ---------------------------------------------------------------------------

   --  Shared iterator: canonical names joined with Separator, optionally
   --  followed by each shell's minimum version.
   function Listing (Separator : String; With_Minimum : Boolean) return String_Type is
      Ls : String_Type := Empty_String;
   begin
      for Kind in Shell_Kind loop
         if Kind /= Shell_Kind'First then
            Ls := Ls & To_String_Type (Separator);
         end if;
         Ls := Ls & Kind_Name (Kind);
         if With_Minimum then
            Ls := Ls & To_String_Type (" >= ") & Minimum_Version (Kind);
         end if;
      end loop;
      return Ls;
   end Listing;

   function Supported_Shell_Names return String_Type
   is (Listing (", ", False));

   function Supported_Shell_Selectors return String_Type
   is (Listing ("|", False));

   --  Built from Minimum_Version (and Kind_Name) so the listing can never
   --  drift from the enforced gate.  @relation(FUNC-SHELL-001)
   function Supported_Version_Summary return String_Type
   is (Listing (", ", True));

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   function Parse_Shell_Name (Name : String_Type; Shell : out Shell_Kind) return Boolean is
      Lower : constant String_Type := Simple_To_Lower (Name);
   begin
      for Kind in Shell_Kind loop
         if Lower = Kind_Name (Kind) then
            Shell := Kind;
            return True;
         end if;
         for Alias of Kind_Aliases (Kind) loop
            if Lower = Simple_To_Lower (Alias) then
               Shell := Kind;
               return True;
            end if;
         end loop;
      end loop;

      Shell := Shell_Kind'First;  --  Default (caller checks return value)
      return False;
   end Parse_Shell_Name;

   ---------------------------------------------------------------------------
   --  Script Generation (dispatches to backend)
   ---------------------------------------------------------------------------

   function Generate_Script (Shell : Shell_Kind; App_Name : String_Type) return String_Type is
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

   function Format_Output (Shell : Shell_Kind; Result : Completion_Result) return String_Type is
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

   function Generate_Install_Instructions (Shell : Shell_Kind; App_Name : String_Type) return String_Type is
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

   function Generate_Usage (App_Name : String_Type) return String_Type is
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
      Buf        : String_Type := Empty_String;
   begin
      for Kind in Shell_Kind loop
         if Length (Kind_Name (Kind)) > Name_Width then
            Name_Width := Length (Kind_Name (Kind));
         end if;
      end loop;

      Buf := Buf & To_String_Type ("Generate shell completion scripts.") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Usage:") & LF_S;
      Buf := Buf & To_String_Type ("  ") & App_Name & To_String_Type (" completion <shell>") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Supported shells:") & LF_S;
      for Kind in Shell_Kind loop
         Buf :=
           Buf
           & To_String_Type ("  ")
           & Kind_Name (Kind)
           & To_String_Type (Padding (Name_Width - Length (Kind_Name (Kind)) + 2))
           & Kind_Description (Kind)
           & LF_S;
      end loop;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Examples:") & LF_S;
      for Kind in Shell_Kind loop
         if Kind /= Shell_Kind'First then
            Buf := Buf & LF_S;
         end if;
         Buf :=
           Buf
           & To_String_Type ("  # ")
           & Kind_Display_Name (Kind)
           & LF_S
           & To_String_Type ("  ")
           & Kind_Usage_Example (Kind, App_Name)
           & LF_S;
      end loop;
      return Buf;
   end Generate_Usage;

end Aclida.CLI.Completion.Shells;
