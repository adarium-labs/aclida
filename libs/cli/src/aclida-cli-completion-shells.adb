-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells - Shell Backend Interface (Body)
--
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

   LF_CT : constant Character_Type :=
     Character_Type'Val (Character'Pos (ASCII.LF));
   LF_S  : constant String_Type := From_Character (LF_CT);

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   function Parse_Shell_Name (Name : String_Type; Shell : out Shell_Kind) return Boolean is
      Lower : constant String_Type := To_Lower (Name);
   begin
      if Lower = To_String_Type ("bash") then
         Shell := Bash;
         return True;
      elsif Lower = To_String_Type ("zsh") then
         Shell := Zsh;
         return True;
      elsif Lower = To_String_Type ("fish") then
         Shell := Fish;
         return True;
      elsif Lower = To_String_Type ("powershell") or else Lower = To_String_Type ("pwsh") then
         Shell := Powershell;
         return True;
      else
         Shell := Bash;  --  Default (caller checks return value)
         return False;
      end if;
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
   --  Usage Text
   ---------------------------------------------------------------------------

   function Generate_Usage (App_Name : String_Type) return String_Type is
      Buf : String_Type := Empty_String;
   begin
      Buf := Buf & To_String_Type ("Generate shell completion scripts.") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Usage:") & LF_S;
      Buf := Buf & To_String_Type ("  ") & App_Name
                 & To_String_Type (" completion <shell>") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Supported shells:") & LF_S;
      Buf := Buf & To_String_Type ("  bash        Bash completion script") & LF_S;
      Buf := Buf & To_String_Type ("  zsh         Zsh completion script") & LF_S;
      Buf := Buf & To_String_Type ("  fish        Fish completion script") & LF_S;
      Buf := Buf & To_String_Type ("  powershell  PowerShell completion script") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("Examples:") & LF_S;
      Buf := Buf & To_String_Type ("  # Bash") & LF_S;
      Buf := Buf & To_String_Type ("  source <(") & App_Name
                 & To_String_Type (" completion bash)") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("  # Zsh") & LF_S;
      Buf := Buf & To_String_Type ("  ") & App_Name
                 & To_String_Type (" completion zsh > ""${fpath[1]}/_")
                 & App_Name & To_String_Type ("""") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("  # Fish") & LF_S;
      Buf := Buf & To_String_Type ("  ") & App_Name
                 & To_String_Type (" completion fish > ~/.config/fish/completions/")
                 & App_Name & To_String_Type (".fish") & LF_S;
      Buf := Buf & LF_S;
      Buf := Buf & To_String_Type ("  # PowerShell") & LF_S;
      Buf := Buf & To_String_Type ("  ") & App_Name
                 & To_String_Type (" completion powershell >> $PROFILE") & LF_S;

      return Buf;
   end Generate_Usage;

end Aclida.CLI.Completion.Shells;
