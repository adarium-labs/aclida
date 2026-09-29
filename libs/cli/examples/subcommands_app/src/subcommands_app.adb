-------------------------------------------------------------------------------
--  Subcommands App Example - Handler-Based Command Dispatch
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates the HANDLER PATTERN for command dispatch:
--    - Root_Command with automatic --help/-h and --version/-V flags
--    - Handler procedures attached to commands
--    - Execution_Context passed to every handler (values are read via handles)
--    - Automatic handler invocation (no if/elsif dispatch needed)
--    - Captured-handle pattern (FUNC-HCAA-001..005): argument/flag handles
--      are declared in Subcommands_App_Handlers and passed to Add_Option /
--      Add_Flag here; the handler bodies read values through those handles.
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
with Subcommands_App_Handlers;

procedure Subcommands_App is

   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handlers renames Subcommands_App_Handlers;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Main Application Setup
   ---------------------------------------------------------------------------

   --  Create root command with automatic --help and --version
   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name => To_String_Type ("subcommands_app"), Description => To_String_Type ("A configuration management tool"));

   --  Command definitions (handlers attached via Add_Subcommand)
   Get_Cmd  : Cmd.Command := Cmd.Make_Command (To_String_Type ("get"), To_String_Type ("Get a configuration value"));
   Set_Cmd  : Cmd.Command := Cmd.Make_Command (To_String_Type ("set"), To_String_Type ("Set a configuration value"));
   List_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("list"), To_String_Type ("List configuration values"));

   --  Command IDs assigned during Add_Subcommand (needed for per-command args)
   Get_Id  : Cmd.Command_Id;
   Set_Id  : Cmd.Command_Id;
   List_Id : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Subcommands (capture IDs for per-command option registration)
   --
   --  Using the overload that returns Child_Id so we can add per-command
   --  handles after registration.
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Get_Cmd, Get_Id, Handlers.Handle_Get'Access);
   Root.Add_Subcommand (App, Set_Cmd, Set_Id, Handlers.Handle_Set'Access);
   Root.Add_Subcommand (App, List_Cmd, List_Id, Handlers.Handle_List'Access);

   ---------------------------------------------------------------------------
   --  Register Per-Command Arguments and Flags
   --
   --  Handles are declared in Subcommands_App_Handlers so that both the
   --  registration site (here) and the handler bodies reference the same
   --  objects (FUNC-HCAA-004).
   ---------------------------------------------------------------------------

   --  "get <key>" — one required positional argument
   Root.Add_Option (App, Get_Id, Handlers.Key_Arg);

   --  "set <key> <value>" — two positional arguments
   Root.Add_Option (App, Set_Id, Handlers.Key_Arg);
   Root.Add_Option (App, Set_Id, Handlers.Value_Arg);

   --  "list [--all]" — one boolean flag
   Root.Add_Flag (App, List_Id, Handlers.All_Flag);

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
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Subcommands_App;
