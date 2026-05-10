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

with Ada.Characters.Latin_1;
with Ada.Characters.Handling;
with Ada.Strings.Unbounded;
with Aclida.CLI.Completion.Shells.Bash_Backend;
with Aclida.CLI.Completion.Shells.Zsh_Backend;
with Aclida.CLI.Completion.Shells.Fish_Backend;
with Aclida.CLI.Completion.Shells.Powershell_Backend;

package body Aclida.CLI.Completion.Shells is

   package UB renames Ada.Strings.Unbounded;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   function Parse_Shell_Name (Name : String_Type; Shell : out Shell_Kind) return Boolean is
      Lower : constant String := Ada.Characters.Handling.To_Lower (To_Latin_1 (Name));
   begin
      if Lower = "bash" then
         Shell := Bash;
         return True;
      elsif Lower = "zsh" then
         Shell := Zsh;
         return True;
      elsif Lower = "fish" then
         Shell := Fish;
         return True;
      elsif Lower = "powershell" or else Lower = "pwsh" then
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
      App : constant String := To_Latin_1 (App_Name);
      Buf : UB.Unbounded_String;
   begin
      UB.Append (Buf, "Generate shell completion scripts." & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "Usage:" & LF);
      UB.Append (Buf, "  " & App & " completion <shell>" & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "Supported shells:" & LF);
      UB.Append (Buf, "  bash        Bash completion script" & LF);
      UB.Append (Buf, "  zsh         Zsh completion script" & LF);
      UB.Append (Buf, "  fish        Fish completion script" & LF);
      UB.Append (Buf, "  powershell  PowerShell completion script" & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "Examples:" & LF);
      UB.Append (Buf, "  # Bash" & LF);
      UB.Append (Buf, "  source <(" & App & " completion bash)" & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "  # Zsh" & LF);
      UB.Append (Buf, "  " & App & " completion zsh > ""${fpath[1]}/_" & App & """" & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "  # Fish" & LF);
      UB.Append (Buf, "  " & App & " completion fish > ~/.config/fish/completions/" & App & ".fish" & LF);
      UB.Append (Buf, LF);
      UB.Append (Buf, "  # PowerShell" & LF);
      UB.Append (Buf, "  " & App & " completion powershell >> $PROFILE" & LF);

      return To_String_Type (UB.To_String (Buf));
   end Generate_Usage;

end Aclida.CLI.Completion.Shells;
