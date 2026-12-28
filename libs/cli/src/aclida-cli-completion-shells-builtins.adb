-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Builtins - Built-in Shell Backend Instances
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

with Aclida.CLI.Completion.Install;

package body Aclida.CLI.Completion.Shells.Builtins is

   --  One built-in backend: its Shell_Kind is the whole state; every
   --  primitive delegates to the unchanged catalog / install helpers, so the
   --  bytes produced by the instance are those of the built-in (llr_20_shell.41).
   type Builtin_Backend is new Shell_Backend with record
      Kind : Shell_Kind;
   end record;

   ---------------------------------------------------------------------------
   --  Identity
   ---------------------------------------------------------------------------

   overriding
   function Name (Self : Builtin_Backend) return Aclida.UTF_8.UTF_8_String
   is (Kind_Name (Self.Kind));

   overriding
   function Display_Name (Self : Builtin_Backend) return Aclida.UTF_8.UTF_8_String
   is (Kind_Display_Name (Self.Kind));

   overriding
   function Description (Self : Builtin_Backend) return Aclida.UTF_8.UTF_8_String
   is (Kind_Description (Self.Kind));

   overriding
   function Usage_Example
     (Self : Builtin_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Kind_Usage_Example (Self.Kind, App_Name));

   overriding
   function Aliases (Self : Builtin_Backend) return Shell_Name_Array
   is (Kind_Aliases (Self.Kind));

   ---------------------------------------------------------------------------
   --  Version Gate
   ---------------------------------------------------------------------------

   overriding
   function Minimum_Version (Self : Builtin_Backend) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Completion.Shells.Minimum_Version (Self.Kind));

   overriding
   procedure Is_Version_Supported
     (Self : Builtin_Backend; Version : Aclida.UTF_8.UTF_8_String; Supported : out Boolean);

   ---------------------------------------------------------------------------
   --  Generation and Formatting
   ---------------------------------------------------------------------------

   overriding
   function Generate_Script
     (Self : Builtin_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Completion.Shells.Generate_Script (Self.Kind, App_Name));

   overriding
   function Format_Output
     (Self : Builtin_Backend; Result : Aclida.CLI.Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Completion.Shells.Format_Output (Self.Kind, Result));

   overriding
   procedure Generate_Install_Instructions
     (Self : Builtin_Backend; App_Name : Aclida.UTF_8.UTF_8_String; Instructions : out Install_Instructions_Text);

   ---------------------------------------------------------------------------
   --  Detection Descriptors
   ---------------------------------------------------------------------------

   overriding
   function Version_Env_Vars (Self : Builtin_Backend) return Shell_Name_Array
   is (Aclida.CLI.Completion.Shells.Version_Env_Vars (Self.Kind));

   overriding
   function Edition_Env_Vars (Self : Builtin_Backend) return Shell_Name_Array
   is (Aclida.CLI.Completion.Shells.Edition_Env_Vars (Self.Kind));

   overriding
   function Hint_Env_Vars (Self : Builtin_Backend) return Shell_Name_Array
   is (Aclida.CLI.Completion.Shells.Hint_Env_Vars (Self.Kind));

   overriding
   function Shell_Name_Suffixes (Self : Builtin_Backend) return Shell_Name_Array
   is (Aclida.CLI.Completion.Shells.Shell_Name_Suffixes (Self.Kind));

   overriding
   function Detection_Priority (Self : Builtin_Backend) return Natural
   is (case Self.Kind is
         when Zsh        => 1,
         when Bash       => 2,
         when Fish       => 3,
         when Powershell => 4);

   ---------------------------------------------------------------------------
   --  Installation
   ---------------------------------------------------------------------------

   overriding
   function Is_Install_Supported (Self : Builtin_Backend) return Boolean
   is (Aclida.CLI.Completion.Install.Is_Install_Supported (Self.Kind));

   overriding
   function Resolve_Install_Path
     (Self            : Builtin_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Resolved_Install_Path
   is (Aclida.CLI.Completion.Install.Resolve_Install_Path (Self.Kind, App_Name, Home, XDG_Data_Home, XDG_Config_Home));

   overriding
   function Reload_Hint (Self : Builtin_Backend) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Completion.Install.Reload_Hint (Self.Kind));

   overriding
   function Unsupported_Message
     (Self : Builtin_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Completion.Install.Unsupported_Message (Self.Kind, App_Name));

   ---------------------------------------------------------------------------
   --  Procedure bodies (declared above, completed after the last primitive)
   ---------------------------------------------------------------------------

   overriding
   procedure Is_Version_Supported (Self : Builtin_Backend; Version : Aclida.UTF_8.UTF_8_String; Supported : out Boolean)
   is
   begin
      Supported := Aclida.CLI.Completion.Shells.Is_Version_Supported (Self.Kind, Version);
   end Is_Version_Supported;

   overriding
   procedure Generate_Install_Instructions
     (Self : Builtin_Backend; App_Name : Aclida.UTF_8.UTF_8_String; Instructions : out Install_Instructions_Text)
   is
      Text : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Completion.Shells.Generate_Install_Instructions (Self.Kind, App_Name);
   begin
      Instructions := To_Install_Instructions_Text (Text);
   end Generate_Install_Instructions;

   ---------------------------------------------------------------------------
   --  Library-level instances (immutable, framework-owned)
   ---------------------------------------------------------------------------

   Bash_Instance       : aliased Builtin_Backend := (Shell_Backend with Kind => Bash);
   Zsh_Instance        : aliased Builtin_Backend := (Shell_Backend with Kind => Zsh);
   Fish_Instance       : aliased Builtin_Backend := (Shell_Backend with Kind => Fish);
   Powershell_Instance : aliased Builtin_Backend := (Shell_Backend with Kind => Powershell);

   function Backend (Kind : Shell_Kind) return Shell_Backend_Access is
   begin
      case Kind is
         when Bash       =>
            return Bash_Instance'Access;

         when Zsh        =>
            return Zsh_Instance'Access;

         when Fish       =>
            return Fish_Instance'Access;

         when Powershell =>
            return Powershell_Instance'Access;
      end case;
   end Backend;

end Aclida.CLI.Completion.Shells.Builtins;
