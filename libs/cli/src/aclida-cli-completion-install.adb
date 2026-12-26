-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Install - Completion Script Auto-Install (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-016)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.OS_Ingress;
with Aclida.CLI.Env_Text;

package body Aclida.CLI.Completion.Install is

   package Shells renames Aclida.CLI.Completion.Shells;
   use Aclida.CLI.Completion.Shells.Backend;

   --  I18N-LOCALIZATION (§4.6.AB, D4 identity): the install guidance and
   --  diagnostics route through the seam (ADR-0027).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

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
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Resolved_Install_Path
   is
      --  XDG spec: XDG_DATA_HOME defaults to $HOME/.local/share.
      function Effective_Data_Home return String is
      begin
         if XDG_Data_Home'Length > 0 then
            return XDG_Data_Home;
         elsif Home'Length > 0 then
            return Home & "/.local/share";
         else
            return "";
         end if;
      end Effective_Data_Home;

      --  XDG spec: XDG_CONFIG_HOME defaults to $HOME/.config.
      function Effective_Config_Home return String is
      begin
         if XDG_Config_Home'Length > 0 then
            return XDG_Config_Home;
         elsif Home'Length > 0 then
            return Home & "/.config";
         else
            return "";
         end if;
      end Effective_Config_Home;
   begin
      case Shell is
         when Shells.Bash       =>
            declare
               Data_Home : constant String := Effective_Data_Home;
            begin
               if Data_Home'Length = 0 then
                  return (Status => Undeterminable, Path => Make_Raw_Install_Path (""));
               end if;
               return
                 (Status => Supported,
                  Path   => Make_Raw_Install_Path (Data_Home & "/bash-completion/completions/" & App_Name));
            end;

         when Shells.Zsh        =>
            if Home'Length = 0 then
               return (Status => Undeterminable, Path => Make_Raw_Install_Path (""));
            end if;
            return (Status => Supported, Path => Make_Raw_Install_Path (Home & "/.zfunc/_" & App_Name));

         when Shells.Fish       =>
            declare
               Config_Home : constant String := Effective_Config_Home;
            begin
               if Config_Home'Length = 0 then
                  return (Status => Undeterminable, Path => Make_Raw_Install_Path (""));
               end if;
               return
                 (Status => Supported,
                  Path   => Make_Raw_Install_Path (Config_Home & "/fish/completions/" & App_Name & ".fish"));
            end;

         when Shells.Powershell =>
            return (Status => Unsupported, Path => Make_Raw_Install_Path (""));
      end case;
   end Resolve_Install_Path;

   ---------------------------------------------------------------------------
   --  Environment-Driven Resolution
   ---------------------------------------------------------------------------

   --  One read of an environment variable, as its raw octets (decision A5). An absent or
   --  empty variable gives the empty text, as before. An OS failure of the read (Windows only) is read as
   --  "absent" too, so the path is resolved as if the variable were not set (Aclida.CLI.Env_Text.Raw_Outcome,
   --  A-U3w-10).
   function Raw_Value (Name : String) return String is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      return Aclida.CLI.Env_Text.Raw_Outcome (Outcome);
   end Raw_Value;

   function Resolve_Install_Path_From_Environment
     (Shell : Shells.Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Resolved_Install_Path
   is
      Home_Value            : constant String := Raw_Value ("HOME");
      XDG_Data_Home_Value   : constant String := Raw_Value ("XDG_DATA_HOME");
      XDG_Config_Home_Value : constant String := Raw_Value ("XDG_CONFIG_HOME");
   begin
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
     (Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend'Class; App_Name : Aclida.UTF_8.UTF_8_String)
      return Resolved_Install_Path
   is
      Home_Value            : constant String := Raw_Value ("HOME");
      XDG_Data_Home_Value   : constant String := Raw_Value ("XDG_DATA_HOME");
      XDG_Config_Home_Value : constant String := Raw_Value ("XDG_CONFIG_HOME");
   begin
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

   function Reload_Hint (Shell : Shells.Shell_Kind) return Aclida.UTF_8.UTF_8_String is
   begin
      --  §4.6.AB (ctxt "info"): emitted verbatim to the terminal after a
      --  successful install; identity keeps today's bytes.
      case Shell is
         when Shells.Bash       =>
            return I18n_Calls.Tr ("Restart your shell or run: source ~/.bashrc", "info");

         when Shells.Zsh        =>
            return I18n_Calls.Tr ("Add ~/.zfunc to your fpath and run: compinit", "info");

         when Shells.Fish       =>
            --  Fish auto-loads completions from ~/.config/fish/completions; a
            --  new shell (or `exec fish`) picks them up.
            return I18n_Calls.Tr ("Start a new shell (or run: exec fish)", "info");

         when Shells.Powershell =>
            return "";
      end case;
   end Reload_Hint;

   function Unsupported_Message
     (Shell : Shells.Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      case Shell is
         when Shells.Powershell =>
            --  §4.6.AB (ctxt "error", D4): the whole guidance is one
            --  template; slot 0 carries the composed example command.
            return
              I18n_Calls.Tr_Template
                (Msgid   => "automatic installation is not available for PowerShell: append the script with '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (App_Name & " completion powershell >> $PROFILE")],
                 Default =>
                   "automatic installation is not available for PowerShell: append the script with '"
                   & App_Name
                   & " completion powershell >> $PROFILE'");

         when others            =>
            return "";
      end case;
   end Unsupported_Message;

end Aclida.CLI.Completion.Install;
