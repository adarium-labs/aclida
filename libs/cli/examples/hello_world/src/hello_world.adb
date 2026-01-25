-------------------------------------------------------------------------------
--  Hello World Example - Minimal API Usage with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates the MINIMAL API pattern:
--    - Root_Command with automatic --help/-h and --version/-V flags
--    - Single handler for direct command execution
--    - Positional argument with default value via Get_Argument_Or
--    - Run() as the unified entry point (no manual parsing)
--
--  Usage:
--    hello_world Alice           -> "Hello, Alice!"
--    hello_world --help          -> Shows help message (automatic)
--    hello_world --version       -> Shows version (automatic)
--    hello_world                 -> "Hello, World!" (default)
--
--  Key API Features Demonstrated:
--    - New_Root_Command with handler
--    - Set_Version for metadata
--    - Run() handles parsing, help, version, and dispatch
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Commands.Root_Command;
with Hello_World_Handler;

procedure Hello_World is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Hello_World_Handler;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   --  New_Root_Command provides:
   --    - Automatic --help / -h flag
   --    - Automatic --version / -V flag
   --    - Handler dispatch via Run()
   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("hello_world"),
        Description => To_String_Type ("A simple greeting program"),
        Handler     => Handler.Handle_Greet'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Run Application
   --
   --  Run() handles everything:
   --    1. Parse command-line arguments
   --    2. Handle --help (display help, exit)
   --    3. Handle --version (display version, exit)
   --    4. Populate execution context with arguments
   --    5. Dispatch to handler
   --    6. Return exit code
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Hello_World;
