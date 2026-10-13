-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Install - Completion Script Auto-Install (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-016)

with Aclida.CLI.I18n.Call_Sites;
with String_Types.Environment;

package body Aclida.CLI.Completion.Install is

   package Shells renames Aclida.CLI.Completion.Shells;
   use Aclida.CLI.Completion.Shells.Backend;

   --  I18N-LOCALIZATION (§4.6.AB, D4 identity): the install guidance and
   --  diagnostics route through the seam (ADR-0027).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  ASCII path separator, built portably from Character_Type so it survives
   --  the wide backends (path construction never relies on Standard.Character).
   Slash_CT : constant Character_Type := Character_Type'Val (Character'Pos ('/'));
   Slash_S  : constant String_Type := From_Character (Slash_CT);

   Dot_CT : constant Character_Type := Character_Type'Val (Character'Pos ('.'));
   Dot_S  : constant String_Type := From_Character (Dot_CT);

   ---------------------------------------------------------------------------
   --  Support Query
   ---------------------------------------------------------------------------

   function Is_Install_Supported (Shell : Shells.Shell_Kind) return Boolean is
   begin
      case Shell is
         when Shells.Bash | Shells.Zsh | Shells.Fish =>
            return True;

         when Shells.Powershell                      =>
            return False;
      end case;
   end Is_Install_Supported;

   ---------------------------------------------------------------------------
   --  Pure Path Resolution
   ---------------------------------------------------------------------------

   function Resolve_Install_Path
     (Shell           : Shells.Shell_Kind;
      App_Name        : String_Type;
      Home            : String_Type;
      XDG_Data_Home   : String_Type;
      XDG_Config_Home : String_Type) return Resolved_Install_Path
   is
      --  XDG spec: XDG_DATA_HOME defaults to $HOME/.local/share.
      function Effective_Data_Home return String_Type is
      begin
         if not Is_Empty (XDG_Data_Home) then
            return XDG_Data_Home;
         elsif not Is_Empty (Home) then
            return Home & Slash_S & To_String_Type (".local") & Slash_S & To_String_Type ("share");
         else
            return Empty_String;
         end if;
      end Effective_Data_Home;

      --  XDG spec: XDG_CONFIG_HOME defaults to $HOME/.config.
      function Effective_Config_Home return String_Type is
      begin
         if not Is_Empty (XDG_Config_Home) then
            return XDG_Config_Home;
         elsif not Is_Empty (Home) then
            return Home & Slash_S & To_String_Type (".config");
         else
            return Empty_String;
         end if;
      end Effective_Config_Home;
   begin
      case Shell is
         when Shells.Bash       =>
            declare
               Data_Home : constant String_Type := Effective_Data_Home;
            begin
               if Is_Empty (Data_Home) then
                  return (Status => Undeterminable, Path => Empty_String);
               end if;
               return
                 (Status => Supported,
                  Path   =>
                    Data_Home
                    & Slash_S
                    & To_String_Type ("bash-completion")
                    & Slash_S
                    & To_String_Type ("completions")
                    & Slash_S
                    & App_Name);
            end;

         when Shells.Zsh        =>
            if Is_Empty (Home) then
               return (Status => Undeterminable, Path => Empty_String);
            end if;
            return
              (Status => Supported,
               Path   => Home & Slash_S & To_String_Type (".zfunc") & Slash_S & To_String_Type ("_") & App_Name);

         when Shells.Fish       =>
            declare
               Config_Home : constant String_Type := Effective_Config_Home;
            begin
               if Is_Empty (Config_Home) then
                  return (Status => Undeterminable, Path => Empty_String);
               end if;
               return
                 (Status => Supported,
                  Path   =>
                    Config_Home
                    & Slash_S
                    & To_String_Type ("fish")
                    & Slash_S
                    & To_String_Type ("completions")
                    & Slash_S
                    & App_Name
                    & Dot_S
                    & To_String_Type ("fish"));
            end;

         when Shells.Powershell =>
            return (Status => Unsupported, Path => Empty_String);
      end case;
   end Resolve_Install_Path;

   ---------------------------------------------------------------------------
   --  Environment-Driven Resolution
   ---------------------------------------------------------------------------

   function Resolve_Install_Path_From_Environment
     (Shell : Shells.Shell_Kind; App_Name : String_Type) return Resolved_Install_Path
   is
      Home_Value            : String_Type;
      XDG_Data_Home_Value   : String_Type;
      XDG_Config_Home_Value : String_Type;
   begin
      if String_Types.Environment.Env_Exists (To_String_Type ("HOME")) then
         Home_Value := String_Types.Environment.Get_Env (To_String_Type ("HOME"));
      else
         Home_Value := Empty_String;
      end if;

      if String_Types.Environment.Env_Exists (To_String_Type ("XDG_DATA_HOME")) then
         XDG_Data_Home_Value := String_Types.Environment.Get_Env (To_String_Type ("XDG_DATA_HOME"));
      else
         XDG_Data_Home_Value := Empty_String;
      end if;

      if String_Types.Environment.Env_Exists (To_String_Type ("XDG_CONFIG_HOME")) then
         XDG_Config_Home_Value := String_Types.Environment.Get_Env (To_String_Type ("XDG_CONFIG_HOME"));
      else
         XDG_Config_Home_Value := Empty_String;
      end if;

      return
        Resolve_Install_Path
          (Shell           => Shell,
           App_Name        => App_Name,
           Home            => Home_Value,
           XDG_Data_Home   => XDG_Data_Home_Value,
           XDG_Config_Home => XDG_Config_Home_Value);
   end Resolve_Install_Path_From_Environment;

   --  Backend-agnostic form (llr_20_shell.48): the same three environment
   --  reads, then the pure path decision is delegated to the backend itself.
   function Resolve_Install_Path_From_Environment
     (Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend'Class; App_Name : String_Type)
      return Resolved_Install_Path
   is
      Home_Value            : String_Type;
      XDG_Data_Home_Value   : String_Type;
      XDG_Config_Home_Value : String_Type;
   begin
      if String_Types.Environment.Env_Exists (To_String_Type ("HOME")) then
         Home_Value := String_Types.Environment.Get_Env (To_String_Type ("HOME"));
      else
         Home_Value := Empty_String;
      end if;

      if String_Types.Environment.Env_Exists (To_String_Type ("XDG_DATA_HOME")) then
         XDG_Data_Home_Value := String_Types.Environment.Get_Env (To_String_Type ("XDG_DATA_HOME"));
      else
         XDG_Data_Home_Value := Empty_String;
      end if;

      if String_Types.Environment.Env_Exists (To_String_Type ("XDG_CONFIG_HOME")) then
         XDG_Config_Home_Value := String_Types.Environment.Get_Env (To_String_Type ("XDG_CONFIG_HOME"));
      else
         XDG_Config_Home_Value := Empty_String;
      end if;

      return
        Backend.Resolve_Install_Path
          (App_Name        => App_Name,
           Home            => Home_Value,
           XDG_Data_Home   => XDG_Data_Home_Value,
           XDG_Config_Home => XDG_Config_Home_Value);
   end Resolve_Install_Path_From_Environment;

   ---------------------------------------------------------------------------
   --  Follow-Up Guidance
   ---------------------------------------------------------------------------

   function Reload_Hint (Shell : Shells.Shell_Kind) return String_Type is
   begin
      --  §4.6.AB (ctxt "info"): emitted verbatim to the terminal after a
      --  successful install; identity keeps today's bytes.
      case Shell is
         when Shells.Bash       =>
            return I18n_Calls.Tr (To_String_Type ("Restart your shell or run: source ~/.bashrc"), "info");

         when Shells.Zsh        =>
            return I18n_Calls.Tr (To_String_Type ("Add ~/.zfunc to your fpath and run: compinit"), "info");

         when Shells.Fish       =>
            --  Fish auto-loads completions from ~/.config/fish/completions; a
            --  new shell (or `exec fish`) picks them up.
            return I18n_Calls.Tr (To_String_Type ("Start a new shell (or run: exec fish)"), "info");

         when Shells.Powershell =>
            return Empty_String;
      end case;
   end Reload_Hint;

   function Unsupported_Message (Shell : Shells.Shell_Kind; App_Name : String_Type) return String_Type is
   begin
      case Shell is
         when Shells.Powershell =>
            --  §4.6.AB (ctxt "error", D4): the whole guidance is one
            --  template; slot 0 carries the composed example command.
            return
              I18n_Calls.Tr_Template
                (Msgid   => "automatic installation is not available for PowerShell: append the script with '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => App_Name & To_String_Type (" completion powershell >> $PROFILE")],
                 Default =>
                   To_String_Type ("automatic installation is not available for PowerShell: append the script with '")
                   & App_Name
                   & To_String_Type (" completion powershell >> $PROFILE'"));

         when others            =>
            return Empty_String;
      end case;
   end Unsupported_Message;

end Aclida.CLI.Completion.Install;
