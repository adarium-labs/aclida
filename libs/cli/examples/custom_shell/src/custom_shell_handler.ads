-------------------------------------------------------------------------------
--  Custom Shell Handler - Toy Nushell-like completion backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package defines the application-owned completion backend that the
--  custom_shell example registers on its root command.  It is the usage
--  reference for the extensible shell backend API introduced by
--  llr_20_shell.32 and ADR-0038.
--
--  Contract demonstrated
--  ----------------------
--  Nu_Backend extends Aclida.CLI.Completion.Shells.Backend.Shell_Backend and
--  overrides the abstract primitives a shell has to provide:
--
--    identity    Name / Display_Name / Description / Aliases / Usage_Example
--    version     Minimum_Version (Is_Version_Supported uses the default)
--    generation  Generate_Script / Format_Output
--                (Generate_Install_Instructions uses the default)
--    detection   Version_Env_Vars / Edition_Env_Vars / Hint_Env_Vars /
--                Shell_Name_Suffixes / Detection_Priority
--    install     Is_Install_Supported / Resolve_Install_Path / Reload_Hint
--
--  The abstract primitives must be overridden by declarations in this spec --
--  the completion type must be non-abstract where it is declared -- so the
--  bodies in the package body merely complete them.
--
--  Ownership (ADR-0015): the Nu object is a library-level aliased constant so
--  its access value is compatible with the library-level Shell_Backend_Access
--  type.  The registry stores the non-owning access value only; the
--  application keeps ownership.
--
--  Requirements Coverage:
--    - FUNC-SHELL-009: application-registered shell backend
--  Architecture:
--    - ADR-0038: Application-Registered Completion Shell Backends
--    - ADR-0015: non-owning captured handles
--    - ADR-0006: String_Type interface
--
-------------------------------------------------------------------------------

with Aclida.CLI.Completion;
with Aclida.UTF_8;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package Custom_Shell_Handler is

   package Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Completion renames Aclida.CLI.Completion;
   package Shells renames Aclida.CLI.Completion.Shells;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  The custom backend type
   ---------------------------------------------------------------------------

   --  A minimal Nushell-like shell backend.  It produces fixed, known text so
   --  the example can pin its script and output in the bbt golden.
   type Nu_Backend is new Backend.Shell_Backend with null record;

   overriding
   function Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Display_Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Description (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Usage_Example (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Aliases (Self : Nu_Backend) return Shells.Shell_Name_Array;

   overriding
   function Minimum_Version (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Generate_Script (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Format_Output (Self : Nu_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Version_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;

   overriding
   function Edition_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;

   overriding
   function Hint_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;

   overriding
   function Shell_Name_Suffixes (Self : Nu_Backend) return Shells.Shell_Name_Array;

   overriding
   function Detection_Priority (Self : Nu_Backend) return Natural;

   overriding
   function Is_Install_Supported (Self : Nu_Backend) return Boolean;

   overriding
   function Resolve_Install_Path
     (Self            : Nu_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String_Type;
      XDG_Data_Home   : String_Type;
      XDG_Config_Home : String_Type) return Backend.Resolved_Install_Path;

   overriding
   function Reload_Hint (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

   --  The single application-owned instance.  Library level + aliased so its
   --  'Access value can be stored in the per-root registry (ADR-0015).
   Nu : aliased Nu_Backend;

   --  Captured non-owning handle passed to Register_Shell_Backend.  Kept in
   --  the API so the application never spells the 'Access conversion at the
   --  registration site.
   Nu_Access : constant Backend.Shell_Backend_Access := Nu'Access;

   ---------------------------------------------------------------------------
   --  Root handler
   ---------------------------------------------------------------------------

   --  Invoked when custom_shell is run with no sub-command: prints a short
   --  description of the registered backend and the commands to try.
   --
   --  @param Context The execution context (unused; no captured handles here).
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

end Custom_Shell_Handler;
