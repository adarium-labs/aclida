-------------------------------------------------------------------------------
--  Flags Demo Example - Boolean and Negatable Flags with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Boolean flags (simple on/off switches)
--    - Negatable flags (--flag/--no-flag pattern)
--    - Short and long flag forms (-v, --verbose)
--    - Parsing flag values from command line
--
--  Usage:
--    flags_demo                    -> Shows current flag settings (all off)
--    flags_demo -v                 -> Enables verbose mode
--    flags_demo --verbose --debug  -> Enables verbose and debug
--    flags_demo --color            -> Enables color output
--    flags_demo --no-color         -> Explicitly disables color
--    flags_demo --help             -> Shows help message
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Flags_Demo is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;
   Root_Id  : Cmd.Command_Id;

   Root_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("flags_demo", "Demonstrates boolean and negatable flags");

   --  Flag states
   Verbose_Flag : Boolean := False;
   Debug_Flag   : Boolean := False;
   Quiet_Flag   : Boolean := False;
   Color_Flag   : Boolean := True;  --  Default enabled
   Show_Help    : Boolean := False;

begin
   ---------------------------------------------------------------------------
   --  Define Flags
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('v', "verbose",
                   "Enable verbose output with detailed information"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('d', "debug",
                   "Enable debug mode with internal state display"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('q', "quiet",
                   "Suppress non-essential output"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show this help message"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('c', "color",
                   "Enable colored output (use --no-color to disable)"));

   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

   ---------------------------------------------------------------------------
   --  Parse Command Line
   ---------------------------------------------------------------------------
   for I in 1 .. Ada.Command_Line.Argument_Count loop
      declare
         Arg : constant String := Ada.Command_Line.Argument (I);
      begin
         if Arg = "-v" or else Arg = "--verbose" then
            Verbose_Flag := True;
         elsif Arg = "-d" or else Arg = "--debug" then
            Debug_Flag := True;
         elsif Arg = "-q" or else Arg = "--quiet" then
            Quiet_Flag := True;
         elsif Arg = "-c" or else Arg = "--color" then
            Color_Flag := True;
         elsif Arg = "--no-color" then
            Color_Flag := False;
         elsif Arg = "-h" or else Arg = "--help" then
            Show_Help := True;
         end if;
      end;
   end loop;

   --  Handle --help
   if Show_Help then
      declare
         Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
      begin
         Hlp.Add_Example (Help_Data, "Enable verbose mode", "flags_demo -v");
         Hlp.Add_Example (Help_Data, "Enable multiple flags",
                          "flags_demo --verbose --debug");
         Hlp.Add_Example (Help_Data, "Disable color output",
                          "flags_demo --no-color");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Display Flag Status
   ---------------------------------------------------------------------------
   IO.Put_Line ("=== Flag Settings ===");
   IO.New_Line;

   IO.Put_Line ("Verbose mode (-v, --verbose): " &
                (if Verbose_Flag then "ENABLED" else "disabled"));
   IO.Put_Line ("Debug mode (-d, --debug):     " &
                (if Debug_Flag then "ENABLED" else "disabled"));
   IO.Put_Line ("Quiet mode (-q, --quiet):     " &
                (if Quiet_Flag then "ENABLED" else "disabled"));
   IO.Put_Line ("Color output (--color/--no-color): " &
                (if Color_Flag then "ENABLED" else "disabled"));

   IO.New_Line;

   --  Demonstrate conditional behavior based on flags
   if Verbose_Flag then
      IO.Put_Line ("[Verbose] Detailed information would appear here.");
   end if;

   if Debug_Flag then
      IO.Put_Line ("[Debug] Internal state information displayed.");
   end if;

   if not Quiet_Flag then
      IO.Put_Line ("Operation completed successfully.");
   end if;

end Flags_Demo;
