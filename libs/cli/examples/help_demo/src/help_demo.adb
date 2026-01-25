-------------------------------------------------------------------------------
--  Help Demo Example - Help System Customization
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Automatic --help/-h generation with Root_Command
--    - Custom options with descriptions for help display
--    - Handler pattern for command execution
--
--  Usage:
--    help_demo --help                    -> Shows auto-generated help
--    help_demo --input file.txt          -> Run the process command
--    help_demo --input file.txt -v       -> Verbose processing
--
--  The Help_Demo_Handler module also demonstrates how to use the
--  Help package directly for custom help data (examples, see_also).
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Help_Demo_Handler;

procedure Help_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Help_Demo_Handler;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("help_demo"),
        Description =>
          To_String_Type
            ("Demonstrates the Aclida CLI help "
             & "system with automatic help generation"),
        Handler     => Handler.Handle_Demo'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Options
   --
   --  These will automatically appear in --help output with their
   --  descriptions, short names, and types.
   ---------------------------------------------------------------------------

   --  Format option for help output format
   Root.Add_Option
     (App,
      Args.New_Option
        (Long_Name   => To_String_Type ("format"),
         Short_Name  => 'f',
         Description =>
           To_String_Type
             ("Help output format: terminal, markdown, man, color")));

   --  Input file option
   Root.Add_Option
     (App,
      Args.New_Option
        (Long_Name   => To_String_Type ("input"),
         Short_Name  => 'i',
         Description => To_String_Type ("Input file path to process")));

   --  Output file option
   Root.Add_Option
     (App,
      Args.New_Option
        (Long_Name   => To_String_Type ("output"),
         Short_Name  => 'o',
         Description =>
           To_String_Type ("Output file path (default: stdout)")));

   --  Verbose flag
   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Enable verbose output")));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Help_Demo;
