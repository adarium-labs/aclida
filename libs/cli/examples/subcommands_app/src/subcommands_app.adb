-------------------------------------------------------------------------------
--  Subcommands App Example - Handler-Based Command Dispatch
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates the HANDLER PATTERN for command dispatch:
--    - Root_Command with automatic --help/-h and --version/-V flags
--    - Handler procedures attached to commands
--    - Execution_Context for accessing parsed arguments and flags
--    - Automatic handler invocation (no if/elsif dispatch needed)
--
--  Command Structure:
--    subcommands_app
--      get <key>           - Get a configuration value
--      set <key> <value>   - Set a configuration value
--      list [--all]        - List configuration values
--
--  Usage:
--    subcommands_app get database.host
--    subcommands_app set database.port 5432
--    subcommands_app list --all
--    subcommands_app --help
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Subcommands_App_Handlers;

procedure Subcommands_App is

   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Handlers renames Subcommands_App_Handlers;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Main Application Setup
   ---------------------------------------------------------------------------

   --  Create root command with automatic --help and --version
   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("subcommands_app"),
        Description => To_String_Type ("A configuration management tool"));

   --  Command definitions with handlers attached directly
   Get_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (To_String_Type ("get"), To_String_Type ("Get a configuration value"));

   Set_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (To_String_Type ("set"), To_String_Type ("Set a configuration value"));

   List_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (To_String_Type ("list"), To_String_Type ("List configuration values"));

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Add Command-Specific Options
   ---------------------------------------------------------------------------
   --  Add --all flag to list command
   Cmd.Add_Option
     (List_Cmd,
      Par.Def_Flag
        ('a', To_String_Type ("all"), To_String_Type ("Show all values")));

   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Build Command Hierarchy with Handlers
   --
   --  Using the new Add_Subcommand overloads that accept handlers:
   --    Add_Subcommand (Root, Cmd, Handler)
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Get_Cmd, Handlers.Handle_Get'Access);
   Root.Add_Subcommand (App, Set_Cmd, Handlers.Handle_Set'Access);
   Root.Add_Subcommand (App, List_Cmd, Handlers.Handle_List'Access);

   ---------------------------------------------------------------------------
   --  Run Application
   --
   --  The Run function handles everything:
   --    1. Parse command-line arguments
   --    2. Resolve command path
   --    3. Check for --help/--version flags
   --    4. Dispatch to the appropriate handler
   --    5. Return exit code
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Subcommands_App;
