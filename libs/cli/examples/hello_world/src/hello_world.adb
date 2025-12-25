-------------------------------------------------------------------------------
--  Hello World Example - Simple Argument Parsing with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Direct mode command (no subcommands, all args go to handler)
--    - Positional argument parsing
--    - Basic command creation and registry setup
--    - Simple handler implementation
--    - Help flag integration
--
--  Usage:
--    hello_world Alice           -> "Hello, Alice!"
--    hello_world --help          -> Shows help message
--    hello_world                 -> "Hello, World!" (default)
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Hello_World is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Exe renames Aclida.CLI.Execution;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;
   Root_Id  : Cmd.Command_Id;

   --  Create the root command in direct mode
   Root_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("hello_world", "A simple greeting program");

begin
   --  Add help flag to the command
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help", "Show this help message"));

   --  Add the command to the registry
   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

   ---------------------------------------------------------------------------
   --  Process Command Line Arguments
   ---------------------------------------------------------------------------

   --  Check for --help flag first
   if Ada.Command_Line.Argument_Count >= 1 then
      declare
         First_Arg : constant String := Ada.Command_Line.Argument (1);
      begin
         if First_Arg = "--help" or else First_Arg = "-h" then
            --  Display help text using the Help system
            declare
               Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
            begin
               --  Add usage examples to the help output
               Hlp.Add_Example (Help_Data, "Greet Alice", "hello_world Alice");
               Hlp.Add_Example (Help_Data, "Default greeting", "hello_world");

               IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
                 (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
            end;
            return;
         end if;
      end;
   end if;

   --  Simple direct execution without engine
   --  (demonstrates basic argument access pattern)
   if Ada.Command_Line.Argument_Count >= 1 then
      IO.Put_Line ("Hello, " & Ada.Command_Line.Argument (1) & "!");
   else
      IO.Put_Line ("Hello, World!");
   end if;

end Hello_World;
